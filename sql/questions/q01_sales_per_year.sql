-- Q1: فروش ریالی و فروش عددی هر سال
create or alter view analytics.q01_sales_per_year as
select
    sales_year,
    sum(sales_value_rial) as sales_value_rial,
    sum(sales_units)      as sales_volume_units
from core.fact_sales
group by sales_year;
go

select * from analytics.q01_sales_per_year order by sales_year;
