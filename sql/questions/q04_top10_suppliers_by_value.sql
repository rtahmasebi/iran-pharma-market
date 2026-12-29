-- Q4: 10 تامین‌کننده اول از نظر فروش ریالی 1402، در مقایسه با 1401
-- تامین‌کننده‌ای که در 1401 فروش نداشته value_1401 = 0 دارد. رشدش null است،
-- چون درصد گرفتن روی صفر معنی ندارد.
create or alter view analytics.q04_top10_suppliers_by_value as
select top (10)
    row_number() over (order by value_1402 desc) as supplier_rank,
    supplier_key,
    supplier_name,
    value_1401,
    value_1402,
    value_1402 - value_1401 as value_change,
    cast(round(100.0 * (value_1402 - value_1401) / nullif(value_1401, 0), 1) as decimal(9, 1)) as value_growth_pct
from analytics.v_supplier_yoy
order by value_1402 desc;
go

select * from analytics.q04_top10_suppliers_by_value order by supplier_rank;
