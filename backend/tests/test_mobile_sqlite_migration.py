"""Exercise production SQL with SQLite; phone sqflite lifecycle is a separate device check."""
import re
import sqlite3
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2] / "mobile/lib/services/sqlite_session_storage.dart"


def test_v3_to_v4_preserves_sessions_and_frames():
    source = SOURCE.read_text(encoding="utf-8")
    create_session = re.search(r"CREATE TABLE sessions \(.*?\n          \)", source, re.S).group()
    create_frames = re.search(r"CREATE TABLE frames \(.*?\n          \)", source, re.S).group()
    old_schema = create_session.replace("context_json TEXT NOT NULL DEFAULT '{}',", "")
    migration = re.search(r"ALTER TABLE sessions ADD COLUMN context_json[^\"]+", source).group()
    with sqlite3.connect(":memory:") as db:
        db.execute(old_schema)
        db.execute(create_frames)
        columns = [row[1] for row in db.execute("PRAGMA table_info(sessions)") if row[1] != "id"]
        values = ["{}" if name.endswith("_json") else 1 for name in columns]
        db.execute(f"INSERT INTO sessions ({','.join(columns)}) VALUES ({','.join('?' for _ in values)})", values)
        db.execute("INSERT INTO frames(session_id,offset_ms,sequence,loads_json) VALUES(1,20,1,'[1,2,3,4,5,6,7,8]')")
        db.execute(migration)
        assert db.execute("SELECT context_json FROM sessions").fetchone()[0] == "{}"
        assert db.execute("SELECT loads_json FROM frames").fetchone()[0] == "[1,2,3,4,5,6,7,8]"
        assert db.execute("SELECT COUNT(*) FROM sessions").fetchone()[0] == 1


def test_new_session_schema_accepts_context():
    source = SOURCE.read_text(encoding="utf-8")
    sql = re.search(r"CREATE TABLE sessions \(.*?\n          \)", source, re.S).group()
    with sqlite3.connect(":memory:") as db:
        db.execute(sql)
        assert "context_json" in [row[1] for row in db.execute("PRAGMA table_info(sessions)")]
