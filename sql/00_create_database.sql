-- دیتابیس را اگر نباشد می‌سازد. نام آن از run_all.py می‌آید (پیش‌فرض pharma).
-- دستی:  sqlcmd -S localhost -E -C -f 65001 -v DatabaseName=pharma -i sql/00_create_database.sql
--
-- collation را خودم تعیین کرده‌ام تا به تنظیم پیش‌فرض server وابسته نباشد:
-- با Persian_100 ترتیب حروف فارسی (پ، چ، ژ، گ) در order by درست درمی‌آید.

if db_id(N'$(DatabaseName)') is null
    create database [$(DatabaseName)] collate Persian_100_CI_AS;
go

select name, collation_name from sys.databases where name = N'$(DatabaseName)';
