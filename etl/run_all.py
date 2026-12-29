# دیتابیس را از فایل Excel روی SQL Server می‌سازد و جواب‌ها را در results/ می‌نویسد.
#
#   python etl/run_all.py
#   python etl/run_all.py --server .\SQLEXPRESS --database pharma_dev
#
# sqlcmd باید در PATH باشد (همراه SQL Server نصب می‌شود). اتصال با
# Windows Authentication است. دیتابیس اگر نباشد ساخته می‌شود.
# اگر هر مرحله‌ای خطا بدهد، build همان‌جا متوقف می‌شود.

import argparse
import csv
import subprocess
import sys
from pathlib import Path

from load_source import connect

root = Path(__file__).resolve().parent.parent

parser = argparse.ArgumentParser()
parser.add_argument("--server", default="localhost")
parser.add_argument("--database", default="pharma")
args = parser.parse_args()


def run_sql(script, database):
    # -b: با اولین خطا متوقف شود، -I: quoted identifier روشن، -W: خروجی بدون فاصله اضافه، -f 65001: فایل‌ها UTF-8 هستند
    print("---", script, flush=True)
    cmd = ["sqlcmd", "-S", args.server, "-d", database, "-E", "-C", "-b", "-I", "-W", "-f", "65001",
           "-v", f"DatabaseName={args.database}", "-i", script]
    if subprocess.run(cmd, cwd=root).returncode != 0:
        sys.exit(f"failed: {script}")


run_sql("sql/00_create_database.sql", "master")
run_sql("sql/01_raw_tables.sql", args.database)
run_sql("sql/02_reference.sql", args.database)

print("--- etl/load_source.py", flush=True)
done = subprocess.run([sys.executable, str(root / "etl" / "load_source.py"),
                       "--server", args.server, "--database", args.database], cwd=root)
if done.returncode != 0:
    sys.exit("loading the source files failed")

scripts = [
    "sql/03_staging.sql",
    "sql/04_core_star_schema.sql",
    "sql/05_analytics_base.sql",
]
scripts += sorted(p.relative_to(root).as_posix() for p in (root / "sql" / "questions").glob("q*.sql"))
scripts.append("sql/06_data_quality_report.sql")
scripts.append("sql/07_bi_views.sql")

for script in scripts:
    run_sql(script, args.database)

# برای هر سوال یک csv
(root / "results").mkdir(exist_ok=True)
conn = connect(args.server, args.database)
cursor = conn.cursor()
views = [row[0] for row in cursor.execute(
    "select name from sys.views "
    "where schema_id = schema_id('analytics') and name not like 'v[_]%' order by name")]
for view in views:
    cursor.execute(f"select * from analytics.{view} order by 1, 2, 3")
    with open(root / "results" / f"{view}.csv", "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(col[0] for col in cursor.description)
        for row in cursor:
            writer.writerow("" if v is None else v for v in row)
conn.close()
print("done:", len(views), "result files")
