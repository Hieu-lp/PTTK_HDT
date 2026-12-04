"""Use the official SQL verbatim, also on Python 3.11 (init_db.py needs 3.12+)."""
import argparse
from pathlib import Path
import sqlite3
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DDL = ROOT / 'database'


def create(path, seed):
    path.parent.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
        fresh = Path(tmp) / 'new.db'
        c = sqlite3.connect(fresh)
        try:
            for script in ['01_schema.sql', '02_triggers.sql', '04_views.sql'] + (['03_seed_demo.sql'] if seed else []):
                c.executescript((DDL / script).read_text(encoding='utf-8'))
            verify(c)
        finally:
            c.close()
        # Hard-link publication is atomic and never replaces a file that already exists.
        path.hardlink_to(fresh)


def verify(c):
    c.execute('PRAGMA busy_timeout=5000')
    buf = ''
    for line in (DDL / '05_verify.sql').read_text(encoding='utf-8').splitlines(True):
        buf += line
        if sqlite3.complete_statement(buf):
            cur = c.execute(buf)
            rows = cur.fetchall()
            print(buf.strip().splitlines()[-1][:46], rows[:10])
            if 'integrity_check;' in buf and rows != [('ok',)]:
                raise ValueError(rows)
            if 'foreign_key_check;' in buf and rows:
                raise ValueError(rows)
            expected = {'so_bang': 23, 'so_trigger': 45, 'so_view': 2, 'ton_am': 0,
                        'thanh_toan_success_trung': 0, 'hoan_tien_success_trung': 0, 'ton_vs_lich_su_sai': 0}
            for key, value in (r for r in rows if len(r) == 2):
                if key in expected and expected[key] != value:
                    raise ValueError((key, value))
            buf = ''


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('path', type=Path)
    parser.add_argument('--seed', action='store_true')
    parser.add_argument('--verify', action='store_true')
    a = parser.parse_args()
    if a.verify:
        with sqlite3.connect(a.path.resolve().as_uri() + '?mode=ro', uri=True) as connection:
            verify(connection)
    else:
        create(a.path, a.seed)

