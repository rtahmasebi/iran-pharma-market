-- Q7: فروش ریالی همان 10 توزیع‌کننده، به ترتیب Q6
create or alter view analytics.q07_top10_distributors_value as
select
    t.distributor_rank,
    t.distributor_name,
    y.value_1401,
    y.value_1402,
    y.value_1402 - y.value_1401 as value_change,
    cast(round(100.0 * (y.value_1402 - y.value_1401) / nullif(y.value_1401, 0), 1) as decimal(9, 1)) as value_growth_pct
from analytics.q06_top10_distributors_by_volume t
join analytics.v_distributor_yoy y on y.distributor_key = t.distributor_key;
go

select * from analytics.q07_top10_distributors_value order by distributor_rank;
