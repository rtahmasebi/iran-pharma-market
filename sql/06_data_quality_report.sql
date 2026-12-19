-- کیفیت داده: منبع چه ایرادهایی دارد، هر کدام چند ردیف است و آن ردیف‌ها چه سهمی
-- از فروش ریالی سال دارند. هیچ‌کدام از این ردیف‌ها حذف نمی‌شود.

create or replace view analytics.data_quality_report as
select
    c.check_order,
    c.issue,
    s.sales_year,
    count(*)                                 as row_count,
    sum(coalesce(s.sales_value_rial, 0))     as value_rial,
    round(100.0 * sum(coalesce(s.sales_value_rial, 0)) / max(t.total_value), 3) as pct_of_year_value
from stg.sales s
join (select sales_year, sum(sales_value_rial) as total_value
      from stg.sales group by 1) t using (sales_year)
cross join lateral (values
    (1,  'supplier name changed between years (fixed with alias table)',    s.supplier_renamed),
    (2,  'distributor name changed between years (fixed with alias table)', s.distributor_renamed),
    (3,  'ATC code missing, filled from generic code',                      s.atc_source = 'from generic code'),
    (4,  'ATC code missing, filled from active ingredient',                 s.atc_source = 'from active ingredient'),
    (5,  'ATC code missing, could not be filled (group U)',                 s.atc_source = 'missing'),
    (6,  'ATC code in lower case',                                          s.atc_source = 'reported, lower case'),
    (7,  'negative packs, units or value (kept)',                           s.flag_negative),
    (8,  'value but zero units (kept)',                                     s.flag_value_no_units),
    (9,  'units but zero or empty value (kept, value = 0)',                 s.flag_units_no_value),
    (10, 'units not equal to packs x units per pack (source units kept)',   s.flag_units_vs_packs)
) as c (check_order, issue, hit)
where c.hit
group by c.check_order, c.issue, s.sales_year;

select * from analytics.data_quality_report order by check_order, sales_year;

-- محصول‌هایی که OTC flag آن‌ها در دو سال یکی نیست
select count(*) as products_with_changed_otc_flag
from (select irc from stg.sales group by irc having count(distinct is_otc) > 1) x;

-- 10 تای اول با نام‌ها همان‌طور که در فایل‌ها نوشته شده، قبل از جدول alias.
-- این جواب غلط است: شرکت‌هایی که نامشان عوض شده در 1401 با 0 دیده می‌شوند.
select supplier_name_source,
       coalesce(sum(sales_value_rial) filter (where sales_year = 1401), 0) as value_1401,
       coalesce(sum(sales_value_rial) filter (where sales_year = 1402), 0) as value_1402
from stg.sales
group by 1
order by value_1402 desc
limit 10;

select distributor_name_source,
       coalesce(sum(sales_units) filter (where sales_year = 1401), 0) as units_1401,
       coalesce(sum(sales_units) filter (where sales_year = 1402), 0) as units_1402
from stg.sales
group by 1
order by units_1402 desc
limit 10;
