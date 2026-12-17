"""AI 问数黄金评测集执行器。

对 ai/eval/questions.json 中的每条自然语言问题执行其"标准 SQL"（expected_sql），
在本地 DuckDB 数仓镜像（data/local/olist_local.duckdb）上验证：
  1. 标准 SQL 可执行且返回非空结果（保证题目可回答、口径可落地）；
  2. 输出每条题目的标准答案（golden result），写入 ai/eval/golden_results.json；
  3. 供评估 WrenAI / Text-to-SQL 时对比结果一致性（执行结果匹配率）。

用法:
    python local/run_local.py          # 先生成 data/local/olist_local.duckdb
    python ai/eval/run_golden_eval.py
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[2]
QUESTIONS = ROOT / "ai" / "eval" / "questions.json"
DB_PATH = ROOT / "data" / "local" / "olist_local.duckdb"
OUT_PATH = ROOT / "ai" / "eval" / "golden_results.json"


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="执行 AI 问数黄金评测集")
    parser.add_argument("--out", default=str(OUT_PATH))
    args = parser.parse_args()

    if not DB_PATH.exists():
        print(f"[fail] 未找到本地数仓镜像 {DB_PATH}，请先运行 python local/run_local.py", file=sys.stderr)
        return 1

    questions = json.loads(QUESTIONS.read_text(encoding="utf-8"))
    con = duckdb.connect(DB_PATH.as_posix(), read_only=True)
    con.execute("USE olist_dw")

    results = []
    failed = []
    try:
        for q in questions:
            try:
                cur = con.execute(q["expected_sql"])
                cols = [d[0] for d in cur.description]
                rows = [list(map(lambda v: float(v) if hasattr(v, "as_tuple") else (v if isinstance(v, (int, float, str, type(None))) else str(v)), r)) for r in cur.fetchall()]
                ok = len(rows) > 0
                status = "PASS" if ok else "FAIL"
                print(f"[{status}] {q['id']} ({q['category']}/{q['difficulty']}) rows={len(rows)}  {q['question']}")
                if not ok:
                    failed.append(q["id"])
                results.append({**q, "status": status, "columns": cols, "rows": rows})
            except Exception as exc:
                print(f"[FAIL] {q['id']} 执行失败: {exc}")
                failed.append(q["id"])
                results.append({**q, "status": "FAIL", "error": str(exc), "rows": []})
    finally:
        con.close()

    Path(args.out).write_text(json.dumps(results, ensure_ascii=False, indent=2, default=str) + "\n", encoding="utf-8")
    print(f"\n共 {len(questions)} 条题目，通过 {len(questions) - len(failed)} 条，失败 {len(failed)} 条 -> {args.out}")
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
