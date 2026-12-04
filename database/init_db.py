#!/usr/bin/env python3
"""Initialize a NEW POS SQLite DB directly from SQL. No migration, no implicit overwrite."""
import argparse
from pathlib import Path
import sqlite3

ROOT = Path(__file__).resolve().parent
DDL = ('01_schema.sql', '02_triggers.sql', '04_views.sql')


def initialize(path, seed=False):
    path = Path(path).expanduser().resolve()
    path.parent.mkdir(parents=True,exist_ok=True)
    if path.exists():
        raise FileExistsError(f'Da ton tai: {path}. KHONG ghi de, de bao ve du lieu. Hay dung duong dan moi.')
    try:
        with sqlite3.connect(path) as conn:
            conn.execute('PRAGMA foreign_keys = ON')
            conn.execute('PRAGMA busy_timeout = 5000')
            conn.execute('PRAGMA journal_mode = WAL')
            for name in DDL:
                conn.executescript((ROOT / name).read_text(encoding='utf-8'))
            if seed:
                conn.executescript((ROOT / '03_seed_demo.sql').read_text(encoding='utf-8'))
            fk_errors=conn.execute('PRAGMA foreign_key_check').fetchall()
            integrity=conn.execute('PRAGMA integrity_check').fetchone()[0]
            count=conn.execute("SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'").fetchone()[0]
            if fk_errors or integrity!='ok' or count!=23:
                raise RuntimeError(f'CSDL khong hop le: count={count}, fk={fk_errors}, integrity={integrity}')
            print(f'[PASS] DB: {path}')
            print(f'[PASS] 23 bang, {conn.execute("SELECT COUNT(*) FROM sqlite_master WHERE type=\'trigger\'").fetchone()[0]} triggers, {conn.execute("SELECT COUNT(*) FROM sqlite_master WHERE type=\'view\'").fetchone()[0]} views')
            print(f'[PASS] integrity_check={integrity}; foreign_key_check=0 loi; seed={seed}')
    except Exception:
        # Only the file newly created by THIS invocation is deleted; existing file is protected above.
        for fn in (path, Path(str(path)+'-shm'), Path(str(path)+'-wal')):
            try: fn.unlink(missing_ok=True)
            except OSError: pass
        raise


if __name__=='__main__':
    p=argparse.ArgumentParser(description='Tao CSDL POS voi 23 bang tu SQL goc, khong migration')
    p.add_argument('--output',required=True,help='Duong dan file .db moi (VD: E:\\HDT_Project\\data\\pos.db)')
    p.add_argument('--seed',action='store_true',help='Chen du lieu demo - chi dung cho dev/test')
    args=p.parse_args()
    initialize(args.output,args.seed)
