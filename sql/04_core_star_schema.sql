-- Star schema.
--
--               dim_supplier     dim_distributor
--                      \             /
--  dim_atc_level1 ---- fact_sales ---- dim_product
--
-- هر ردیف fact = یک محصول (IRC) که یک توزیع‌کننده در یک سال فروخته است.

drop table if exists core.fact_sales cascade;
drop table if exists core.dim_product cascade;
drop table if exists core.dim_supplier cascade;
drop table if exists core.dim_distributor cascade;
drop table if exists core.dim_atc_level1 cascade;

create table core.dim_atc_level1 (
    atc_l1_code       char(1) primary key,
    atc_l1_name       text not null,
    atc_l1_short_name text not null,
    atc_l1_name_fa    text not null
);
insert into core.dim_atc_level1
select atc_l1_code, atc_l1_name, atc_l1_short_name, atc_l1_name_fa from ref.atc_level1;

create table core.dim_supplier (
    supplier_key  integer generated always as identity primary key,
    supplier_name text not null unique
);
insert into core.dim_supplier (supplier_name)
select distinct supplier_name from stg.sales order by 1;

create table core.dim_distributor (
    distributor_key  integer generated always as identity primary key,
    distributor_name text not null unique
);
insert into core.dim_distributor (distributor_name)
select distinct distributor_name from stg.sales order by 1;

-- برای هر IRC یک ردیف؛ اگر مشخصات بین سال‌ها فرق کند، آخرین سال نگه داشته می‌شود
create table core.dim_product (
    product_key          integer generated always as identity primary key,
    irc                  text not null unique,
    brand_name_fa        text,
    brand_name_en        text,
    generic_code         integer,
    generic_name         text,
    active_ingredient    text,
    atc_code             text,
    manufacturer_name    text,
    manufacturer_country text,
    is_biologic          boolean,
    origin_type          text,
    registration_type    text
);
insert into core.dim_product (irc, brand_name_fa, brand_name_en, generic_code, generic_name,
                              active_ingredient, atc_code, manufacturer_name, manufacturer_country, is_biologic,
                              origin_type, registration_type)
select distinct on (irc)
       irc, brand_name_fa, brand_name_en, generic_code, generic_name,
       active_ingredient, atc_code, manufacturer_name, manufacturer_country, is_biologic,
       origin_type, registration_type
from stg.sales
order by irc, sales_year desc, sales_value_rial desc nulls last;

create table core.fact_sales (
    sales_year       smallint not null,
    product_key      integer  not null references core.dim_product,
    distributor_key  integer  not null references core.dim_distributor,
    supplier_key     integer  not null references core.dim_supplier,
    atc_l1_code      char(1)  not null references core.dim_atc_level1,
    is_otc           boolean  not null,        -- اینجا مانده چون برای هر سال جدا گزارش می‌شود
    sales_packs      bigint   not null,
    sales_units      bigint   not null,        -- فروش عددی
    sales_value_rial numeric(20, 0) not null,  -- فروش ریالی، قیمت مصرف‌کننده
    source_row       integer  not null,
    -- grain همین است. اگر ردیفی در منبع تکراری باشد، load همین‌جا خطا می‌دهد.
    primary key (sales_year, product_key, distributor_key)
);

insert into core.fact_sales
select
    s.sales_year,
    p.product_key,
    d.distributor_key,
    su.supplier_key,
    s.atc_l1_code,
    s.is_otc,
    coalesce(s.sales_packs, 0),
    coalesce(s.sales_units, 0),
    coalesce(s.sales_value_rial, 0),
    s.source_row
from stg.sales s
join core.dim_product p      on p.irc = s.irc
join core.dim_distributor d  on d.distributor_name = s.distributor_name
join core.dim_supplier su    on su.supplier_name = s.supplier_name;

create index on core.fact_sales (supplier_key);
create index on core.fact_sales (distributor_key);
analyze core.fact_sales;

-- مقایسه با جدول raw: تعداد ردیف، فروش ریالی و فروش عددی هر سال باید یکی باشد
select f.sales_year,
       f.n as fact_rows,
       r.n as raw_rows,
       f.value_rial,
       f.value_rial = r.value_rial as value_ok,
       f.units = r.units           as units_ok
from (select sales_year, count(*) as n, sum(sales_value_rial) as value_rial, sum(sales_units) as units
      from core.fact_sales group by 1) f
join (select source_year, count(*) as n,
             sum(nullif(btrim(sales_value_rial), '')::numeric) as value_rial,
             sum(nullif(btrim(sales_units), '')::numeric)      as units
      from raw.pharma_sales group by 1) r on r.source_year = f.sales_year
order by 1;

-- همان بررسی، ولی این بار اگر سالی یکی نباشد build متوقف می‌شود
do $$
begin
    if exists (
        select 1
        from (select sales_year, count(*) as n, sum(sales_value_rial) as value_rial, sum(sales_units) as units
              from core.fact_sales group by 1) f
        full join (select source_year, count(*) as n,
                          sum(nullif(btrim(sales_value_rial), '')::numeric) as value_rial,
                          sum(nullif(btrim(sales_units), '')::numeric)      as units
                   from raw.pharma_sales group by 1) r on r.source_year = f.sales_year
        where f.n is distinct from r.n
           or f.value_rial is distinct from r.value_rial
           or f.units is distinct from r.units
    ) then
        raise exception 'fact_sales does not match raw.pharma_sales (rows, value or units)';
    end if;
end $$;
