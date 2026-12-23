"""Initialize and rebuild pharmacy.db cleanly from Database.sql."""
import os
import sqlite3

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SQL_PATH = os.path.join(BASE_DIR, "Database.sql")
DB_PATH = os.path.join(BASE_DIR, "pharmacy.db")


def init_database(db_path=DB_PATH, sql_path=SQL_PATH):
    if os.path.exists(db_path):
        os.remove(db_path)

    with open(sql_path, "r", encoding="utf-8") as f:
        full_sql = f.read()

    # Execute everything up to Section 6 (DDL, Views, Triggers, Seed INSERTs, 6 UPDATEs, 5 DELETEs)
    # Section 6 SELECT queries are verified separately by run_tests.py
    marker = "-- SECTION 6:"
    setup_sql = full_sql.split(marker)[0] if marker in full_sql else full_sql

    conn = sqlite3.connect(db_path)
    conn.execute("PRAGMA foreign_keys = ON;")
    try:
        conn.executescript(setup_sql)
        conn.commit()
    finally:
        conn.close()

    return db_path


if __name__ == "__main__":
    path = init_database()
    conn = sqlite3.connect(path)
    cur = conn.cursor()
    tables = [r[0] for r in cur.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
    views = [r[0] for r in cur.execute("SELECT name FROM sqlite_master WHERE type='view' ORDER BY name")]
    triggers = [r[0] for r in cur.execute("SELECT name FROM sqlite_master WHERE type='trigger' ORDER BY name")]
    print(f"Database built successfully at: {path}")
    print(f"Tables ({len(tables)}): {', '.join(tables)}")
    print(f"Views ({len(views)}): {', '.join(views)}")
    print(f"Triggers ({len(triggers)}): {', '.join(triggers)}")
    for t in tables:
        cnt = cur.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
        print(f"  - {t:22s}: {cnt} rows")
    conn.close()
