"""run.sh の結果を cc-session-analyzer の数字とまとめる。

使い方:
    python bench/report.py bench/results/<日付> [--analyzer <analyze.py のパス>]

出力:
    summary.md          公開してよい表 (費用は superpowers を 100 とした指数)
    details-private.md  金額を含む表 (公開しない。.gitignore で除外)
"""
import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ARMS = ("superpowers", "leanpowers")


def load_runs(results: Path):
    runs = []
    for line in (results / "runs.jsonl").read_text(encoding="utf-8").splitlines():
        if line.strip():
            runs.append(json.loads(line))
    return runs


def analyzer_sessions(analyzer: Path, days: int):
    with tempfile.TemporaryDirectory() as d:
        out = Path(d) / "a.json"
        subprocess.run([sys.executable, str(analyzer), "--days", str(days), "--json", str(out),
                        "--out", str(Path(d) / "a.html"), "--no-open"],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return json.loads(out.read_text(encoding="utf-8"))["sessions"]


def metrics_for(run, sessions):
    """作業フォルダ名 (project_key) を cwd に含むセッションをまとめる。"""
    key = run["project_key"].lower()
    rows = [s for s in sessions if key in (s.get("cwd") or "").lower().replace("\\", "/")]
    return {
        "sessions": len(rows),
        "plugins": sorted({s["plugin"] for s in rows}),
        "cost": sum(s["cost"] for s in rows),
        "peak_ctx": max((s["peak_ctx"] for s in rows), default=0),
        "tool_calls": sum(s["tool_calls"] for s in rows),
        "wait_min": sum(s.get("wait_time", 0) for s in rows) / 60,
        "compactions": sum(s["compactions"] for s in rows),
    }


def build_tables(runs, sessions):
    by_task = {}
    for r in runs:
        r["m"] = metrics_for(r, sessions)
        by_task.setdefault(r["task"], {})[r["arm"]] = r
    public = ["| お題 | プラグイン | 合格テスト | 費用指数 | 実行時間(分) | 最大コンテキスト | ツール呼び出し | 待機(分) | 決まった返事 |",
              "|---|---|---|---|---|---|---|---|---|"]
    private = ["| お題 | プラグイン | 推定コスト(USD) | 判定したプラグイン |", "|---|---|---|---|"]
    warnings = []
    for task in sorted(by_task):
        base = by_task[task].get("superpowers")
        base_cost = base["m"]["cost"] if base else 0
        for arm in ARMS:
            r = by_task[task].get(arm)
            if not r:
                continue
            m = r["m"]
            if m["sessions"] == 0:
                warnings.append(f"{task}/{arm}: トランスクリプトが見つからない ({r['project_key']})")
            elif m["plugins"] != [arm]:
                warnings.append(f"{task}/{arm}: 判定したプラグインが {m['plugins']}（期待は {arm}）")
            index = round(m["cost"] / base_cost * 100) if base_cost else "-"
            public.append(f"| {task} | {arm} | {r['acceptance']} | {index} | {r['seconds'] / 60:.1f} | "
                          f"{m['peak_ctx']:,} | {m['tool_calls']} | {m['wait_min']:.1f} | {r['replies']} |")
            private.append(f"| {task} | {arm} | {m['cost']:.2f} | {', '.join(m['plugins'])} |")
    return public, private, warnings


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("results", help="bench/results/<日付> のフォルダ")
    ap.add_argument("--analyzer", default=str(Path(__file__).resolve().parents[2] / "cc-session-analyzer" / "analyze.py"),
                    help="cc-session-analyzer の analyze.py (既定: リポジトリと同じ階層)")
    ap.add_argument("--days", type=int, default=3, help="analyzer に読ませる日数")
    args = ap.parse_args(argv)

    results = Path(args.results)
    runs = load_runs(results)
    sessions = analyzer_sessions(Path(args.analyzer), args.days)
    public, private, warnings = build_tables(runs, sessions)

    summary = ["# Superpowers と leanpowers の比較結果", "",
               f"モデル: Opus 5.5。各お題を1回ずつ実行した。費用は superpowers を 100 とした指数。", "",
               *public, ""]
    verdict = results / "verdict.md"
    if verdict.exists():
        summary += ["## 成果物の判定（名前を伏せて判定）", "", verdict.read_text(encoding="utf-8").strip(), ""]
    if warnings:
        summary += ["## 注意", "", *[f"- {w}" for w in warnings], ""]
    (results / "summary.md").write_text("\n".join(summary), encoding="utf-8")
    (results / "details-private.md").write_text("\n".join(["# 金額を含む詳細（公開しない）", "", *private, ""]),
                                                encoding="utf-8")
    print("\n".join(public))
    for w in warnings:
        print("注意:", w)
    print(f"\n書き出し: {results / 'summary.md'}")


if __name__ == "__main__":
    main()
