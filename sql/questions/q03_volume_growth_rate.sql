-- Q3: رشد فروش عددی، 1402 نسبت به 1401
-- volume = تعداد واحد فروخته‌شده (ستون "فروش عددی" در منبع)
create or alter view analytics.q03_volume_growth_rate as
with y as (
    select
        sum(case when sales_year = 1401 then sales_units end) as units_1401,
        sum(case when sales_year = 1402 then sales_units end) as units_1402
    from core.fact_sales
)
select
    units_1401,
    units_1402,
    units_1402 - units_1401 as units_change,
    cast(round(100.0 * (units_1402 - units_1401) / units_1401, 2) as decimal(9, 2)) as units_growth_pct
from y;
go

select * from analytics.q03_volume_growth_rate;
