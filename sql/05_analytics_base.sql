-- viewهای کمکی برای سوال‌های شرکت‌ها (Q4 تا Q7): برای هر شرکت یک ردیف، با
-- 1401 و 1402 کنار هم. سالی که فروش نداشته = 0.
-- value = sales_value_rial, volume = sales_units.

create or alter view analytics.v_supplier_yoy as
select
    s.supplier_key,
    s.supplier_name,
    coalesce(sum(case when f.sales_year = 1401 then f.sales_value_rial end), 0) as value_1401,
    coalesce(sum(case when f.sales_year = 1402 then f.sales_value_rial end), 0) as value_1402,
    coalesce(sum(case when f.sales_year = 1401 then f.sales_units end), 0)      as units_1401,
    coalesce(sum(case when f.sales_year = 1402 then f.sales_units end), 0)      as units_1402
from core.fact_sales f
join core.dim_supplier s on s.supplier_key = f.supplier_key
group by s.supplier_key, s.supplier_name;
go

create or alter view analytics.v_distributor_yoy as
select
    d.distributor_key,
    d.distributor_name,
    coalesce(sum(case when f.sales_year = 1401 then f.sales_value_rial end), 0) as value_1401,
    coalesce(sum(case when f.sales_year = 1402 then f.sales_value_rial end), 0) as value_1402,
    coalesce(sum(case when f.sales_year = 1401 then f.sales_units end), 0)      as units_1401,
    coalesce(sum(case when f.sales_year = 1402 then f.sales_units end), 0)      as units_1402
from core.fact_sales f
join core.dim_distributor d on d.distributor_key = f.distributor_key
group by d.distributor_key, d.distributor_name;
go
