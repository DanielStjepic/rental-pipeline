from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]

def read_sql(path: Path | str) -> str:
    with open(path, encoding='utf-8') as f:
        return f.read()


