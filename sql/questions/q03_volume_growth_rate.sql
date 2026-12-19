-- Q3: رشد فروش عددی، 1402 نسبت به 1401
-- volume = تعداد واحد فروخته‌شده (ستون "فروش عددی" در منبع)
create or replace view analytics.q03_volume_growth_rate as
with y as (
    select
        sum(sales_units) filter (where sales_year = 1401) as units_1401,
        sum(sales_units) filter (where sales_year = 1402) as units_1402
    from core.fact_sales
)
select
    units_1401,
    units_1402,
    units_1402 - units_1401 as units_change,
    round(100.0 * (units_1402 - units_1401) / units_1401, 2) as units_growth_pct
from y;

select * from analytics.q03_volume_growth_rate;
