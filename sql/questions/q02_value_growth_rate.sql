-- Q2: رشد فروش ریالی، 1402 نسبت به 1401
create or alter view analytics.q02_value_growth_rate as
with y as (
    select
        sum(case when sales_year = 1401 then sales_value_rial end) as value_1401,
        sum(case when sales_year = 1402 then sales_value_rial end) as value_1402
    from core.fact_sales
)
select
    value_1401,
    value_1402,
    value_1402 - value_1401 as value_change,
    cast(round(100.0 * (value_1402 - value_1401) / value_1401, 2) as decimal(9, 2)) as value_growth_pct
from y;
go

select * from analytics.q02_value_growth_rate;
