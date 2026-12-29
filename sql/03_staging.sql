-- Staging: نسخه تمیزشده جدول raw با نوع داده درست.
-- اینجا هیچ ردیفی حذف نمی‌شود. ردیف‌های غیرعادی فقط flag می‌گیرند تا جمع‌ها
-- با فایل Excel یکی بماند.

-- نام فارسی را قابل مقایسه می‌کند: ی و ک عربی به ی و ک فارسی،
-- نیم‌فاصله و non-breaking space به فاصله معمولی، فاصله‌های اضافه هم حذف می‌شود.
-- جایگزینی‌ها با collation باینری (BIN2) انجام می‌شود، چون collation زبانی
-- نیم‌فاصله را در مقایسه نادیده می‌گیرد و replace روی آن درست کار نمی‌کند.
create or alter function stg.clean_name (@txt nvarchar(400))
returns nvarchar(400)
as
begin
    return nullif(trim(
        -- سه replace تو در تو چند فاصله پشت سر هم را به یک فاصله می‌رساند
        replace(replace(replace(
            translate(@txt collate Latin1_General_100_BIN2,
                      nchar(0x064A) + nchar(0x0643) + nchar(0x200C) + nchar(0x00A0) + nchar(9) + nchar(10) + nchar(13),
                      nchar(0x06CC) + nchar(0x06A9) + N'     '),
            N' ', N' ' + nchar(1)), nchar(1) + N' ', N''), nchar(1), N'')
    ), N'');
end
go

-- همه نام‌های این ستون‌ها نام شرکت است، پس کلمه "شرکت" داخل نام چیزی
-- اضافه نمی‌کند. بعضی توزیع‌کننده‌ها با آن نوشته شده‌اند و بعضی بدون آن.
-- ورودی باید نامی باشد که قبلاً تمیز شده (فاصله‌های تکی).
-- هر کلمه بین دو فاصله گذاشته می‌شود تا فقط کلمه کامل "شرکت" برداشته شود.
create or alter function stg.drop_company_word (@txt nvarchar(400))
returns nvarchar(400)
as
begin
    return trim(replace(replace(
        N' ' + replace(@txt collate Latin1_General_100_BIN2, N' ', N'  ') + N' ',
        N' شرکت ', N''), N'  ', N' '));
end
go

-- مرحله 1: نوع داده و تمیزکاری ستون‌ها
drop table if exists #typed;

select
    source_year                                 as sales_year,
    source_row,
    trim(irc)                                   as irc,
    stg.drop_company_word(stg.clean_name(manufacturer_name)) as manufacturer_name,
    stg.clean_name(supplier_name)               as supplier_name_source,
    stg.clean_name(distributor_name)            as distributor_name_source,
    stg.clean_name(manufacturer_country)        as manufacturer_country,
    stg.clean_name(brand_name_fa)               as brand_name_fa,
    nullif(trim(brand_name_en), N'')            as brand_name_en,
    nullif(trim(generic_name), N'')             as generic_name,
    nullif(trim(active_ingredient), N'')        as active_ingredient,
    cast(nullif(trim(generic_code), N'') as int)        as generic_code,
    cast(nullif(trim(sales_packs), N'') as bigint)      as sales_packs,
    cast(nullif(trim(units_per_pack), N'') as int)      as units_per_pack,
    cast(nullif(trim(sales_units), N'') as bigint)      as sales_units,
    cast(nullif(trim(sales_value_rial), N'') as decimal(20, 0)) as sales_value_rial,
    case when otc_flag is not null
         then cast(iif(trim(otc_flag) = N'1', 1, 0) as bit) end      as is_otc,
    case when biologic_flag is not null
         then cast(iif(trim(biologic_flag) = N'1', 1, 0) as bit) end as is_biologic,
    stg.clean_name(origin_type)                 as origin_type,        -- تولیدی / وارداتی
    stg.clean_name(registration_type)           as registration_type,  -- ثبتی / فوریتی
    -- بعضی کدها با حروف کوچک تایپ شده‌اند (l03aa13)
    upper(nullif(trim(atc_code), N''))          as atc_code_reported,
    -- collation دیتابیس به حروف بزرگ و کوچک حساس نیست، پس این مقایسه باینری است
    cast(iif(trim(atc_code) <> upper(trim(atc_code)) collate Latin1_General_100_BIN2, 1, 0) as bit) as atc_was_lowercase
into #typed
from raw.pharma_sales;
go

-- مرحله 2: پر کردن کدهای ATC خالی و یکی کردن نام شرکت‌ها
drop table if exists stg.sales;

-- 832 ردیف از 1401 کد ATC ندارند. ردیف‌های دیگر با همان کد ژنریک معمولاً
-- کد دارند، پس پرتکرارترین کد همان ژنریک را برمی‌دارم.
with atc_by_generic as (
    select generic_code, atc_code_reported as atc_code,
           row_number() over (partition by generic_code
                              order by count(*) desc, atc_code_reported) as rn
    from #typed
    where atc_code_reported is not null
    group by generic_code, atc_code_reported
),
-- تلاش دوم برای بقیه: همان ماده موثره
atc_by_ingredient as (
    select active_ingredient, atc_code_reported as atc_code,
           row_number() over (partition by active_ingredient
                              order by count(*) desc, atc_code_reported) as rn
    from #typed
    where atc_code_reported is not null
    group by active_ingredient, atc_code_reported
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
            when t.atc_code_reported is not null and t.atc_was_lowercase = 1 then 'reported, lower case'
            when t.atc_code_reported is not null then 'reported'
            when g.atc_code is not null then 'from generic code'
            when i.atc_code is not null then 'from active ingredient'
            else 'missing'
        end as atc_source
    from #typed t
    left join atc_by_generic g    on g.generic_code = t.generic_code and g.rn = 1
    left join atc_by_ingredient i on i.active_ingredient = t.active_ingredient and i.rn = 1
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
    cast(case when left(f.atc_code, 1) in ('A','B','C','D','G','H','J','L','M','N','P','R','S','V')
              then left(f.atc_code, 1) else 'U' end as char(1))            as atc_l1_code,
    cast(iif(sa.canonical_name is not null, 1, 0) as bit)                  as supplier_renamed,
    cast(iif(da.canonical_name is not null, 1, 0) as bit)                  as distributor_renamed,
    -- flagها برای گزارش کیفیت داده
    cast(iif(f.sales_packs < 0 or f.sales_units < 0 or f.sales_value_rial < 0, 1, 0) as bit) as flag_negative,
    cast(iif(f.sales_units = 0 and coalesce(f.sales_value_rial, 0) <> 0, 1, 0) as bit)       as flag_value_no_units,
    cast(iif(coalesce(f.sales_value_rial, 0) = 0 and f.sales_units <> 0, 1, 0) as bit)       as flag_units_no_value,
    cast(iif(f.sales_packs * cast(f.units_per_pack as bigint) <> f.sales_units, 1, 0) as bit) as flag_units_vs_packs
into stg.sales
from filled f
left join alias sa on sa.entity_type = 'supplier'    and sa.source_name = f.supplier_name_source
left join alias da on da.entity_type = 'distributor' and da.source_name = f.distributor_name_source;

alter table stg.sales alter column sales_year smallint not null;
alter table stg.sales alter column source_row int not null;
alter table stg.sales add constraint pk_stg_sales primary key (sales_year, source_row);
go

-- این دو عدد باید برابر باشند
select (select count(*) from raw.pharma_sales) as raw_rows,
       (select count(*) from stg.sales)        as staging_rows;

-- و اگر نباشند، build همین‌جا متوقف می‌شود
if (select count(*) from raw.pharma_sales) <> (select count(*) from stg.sales)
    throw 50001, N'staging has a different number of rows than raw', 1;
