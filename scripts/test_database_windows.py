"""Run the unmodified 24 upstream tests with deterministic SQLite handle cleanup on Windows."""
import functools
from pathlib import Path
import sqlite3
import sys
import unittest
from unittest.mock import patch


class CloseAfterContext(sqlite3.Connection):
    def __exit__(self, *exc):
        try:
            return super().__exit__(*exc)
        finally:
            self.close()


if __name__ == '__main__':
    # Upstream uses a context (commit/rollback, not close) for the fixture in
    # test_two_writers_must_serialize. Windows cannot unlink that open file.
    # Test SQL, assertions, locking timeouts and concurrent handles are unchanged.
    root = Path(__file__).resolve().parents[1]
    suite = unittest.defaultTestLoader.discover(str(root / 'database/tests'))
    factory = functools.partial(sqlite3.connect, factory=CloseAfterContext)
    with patch.object(sqlite3, 'connect', factory):
        result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(not result.wasSuccessful())
