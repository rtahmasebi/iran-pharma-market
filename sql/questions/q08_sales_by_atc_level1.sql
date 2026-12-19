-- Q8: فروش ریالی و عددی هر گروه سطح 1 ATC، هر دو سال
-- سطح 1 = حرف اول کد ATC (B05XA03 -> B)
create or replace view analytics.q08_sales_by_atc_level1 as
with g as (
    select
        atc_l1_code,
        coalesce(sum(sales_value_rial) filter (where sales_year = 1401), 0) as value_1401,
        coalesce(sum(sales_value_rial) filter (where sales_year = 1402), 0) as value_1402,
        coalesce(sum(sales_units)      filter (where sales_year = 1401), 0) as units_1401,
        coalesce(sum(sales_units)      filter (where sales_year = 1402), 0) as units_1402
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
    round(100.0 * (g.value_1402 - g.value_1401) / nullif(g.value_1401, 0), 1) as value_growth_pct,
    round(100.0 * (g.units_1402 - g.units_1401) / nullif(g.units_1401, 0), 1) as units_growth_pct
from g
join core.dim_atc_level1 a using (atc_l1_code);

select * from analytics.q08_sales_by_atc_level1 order by value_1402 desc;
