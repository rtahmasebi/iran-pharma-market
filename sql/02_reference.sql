-- جدول‌های مرجع. هر دو از فایل‌های csv کوچکی در data/seeds می‌آیند که دستی نگه می‌دارم.

-- گروه‌های سطح 1 ATC (حرف اول کد ATC)، و U برای ردیف‌هایی که کد ندارند
drop table if exists ref.atc_level1 cascade;
create table ref.atc_level1 (
    atc_l1_code       char(1) primary key,
    atc_l1_name       text not null,
    atc_l1_short_name text not null,
    atc_l1_name_fa    text not null
);
\copy ref.atc_level1 from 'data/seeds/atc_level1.csv' with (format csv, header true, encoding 'UTF8')

-- نام شرکت‌هایی که بین دو فایل عوض شده.
-- source_name املای 1401 است و canonical_name املای 1402 که همان را نگه می‌دارم.
-- با عوض شدن نام شرکت، IRC محصول همان می‌ماند. برای همین نام‌ها را از روی
-- IRCهای مشترک تطبیق دادم: shared_irc_pct یعنی چند درصد از IRCهای نام قدیم
-- در 1402 زیر نام جدید آمده است.
drop table if exists ref.company_alias cascade;
create table ref.company_alias (
    entity_type    text not null check (entity_type in ('supplier', 'distributor')),
    source_name    text not null,
    canonical_name text not null,
    shared_irc_pct numeric,
    confidence     text,
    note           text,
    primary key (entity_type, source_name)
);
\copy ref.company_alias from 'data/seeds/company_alias.csv' with (format csv, header true, encoding 'UTF8')

select entity_type, count(*) as pairs
from ref.company_alias
group by entity_type;
