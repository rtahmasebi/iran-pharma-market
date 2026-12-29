-- Q6: 10 توزیع‌کننده اول از نظر فروش عددی 1402، در مقایسه با 1401
create or alter view analytics.q06_top10_distributors_by_volume as
select top (10)
    row_number() over (order by units_1402 desc) as distributor_rank,
    distributor_key,
    distributor_name,
    units_1401,
    units_1402,
    units_1402 - units_1401 as units_change,
    cast(round(100.0 * (units_1402 - units_1401) / nullif(units_1401, 0), 1) as decimal(9, 1)) as units_growth_pct
from analytics.v_distributor_yoy
order by units_1402 desc;
go

select * from analytics.q06_top10_distributors_by_volume order by distributor_rank;
