-- Staging: نسخه تمیزشده جدول raw با نوع داده درست.
-- اینجا هیچ ردیفی حذف نمی‌شود. ردیف‌های غیرعادی فقط flag می‌گیرند تا جمع‌ها
-- با فایل Excel یکی بماند.
set client_encoding to 'UTF8';

-- نام فارسی را قابل مقایسه می‌کند: ی و ک عربی به ی و ک فارسی،
-- نیم‌فاصله و non-breaking space به فاصله معمولی، فاصله‌های اضافه هم حذف می‌شود.
create or replace function stg.clean_name(txt text) returns text
language sql immutable as $$
    select nullif(btrim(regexp_replace(
               translate(txt, U&'\064A\0643\200C\00A0', U&'\06CC\06A9  '),
               '\s+', ' ', 'g')), '');
$$;

-- همه نام‌های این ستون‌ها نام شرکت است، پس کلمه "شرکت" داخل نام چیزی
-- اضافه نمی‌کند. بعضی توزیع‌کننده‌ها با آن نوشته شده‌اند و بعضی بدون آن.
-- ورودی باید نامی باشد که قبلاً تمیز شده (فاصله‌های تکی).
create or replace function stg.drop_company_word(txt text) returns text
language sql immutable as $$
    select array_to_string(array_remove(string_to_array(txt, ' '), 'شرکت'), ' ');
$$;

drop materialized view if exists stg.sales cascade;

-- materialized ساخته شده تا مرحله‌های بعدی سریع باشند (pg_dump فقط تعریف آن را ذخیره می‌کند)
create materialized view stg.sales as
with typed as (
    select
        source_year                             as sales_year,
        source_row,
        btrim(irc)                              as irc,
        stg.drop_company_word(stg.clean_name(manufacturer_name)) as manufacturer_name,
        stg.clean_name(supplier_name)           as supplier_name_source,
        stg.clean_name(distributor_name)        as distributor_name_source,
        stg.clean_name(manufacturer_country)    as manufacturer_country,
        stg.clean_name(brand_name_fa)           as brand_name_fa,
        nullif(btrim(brand_name_en), '')        as brand_name_en,
        nullif(btrim(generic_name), '')         as generic_name,
        nullif(btrim(active_ingredient), '')    as active_ingredient,
        nullif(btrim(generic_code), '')::int    as generic_code,
        nullif(btrim(sales_packs), '')::bigint  as sales_packs,
        nullif(btrim(units_per_pack), '')::int  as units_per_pack,
        nullif(btrim(sales_units), '')::bigint  as sales_units,
        nullif(btrim(sales_value_rial), '')::numeric(20, 0) as sales_value_rial,
        btrim(otc_flag) = '1'                   as is_otc,
        btrim(biologic_flag) = '1'              as is_biologic,
        stg.clean_name(origin_type)             as origin_type,        -- تولیدی / وارداتی
        stg.clean_name(registration_type)       as registration_type,  -- ثبتی / فوریتی
        -- بعضی کدها با حروف کوچک تایپ شده‌اند (l03aa13)
        upper(nullif(btrim(atc_code), ''))      as atc_code_reported,
        btrim(atc_code) <> upper(btrim(atc_code)) as atc_was_lowercase
    from raw.pharma_sales
),
-- 832 ردیف از 1401 کد ATC ندارند. ردیف‌های دیگر با همان کد ژنریک معمولاً
-- کد دارند، پس پرتکرارترین کد همان ژنریک را برمی‌دارم.
atc_by_generic as (
    select generic_code, mode() within group (order by atc_code_reported) as atc_code
    from typed
    where atc_code_reported is not null
    group by generic_code
),
-- تلاش دوم برای بقیه: همان ماده موثره
atc_by_ingredient as (
    select active_ingredient, mode() within group (order by atc_code_reported) as atc_code
    from typed
    where atc_code_reported is not null
    group by active_ingredient
),
alias as (
    select entity_type,
           stg.clean_name(source_name)    as source_name,
           stg.clean_name(canonical_name) as canonical_name
    from ref.company_alias
),
filled as (
    select
        t.*,
        coalesce(t.atc_code_reported, g.atc_code, i.atc_code) as atc_code,
        case
            when t.atc_code_reported is not null and t.atc_was_lowercase then 'reported, lower case'
            when t.atc_code_reported is not null then 'reported'
            when g.atc_code is not null then 'from generic code'
            when i.atc_code is not null then 'from active ingredient'
            else 'missing'
        end as atc_source
    from typed t
    left join atc_by_generic g using (generic_code)
    left join atc_by_ingredient i using (active_ingredient)
)
select
    f.sales_year,
    f.source_row,
    f.irc,
    f.manufacturer_name,
    f.manufacturer_country,
    f.supplier_name_source,
    stg.drop_company_word(coalesce(sa.canonical_name, f.supplier_name_source))    as supplier_name,
    f.distributor_name_source,
    stg.drop_company_word(coalesce(da.canonical_name, f.distributor_name_source)) as distributor_name,
    f.brand_name_fa,
    f.brand_name_en,
    f.generic_code,
    f.generic_name,
    f.active_ingredient,
    f.sales_packs,
    f.units_per_pack,
    f.sales_units,
    f.sales_value_rial,
    f.is_otc,
    f.is_biologic,
    f.origin_type,
    f.registration_type,
    f.atc_code,
    f.atc_source,
    -- سطح 1 همان حرف اول است؛ هر چه گروه واقعی نباشد به U می‌رود
    case when left(f.atc_code, 1) in ('A','B','C','D','G','H','J','L','M','N','P','R','S','V')
         then left(f.atc_code, 1) else 'U' end             as atc_l1_code,
    sa.canonical_name is not null                          as supplier_renamed,
    da.canonical_name is not null                          as distributor_renamed,
    -- flagها برای گزارش کیفیت داده
    (f.sales_packs < 0 or f.sales_units < 0 or f.sales_value_rial < 0) as flag_negative,
    (f.sales_units = 0 and coalesce(f.sales_value_rial, 0) <> 0)       as flag_value_no_units,
    (coalesce(f.sales_value_rial, 0) = 0 and f.sales_units <> 0)       as flag_units_no_value,
    (f.sales_packs::numeric * f.units_per_pack <> f.sales_units)       as flag_units_vs_packs
from filled f
left join alias sa on sa.entity_type = 'supplier'    and sa.source_name = f.supplier_name_source
left join alias da on da.entity_type = 'distributor' and da.source_name = f.distributor_name_source;

create unique index on stg.sales (sales_year, source_row);

-- این دو عدد باید برابر باشند
select (select count(*) from raw.pharma_sales) as raw_rows,
       (select count(*) from stg.sales)        as staging_rows;

-- و اگر نباشند، build همین‌جا متوقف می‌شود
do $$
begin
    if (select count(*) from raw.pharma_sales) <> (select count(*) from stg.sales) then
        raise exception 'staging has a different number of rows than raw';
    end if;
end $$;
