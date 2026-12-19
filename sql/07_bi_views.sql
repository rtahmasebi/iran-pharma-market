-- viewهایی که مدل Power BI می‌خواند. برای هر جدول مدل یک view، فقط با
-- ستون‌هایی که گزارش لازم دارد، تا تغییر در core بی‌سروصدا گزارش را
-- عوض نکند.

create schema if not exists bi;

create or replace view bi.sales as
select sales_year, product_key, distributor_key, supplier_key,
       atc_l1_code::text as atc_l1_code, is_otc,
       sales_packs, sales_units, sales_value_rial
from core.fact_sales;

create or replace view bi.product as
select product_key, irc, brand_name_fa, brand_name_en, generic_code, generic_name,
       active_ingredient, atc_code, manufacturer_name, manufacturer_country,
       origin_type, registration_type, is_biologic
from core.dim_product;

create or replace view bi.supplier as
select supplier_key, supplier_name from core.dim_supplier;

create or replace view bi.distributor as
select distributor_key, distributor_name from core.dim_distributor;

create or replace view bi.atc_level1 as
select atc_l1_code::text as atc_l1_code, atc_l1_name, atc_l1_name_fa from core.dim_atc_level1;

create or replace view bi.sales_year as
select distinct sales_year from core.fact_sales;
