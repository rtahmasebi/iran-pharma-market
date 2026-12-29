-- Q8: فروش ریالی و عددی هر گروه سطح 1 ATC، هر دو سال
-- سطح 1 = حرف اول کد ATC (B05XA03 -> B)
create or alter view analytics.q08_sales_by_atc_level1 as
with g as (
    select
        atc_l1_code,
        coalesce(sum(case when sales_year = 1401 then sales_value_rial end), 0) as value_1401,
        coalesce(sum(case when sales_year = 1402 then sales_value_rial end), 0) as value_1402,
        coalesce(sum(case when sales_year = 1401 then sales_units end), 0)      as units_1401,
        coalesce(sum(case when sales_year = 1402 then sales_units end), 0)      as units_1402
    from core.fact_sales
    group by atc_l1_code
)
select
    a.atc_l1_code,
    a.atc_l1_name,
    a.atc_l1_short_name,
    g.value_1401,
    g.value_1402,
    g.units_1401,
    g.units_1402,
    cast(round(100.0 * (g.value_1402 - g.value_1401) / nullif(g.value_1401, 0), 1) as decimal(9, 1)) as value_growth_pct,
    cast(round(100.0 * (g.units_1402 - g.units_1401) / nullif(g.units_1401, 0), 1) as decimal(9, 1)) as units_growth_pct
from g
join core.dim_atc_level1 a on a.atc_l1_code = g.atc_l1_code;
go

select * from analytics.q08_sales_by_atc_level1 order by value_1402 desc;
