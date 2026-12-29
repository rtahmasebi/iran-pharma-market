-- جدول‌های مرجع. هر دو از فایل‌های csv کوچکی در data/seeds می‌آیند که دستی نگه می‌دارم.
-- این فایل جدول‌ها را می‌سازد و etl/load_source.py آن‌ها را پر می‌کند.

-- گروه‌های سطح 1 ATC (حرف اول کد ATC)، و U برای ردیف‌هایی که کد ندارند
drop table if exists ref.atc_level1;
create table ref.atc_level1 (
    atc_l1_code       char(1)       not null constraint pk_ref_atc_level1 primary key,
    atc_l1_name       nvarchar(100) not null,
    atc_l1_short_name nvarchar(50)  not null,
    atc_l1_name_fa    nvarchar(100) not null
);

-- نام شرکت‌هایی که بین دو فایل عوض شده.
-- source_name املای 1401 است و canonical_name املای 1402 که همان را نگه می‌دارم.
-- با عوض شدن نام شرکت، IRC محصول همان می‌ماند. برای همین نام‌ها را از روی
-- IRCهای مشترک تطبیق دادم: shared_irc_pct یعنی چند درصد از IRCهای نام قدیم
-- در 1402 زیر نام جدید آمده است.
drop table if exists ref.company_alias;
create table ref.company_alias (
    entity_type    varchar(20)   not null
        constraint ck_company_alias_type check (entity_type in ('supplier', 'distributor')),
    source_name    nvarchar(200) not null,
    canonical_name nvarchar(200) not null,
    shared_irc_pct decimal(5, 1),
    confidence     nvarchar(20),
    note           nvarchar(400),
    constraint pk_ref_company_alias primary key (entity_type, source_name)
);
