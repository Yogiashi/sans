"""Python のファイルの行数を確かめる。Ruff にはファイルの行数の規則がないため。

300行を超えたら分割を検討するよう警告し、500行を超えたら失敗する。
"""

import sys
from pathlib import Path

WARN_LINES = 300
MAX_LINES = 500
# apps/api の中で調べるフォルダ（.venv などは含めない）
TARGET_DIRS = ("app", "tests", "migrations", "scripts")


def count_lines(path: Path) -> int:
    """ファイルの行数を数える。"""
    with path.open(encoding="utf-8") as file:
        return sum(1 for _ in file)


def main() -> int:
    """行数を調べ、500行を超えるファイルがあれば 1 を返す。"""
    root = Path(__file__).resolve().parents[1]
    too_long = []
    for target in TARGET_DIRS:
        for path in sorted((root / target).rglob("*.py")):
            lines = count_lines(path)
            name = path.relative_to(root)
            if lines > MAX_LINES:
                too_long.append(name)
                print(f"エラー：{name} が {lines} 行（上限 {MAX_LINES} 行）。分割する")
            elif lines > WARN_LINES:
                print(
                    f"警告：{name} が {lines} 行（{WARN_LINES} 行を超えたら分割を検討する）"
                )
    return 1 if too_long else 0


if __name__ == "__main__":
    sys.exit(main())
