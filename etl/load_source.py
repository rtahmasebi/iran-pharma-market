# فایل Excel و دو فایل seed را در SQL Server می‌ریزد.
# مقدارها بدون تغییر کپی می‌شوند، همه تمیزکاری بعداً در SQL انجام می‌شود.
# جدول‌ها باید از قبل ساخته شده باشند (sql/01 و sql/02).
#
#   python etl/load_source.py
#   python etl/load_source.py --server localhost --database pharma

import argparse
import csv
from pathlib import Path

import pyodbc
from openpyxl import load_workbook

root = Path(__file__).resolve().parent.parent
xlsx_file = root / "data" / "raw" / "Darouname1401-1402.xlsx"
seed_dir = root / "data" / "seeds"

# header در شیت -> نام ستون در raw.pharma_sales (به همان ترتیب شیت)
columns = {
    "نام شرکت تولید کننده": "manufacturer_name",
    "نام شرکت تامین کننده": "supplier_name",
    "نام صاحب برند": "brand_owner_name",
    "توزیع کننده": "distributor_name",
    "IRC": "irc",
    "کشور تولید کننده": "manufacturer_country",
    "نام برند": "brand_name_fa",
    "نام لاتین برند": "brand_name_en",
    "نام ژنریک": "generic_name",
    "نام ماده موثره": "active_ingredient",
    "تعداد فروش (بسته)": "sales_packs",
    "تعداد در بسته": "units_per_pack",
    "فروش عددی": "sales_units",
    "فروش ریالی مصرف کننده": "sales_value_rial",
    "کد ژنریک": "generic_code",
    "OTC": "otc_flag",
    "بیولوژیک": "biologic_flag",
    "ثبتی/فوریتی": "registration_type",
    "تولیدی/وارداتی": "origin_type",
    "ATC Code": "atc_code",
}


def connect(server, database):
    # جدیدترین ODBC Driver نصب‌شده، با Windows Authentication
    drivers = sorted(d for d in pyodbc.drivers() if d.startswith("ODBC Driver") and "SQL Server" in d)
    if not drivers:
        raise SystemExit("ODBC Driver for SQL Server is not installed")
    return pyodbc.connect(
        f"DRIVER={{{drivers[-1]}}};SERVER={server};DATABASE={database};"
        "Trusted_Connection=yes;TrustServerCertificate=yes"
    )


def as_text(value):
    if value is None:
        return ""
    # openpyxl برای سلولی که 12 نشان می‌دهد 12.0 برمی‌گرداند
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def read_sheet(wb, year):
    headers = [" ".join(h.split()) for h in columns]
    n = len(columns)
    found_header = False
    rows = []

    for row_no, row in enumerate(wb[year].iter_rows(values_only=True), start=1):
        cells = [as_text(v) for v in row[:n]]
        cells += [""] * (n - len(cells))

        # بالای header اصلی یک خط عنوان هست، تا رسیدن به header ردیف‌ها رد می‌شوند
        if not found_header:
            if [" ".join(c.split()) for c in cells] == headers:
                found_header = True
            continue

        if not any(c.strip() for c in cells):
            continue
        # سلول خالی در دیتابیس null می‌شود
        rows.append([int(year), row_no] + [c if c != "" else None for c in cells])

    if not found_header:
        raise SystemExit(f"header row not found in sheet {year}")
    return rows


def insert_rows(cursor, table, column_names, rows):
    marks = ", ".join("?" * len(column_names))
    sql = f"insert into {table} ({', '.join(column_names)}) values ({marks})"
    cursor.fast_executemany = True
    for start in range(0, len(rows), 10000):
        cursor.executemany(sql, rows[start:start + 10000])


def load_seed(cursor, table, file_name):
    with open(seed_dir / file_name, encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader)
        rows = [[c if c != "" else None for c in row] for row in reader]
    cursor.execute(f"truncate table {table}")
    insert_rows(cursor, table, header, rows)
    return len(rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--server", default="localhost")
    parser.add_argument("--database", default="pharma")
    args = parser.parse_args()

    conn = connect(args.server, args.database)
    cursor = conn.cursor()

    # همه در یک transaction: اگر وسط کار خطا بدهد جدول نیمه‌پر نمی‌ماند
    cursor.execute("truncate table raw.pharma_sales")
    wb = load_workbook(xlsx_file, read_only=True, data_only=True)
    raw_columns = ["source_year", "source_row"] + list(columns.values())
    for year in ("1401", "1402"):
        rows = read_sheet(wb, year)
        insert_rows(cursor, "raw.pharma_sales", raw_columns, rows)
        print(year, len(rows), "rows")

    print("atc_level1", load_seed(cursor, "ref.atc_level1", "atc_level1.csv"), "rows")
    print("company_alias", load_seed(cursor, "ref.company_alias", "company_alias.csv"), "rows")
    conn.commit()

    # باید 56,627 و 64,770 ردیف باشد، مثل شیت‌های Excel
    for year, n in cursor.execute(
            "select source_year, count(*) from raw.pharma_sales group by source_year order by source_year"):
        print("in database:", year, n)
    conn.close()
