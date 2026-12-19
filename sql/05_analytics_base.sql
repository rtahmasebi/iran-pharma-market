-- viewهای کمکی برای سوال‌های شرکت‌ها (Q4 تا Q7): برای هر شرکت یک ردیف، با
-- 1401 و 1402 کنار هم. سالی که فروش نداشته = 0.
-- value = sales_value_rial, volume = sales_units.

create or replace view analytics.v_supplier_yoy as
select
    s.supplier_key,
    s.supplier_name,
    coalesce(sum(f.sales_value_rial) filter (where f.sales_year = 1401), 0) as value_1401,
    coalesce(sum(f.sales_value_rial) filter (where f.sales_year = 1402), 0) as value_1402,
    coalesce(sum(f.sales_units)      filter (where f.sales_year = 1401), 0) as units_1401,
    coalesce(sum(f.sales_units)      filter (where f.sales_year = 1402), 0) as units_1402
from core.fact_sales f
join core.dim_supplier s using (supplier_key)
group by s.supplier_key, s.supplier_name;

create or replace view analytics.v_distributor_yoy as
select
    d.distributor_key,
    d.distributor_name,
    coalesce(sum(f.sales_value_rial) filter (where f.sales_year = 1401), 0) as value_1401,
    coalesce(sum(f.sales_value_rial) filter (where f.sales_year = 1402), 0) as value_1402,
    coalesce(sum(f.sales_units)      filter (where f.sales_year = 1401), 0) as units_1401,
    coalesce(sum(f.sales_units)      filter (where f.sales_year = 1402), 0) as units_1402
from core.fact_sales f
join core.dim_distributor d using (distributor_key)
group by d.distributor_key, d.distributor_name;
