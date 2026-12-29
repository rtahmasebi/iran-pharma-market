-- Q10: فروش ریالی و عددی بر اساس وضعیت OTC
-- فایل ستون OTC دارد (0 / 1 و هیچ‌وقت خالی نیست)، پس از همان استفاده می‌کنم.
-- اینکه اگر این ستون نبود چه می‌کردم در README نوشته شده است.
-- سه بررسی آخر این فایل عددهایی را می‌دهند که آنجا استفاده کرده‌ام.

-- برای هر سال و وضعیت یک ردیف، با سهم از کل همان سال
create or alter view analytics.q10_sales_by_otc_status as
with g as (
    select
        sales_year,
        iif(is_otc = 1, 'OTC', 'Rx (prescription)') as otc_status,
        sum(sales_value_rial) as sales_value_rial,
        sum(sales_units)      as sales_volume_units
    from core.fact_sales
    group by sales_year, is_otc
)
select
    sales_year,
    otc_status,
    sales_value_rial,
    sales_volume_units,
    cast(round(100.0 * sales_value_rial   / sum(sales_value_rial)   over (partition by sales_year), 2) as decimal(9, 2)) as value_share_pct,
    cast(round(100.0 * sales_volume_units / sum(sales_volume_units) over (partition by sales_year), 2) as decimal(9, 2)) as volume_share_pct
from g;
go

select * from analytics.q10_sales_by_otc_status order by sales_year, otc_status;
go

-- همان عددها با دو سال کنار هم، برای نمودار مقایسه
create or alter view analytics.q10_otc_status_yoy as
with g as (
    select
        iif(is_otc = 1, 'OTC', 'Rx (prescription)') as otc_status,
        sum(case when sales_year = 1401 then sales_value_rial end) as value_1401,
        sum(case when sales_year = 1402 then sales_value_rial end) as value_1402,
        sum(case when sales_year = 1401 then sales_units end)      as units_1401,
        sum(case when sales_year = 1402 then sales_units end)      as units_1402
    from core.fact_sales
    group by is_otc
)
select
    otc_status,
    value_1401,
    value_1402,
    units_1401,
    units_1402,
    cast(round(100.0 * (value_1402 - value_1401) / value_1401, 1) as decimal(9, 1)) as value_growth_pct,
    cast(round(100.0 * (units_1402 - units_1401) / units_1401, 1) as decimal(9, 1)) as units_growth_pct
from g;
go

select * from analytics.q10_otc_status_yoy order by otc_status;


-- بررسی‌ها برای بخش "اگر OTC flag نبود" سوال.
-- اینجا از stg.sales استفاده می‌کنم چون هنوز کد ژنریک و ماده موثره را دارد.

-- 1) آیا OTC در سطح کد ژنریک مشخص می‌شود؟ فقط 9 کد از 2,329 کد هر دو مقدار را دارند.
select
    count(*)                                          as generic_codes,
    sum(iif(otc_values > 1, 1, 0))                    as codes_with_both,
    cast(round(100.0 * sum(iif(otc_values > 1, sales_value_rial, 0))
                     / sum(sales_value_rial), 2) as decimal(9, 2)) as value_pct_of_those
from (
    select generic_code,
           count(distinct is_otc) as otc_values,
           sum(sales_value_rial)  as sales_value_rial
    from stg.sales
    group by generic_code
) g;

-- 2) همان سوال در سطح ماده موثره. اینجا هر دو حالت خیلی بیشتر با هم دیده می‌شود،
--    مثلاً قرص استامینوفن OTC است ولی تزریقی آن نیست.
select
    count(*)                                          as ingredients,
    sum(iif(otc_values > 1, 1, 0))                    as ingredients_with_both,
    cast(round(100.0 * sum(iif(otc_values > 1, sales_value_rial, 0))
                     / sum(sales_value_rial), 1) as decimal(9, 1)) as value_pct_of_those
from (
    select active_ingredient,
           count(distinct is_otc) as otc_values,
           sum(sales_value_rial)  as sales_value_rial
    from stg.sales
    group by active_ingredient
) i;

-- 3) فروش ریالی OTC در کدام گروه‌های سطح 1 ATC است و چه سهمی از هر گروه OTC است.
select
    atc_l1_code,
    cast(round(100.0 * sum(iif(is_otc = 1, sales_value_rial, null))
                     / sum(sum(iif(is_otc = 1, sales_value_rial, null))) over (), 1) as decimal(9, 1)) as pct_of_all_otc_value,
    cast(round(100.0 * coalesce(sum(iif(is_otc = 1, sales_value_rial, null)), 0)
                     / sum(sales_value_rial), 1) as decimal(9, 1))                                      as otc_pct_inside_group
from stg.sales
group by atc_l1_code
order by pct_of_all_otc_value desc;
