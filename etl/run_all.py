# دیتابیس را از فایل Excel می‌سازد و جواب‌ها را در results/ می‌نویسد.
# روی Windows، Linux و macOS یکسان کار می‌کند.
#
#   python etl/run_all.py
#   python etl/run_all.py --database pharma_dev --skip-extract
#
# psql باید در PATH باشد (یا پوشه آن در متغیر PG_BIN).
# دیتابیس باید از قبل وجود داشته باشد (createdb pharma).
# اگر هر مرحله‌ای خطا بدهد، build همان‌جا متوقف می‌شود.

import argparse
import os
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent

parser = argparse.ArgumentParser()
parser.add_argument("--database", default="pharma")
parser.add_argument("--skip-extract", action="store_true", help="use the csv files that are already in data/csv")
args = parser.parse_args()

psql = "psql"
if os.environ.get("PG_BIN"):
    psql = str(Path(os.environ["PG_BIN"]) / "psql")

env = dict(os.environ, PGCLIENTENCODING="UTF8", PGOPTIONS="--client-min-messages=warning")


def run_psql(*extra, capture=False):
    cmd = [psql, "-d", args.database, "-X", "-v", "ON_ERROR_STOP=1", "-P", "pager=off", *extra]
    result = subprocess.run(cmd, cwd=root, env=env, text=True, encoding="utf-8",
                            stdout=subprocess.PIPE if capture else None)
    if result.returncode != 0:
        sys.exit(f"failed: {' '.join(extra)}")
    return result.stdout


if not args.skip_extract:
    done = subprocess.run([sys.executable, str(root / "etl" / "01_excel_to_csv.py")], cwd=root)
    if done.returncode != 0:
        sys.exit("excel export failed")

# مسیرها نسبت به ریشه repo هستند چون فایل‌های sql در \copy مسیر نسبی دارند
scripts = [
    "sql/01_raw_load.sql",
    "sql/02_reference.sql",
    "sql/03_staging.sql",
    "sql/04_core_star_schema.sql",
    "sql/05_analytics_base.sql",
]
scripts += sorted(p.relative_to(root).as_posix() for p in (root / "sql" / "questions").glob("q*.sql"))
scripts.append("sql/06_data_quality_report.sql")
scripts.append("sql/07_bi_views.sql")

for script in scripts:
    print("---", script, flush=True)
    run_psql("-f", script)

# برای هر سوال یک csv
(root / "results").mkdir(exist_ok=True)
views = run_psql("-A", "-t", "-c",
                 "select table_name from information_schema.views "
                 "where table_schema = 'analytics' and table_name not like 'v\\_%' order by 1",
                 capture=True)
for view in views.split():
    run_psql("-q", "-c",
             f"\\copy (select * from analytics.{view} order by 1, 2, 3) "
             f"to 'results/{view}.csv' with (format csv, header true, encoding 'UTF8')")
print("done:", len(views.split()), "result files")
