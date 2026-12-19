-- لایه raw: هر دو شیت Excel بدون تغییر وارد می‌شوند و همه ستون‌ها text هستند.
-- تمیزکاری بعداً در staging انجام می‌شود، پس این جدول همیشه با فایل یکی است.
-- از ریشه repo اجرا شود:  psql -d pharma -f sql/01_raw_load.sql

create schema if not exists raw;
create schema if not exists ref;
create schema if not exists stg;
create schema if not exists core;
create schema if not exists analytics;

drop table if exists raw.pharma_sales cascade;

create table raw.pharma_sales (
    source_year          smallint not null,   -- نام شیت، 1401 یا 1402
    source_row           integer  not null,   -- شماره ردیف در شیت
    manufacturer_name    text,
    supplier_name        text,
    brand_owner_name     text,
    distributor_name     text,
    irc                  text,                -- کد ثبت محصول، ممکن است با 0 شروع شود
    manufacturer_country text,
    brand_name_fa        text,
    brand_name_en        text,
    generic_name         text,
    active_ingredient    text,
    sales_packs          text,
    units_per_pack       text,
    sales_units          text,
    sales_value_rial     text,
    generic_code         text,
    otc_flag             text,
    biologic_flag        text,
    registration_type    text,
    origin_type          text,
    atc_code             text,
    primary key (source_year, source_row)
);

\copy raw.pharma_sales from 'data/csv/pharma_sales_1401.csv' with (format csv, header true, encoding 'UTF8')
\copy raw.pharma_sales from 'data/csv/pharma_sales_1402.csv' with (format csv, header true, encoding 'UTF8')

-- باید 56,627 و 64,770 ردیف باشد، مثل شیت‌های Excel
select source_year, count(*) as row_count
from raw.pharma_sales
group by source_year
order by source_year;
