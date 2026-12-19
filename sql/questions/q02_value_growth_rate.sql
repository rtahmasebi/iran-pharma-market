-- Q2: رشد فروش ریالی، 1402 نسبت به 1401
create or replace view analytics.q02_value_growth_rate as
with y as (
    select
        sum(sales_value_rial) filter (where sales_year = 1401) as value_1401,
        sum(sales_value_rial) filter (where sales_year = 1402) as value_1402
    from core.fact_sales
)
select
    value_1401,
    value_1402,
    value_1402 - value_1401 as value_change,
    round(100.0 * (value_1402 - value_1401) / value_1401, 2) as value_growth_pct
from y;

select * from analytics.q02_value_growth_rate;
