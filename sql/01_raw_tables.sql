-- لایه raw: هر دو شیت Excel بدون تغییر وارد می‌شوند و همه ستون‌ها متن هستند.
-- تمیزکاری بعداً در staging انجام می‌شود، پس این جدول همیشه با فایل یکی است.
-- این فایل فقط جدول را می‌سازد؛ ردیف‌ها را etl/load_source.py از Excel می‌ریزد.

if schema_id(N'raw') is null       exec (N'create schema raw');
if schema_id(N'ref') is null       exec (N'create schema ref');
if schema_id(N'stg') is null       exec (N'create schema stg');
if schema_id(N'core') is null      exec (N'create schema core');
if schema_id(N'analytics') is null exec (N'create schema analytics');
go

drop table if exists raw.pharma_sales;

create table raw.pharma_sales (
    source_year          smallint not null,   -- نام شیت، 1401 یا 1402
    source_row           int      not null,   -- شماره ردیف در شیت
    manufacturer_name    nvarchar(200),
    supplier_name        nvarchar(200),
    brand_owner_name     nvarchar(200),
    distributor_name     nvarchar(200),
    irc                  nvarchar(50),        -- کد ثبت محصول، ممکن است با 0 شروع شود
    manufacturer_country nvarchar(100),
    brand_name_fa        nvarchar(400),
    brand_name_en        nvarchar(400),
    generic_name         nvarchar(500),
    active_ingredient    nvarchar(200),
    sales_packs          nvarchar(50),
    units_per_pack       nvarchar(50),
    sales_units          nvarchar(50),
    sales_value_rial     nvarchar(50),
    generic_code         nvarchar(50),
    otc_flag             nvarchar(10),
    biologic_flag        nvarchar(10),
    registration_type    nvarchar(50),
    origin_type          nvarchar(50),
    atc_code             nvarchar(50),
    constraint pk_raw_pharma_sales primary key (source_year, source_row)
);
