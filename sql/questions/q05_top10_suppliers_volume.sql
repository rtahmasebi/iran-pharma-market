-- Q5: فروش عددی همان 10 تامین‌کننده، به ترتیب Q4
-- لیست از view Q4 خوانده می‌شود تا هر دو همیشه همان شرکت‌ها را نشان بدهند
create or alter view analytics.q05_top10_suppliers_volume as
select
    t.supplier_rank,
    t.supplier_name,
    y.units_1401,
    y.units_1402,
    y.units_1402 - y.units_1401 as units_change,
    cast(round(100.0 * (y.units_1402 - y.units_1401) / nullif(y.units_1401, 0), 1) as decimal(9, 1)) as units_growth_pct
from analytics.q04_top10_suppliers_by_value t
join analytics.v_supplier_yoy y on y.supplier_key = t.supplier_key;
go

select * from analytics.q05_top10_suppliers_volume order by supplier_rank;
