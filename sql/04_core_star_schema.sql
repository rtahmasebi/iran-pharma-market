-- Star schema.
--
--               dim_supplier     dim_distributor
--                      \             /
--  dim_atc_level1 ---- fact_sales ---- dim_product
--
-- هر ردیف fact = یک محصول (IRC) که یک توزیع‌کننده در یک سال فروخته است.

drop table if exists core.fact_sales;
drop table if exists core.dim_product;
drop table if exists core.dim_supplier;
drop table if exists core.dim_distributor;
drop table if exists core.dim_atc_level1;

create table core.dim_atc_level1 (
    atc_l1_code       char(1)       not null constraint pk_dim_atc_level1 primary key,
    atc_l1_name       nvarchar(100) not null,
    atc_l1_short_name nvarchar(50)  not null,
    atc_l1_name_fa    nvarchar(100) not null
);
insert into core.dim_atc_level1 (atc_l1_code, atc_l1_name, atc_l1_short_name, atc_l1_name_fa)
select atc_l1_code, atc_l1_name, atc_l1_short_name, atc_l1_name_fa from ref.atc_level1;

create table core.dim_supplier (
    supplier_key  int identity(1, 1) not null constraint pk_dim_supplier primary key,
    supplier_name nvarchar(200) not null constraint uq_dim_supplier_name unique
);
insert into core.dim_supplier (supplier_name)
select distinct supplier_name from stg.sales order by supplier_name;

create table core.dim_distributor (
    distributor_key  int identity(1, 1) not null constraint pk_dim_distributor primary key,
    distributor_name nvarchar(200) not null constraint uq_dim_distributor_name unique
);
insert into core.dim_distributor (distributor_name)
select distinct distributor_name from stg.sales order by distributor_name;

-- برای هر IRC یک ردیف؛ اگر مشخصات بین سال‌ها فرق کند، آخرین سال نگه داشته می‌شود
create table core.dim_product (
    product_key          int identity(1, 1) not null constraint pk_dim_product primary key,
    irc                  nvarchar(50) not null constraint uq_dim_product_irc unique,
    brand_name_fa        nvarchar(400),
    brand_name_en        nvarchar(400),
    generic_code         int,
    generic_name         nvarchar(500),
    active_ingredient    nvarchar(200),
    atc_code             nvarchar(50),
    manufacturer_name    nvarchar(200),
    manufacturer_country nvarchar(100),
    is_biologic          bit,
    origin_type          nvarchar(50),
    registration_type    nvarchar(50)
);

with ranked as (
    select *,
           row_number() over (partition by irc
                              order by sales_year desc,
                                       iif(sales_value_rial is null, 1, 0),
                                       sales_value_rial desc,
                                       source_row) as rn
    from stg.sales
)
insert into core.dim_product (irc, brand_name_fa, brand_name_en, generic_code, generic_name,
                              active_ingredient, atc_code, manufacturer_name, manufacturer_country, is_biologic,
                              origin_type, registration_type)
select irc, brand_name_fa, brand_name_en, generic_code, generic_name,
       active_ingredient, atc_code, manufacturer_name, manufacturer_country, is_biologic,
       origin_type, registration_type
from ranked
where rn = 1
order by irc;

create table core.fact_sales (
    sales_year       smallint not null,
    product_key      int      not null constraint fk_fact_product     references core.dim_product (product_key),
    distributor_key  int      not null constraint fk_fact_distributor references core.dim_distributor (distributor_key),
    supplier_key     int      not null constraint fk_fact_supplier    references core.dim_supplier (supplier_key),
    atc_l1_code      char(1)  not null constraint fk_fact_atc_level1  references core.dim_atc_level1 (atc_l1_code),
    is_otc           bit      not null,        -- اینجا مانده چون برای هر سال جدا گزارش می‌شود
    sales_packs      bigint   not null,
    sales_units      bigint   not null,        -- فروش عددی
    sales_value_rial decimal(20, 0) not null,  -- فروش ریالی، قیمت مصرف‌کننده
    source_row       int      not null,
    -- grain همین است. اگر ردیفی در منبع تکراری باشد، load همین‌جا خطا می‌دهد.
    constraint pk_fact_sales primary key (sales_year, product_key, distributor_key)
);

insert into core.fact_sales (sales_year, product_key, distributor_key, supplier_key, atc_l1_code,
                             is_otc, sales_packs, sales_units, sales_value_rial, source_row)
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

create index ix_fact_sales_supplier    on core.fact_sales (supplier_key);
create index ix_fact_sales_distributor on core.fact_sales (distributor_key);
go

-- مقایسه با جدول raw: تعداد ردیف، فروش ریالی و فروش عددی هر سال باید یکی باشد
drop table if exists #check;

select coalesce(f.sales_year, r.source_year) as sales_year,
       f.n as fact_rows,
       r.n as raw_rows,
       f.value_rial as fact_value_rial,
       r.value_rial as raw_value_rial,
       f.units as fact_units,
       r.units as raw_units
into #check
from (select sales_year, count(*) as n, sum(sales_value_rial) as value_rial, sum(sales_units) as units
      from core.fact_sales group by sales_year) f
full join (select source_year, count(*) as n,
                  sum(cast(nullif(trim(sales_value_rial), N'') as decimal(38, 0))) as value_rial,
                  sum(cast(nullif(trim(sales_units), N'') as bigint))             as units
           from raw.pharma_sales group by source_year) r on r.source_year = f.sales_year;

select sales_year, fact_rows, raw_rows, fact_value_rial,
       iif(fact_value_rial = raw_value_rial, 'yes', 'no') as value_ok,
       iif(fact_units = raw_units, 'yes', 'no')           as units_ok
from #check
order by sales_year;

-- اگر سالی یکی نباشد build متوقف می‌شود
if exists (
    select 1 from #check
    where fact_rows is null or raw_rows is null
       or fact_rows <> raw_rows
       or fact_value_rial <> raw_value_rial
       or fact_units <> raw_units
)
    throw 50002, N'fact_sales does not match raw.pharma_sales (rows, value or units)', 1;
