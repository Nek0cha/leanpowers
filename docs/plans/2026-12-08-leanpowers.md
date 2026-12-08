# leanpowers 実装計画

**Spec:** `docs/specs/2026-12-08-leanpowers-design.md`
**進め方:** Native（メインのセッションで実装する）

## 全体の制約
- フックは Bash（Git Bash）で書き、外部コマンドへの依存を最小にする（jq は使わない。テストでは使ってよい）。
- 常駐量：`rules/core.md` 20行以内、スキル説明文は1つ2行以内、SessionStart の追加行は2行以内、合計で日本語2,000文字程度。
- ファイル、コメント、文書は標準語で書く。

## 確認の焦点
1. `sleep` という語を含むが待機ではないコマンド（`grep sleep`、`git log --grep=sleep`、`echo "sleep 5"`）を止めない。
2. ブランチ名に `/` を含む、detached HEAD、git でないフォルダで、引き継ぎメモのパスが壊れない。
3. remote の URL が HTTPS（`https://github.com/o/r.git`）でも SSH（`git@github.com:o/r.git`）でも同じ `<owner>/<repo>` になる。
4. 常駐ルールに `"` や `\` や改行が入っても、SessionStart の JSON が壊れない。
5. Windows のパス（`C:\...`）でも `CLAUDE_PLUGIN_ROOT` から `wait-log.sh` のパスを正しく出す。

---

### Task 1: 雛形
- Create: `.claude-plugin/plugin.json`（name `leanpowers`、version `0.1.0`）、`.claude-plugin/marketplace.json`（ローカル用マーケットプレイス `leanpowers`）、`scripts/wait-log.sh`（既存をコピー）、`.gitignore`、`README.md`。
- `git init`、最初のコミット。

### Task 2: block-sleep フック
- Create: `hooks/block-sleep.sh`、`tests/test-block-sleep.sh`。
- 入力：stdin の PreToolUse JSON（`tool_name`、`tool_input.command`）。
- 出力：止めるときだけ `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"..."}}`。止めないときは何も出さず exit 0。
- テスト（止める）：`sleep 5`、`sleep 2`、`sleep 10 && cat log`、`Start-Sleep -Seconds 3`、`Start-Sleep 5`、`while ! curl -s x; do sleep 1; done`、`until grep -q Done log; do sleep 2; done`、`for i in 1 2 3; do sleep 1; done`。
- テスト（止めない）：`sleep 0.5`、`sleep 1`、`Start-Sleep -Milliseconds 500`、`wait-log.sh log 'Done' '' 60`、`grep sleep file`、`git log --grep=sleep`、`echo "sleep 5"`。

### Task 3: SessionStart フックと常駐ルール
- Create: `rules/core.md`、`scripts/handoff-path.sh`、`hooks/session-start.sh`、`hooks/hooks.json`、`tests/test-session-start.sh`、`tests/test-handoff-path.sh`。
- `handoff-path.sh [dir]`：引き継ぎメモのパスを1行で出力する（spec 5.9 の規則）。handoff スキルからも使う。
- テスト：HTTPS と SSH の remote、remote なし、`feature/foo` → `feature__foo.md`、detached HEAD → `_detached.md`、git でない → `_local/<名前>/_nogit.md`。
- `session-start.sh`：出力が正しい JSON（jq で検査）で、`additionalContext` に core.md 全文、`wait-log.sh` のパス、メモがあるときだけメモの行を含む。

### Task 4: スキルと /handoff
- Create: `skills/{design,build,debug,long-running,handoff}/SKILL.md`、`commands/handoff.md`。
- 中身は spec 5.3〜5.6、5.9 のとおり。説明文は2行以内。

### Task 5: ローカルに入れて確かめる
- `claude plugin marketplace add <フォルダ>` と `claude plugin install leanpowers@leanpowers`。
- `claude plugin details leanpowers` で常駐トークンを確認。
- 新しいセッションでフックが動くことを確認（`claude -p` で1回）。
- Superpowers の無効化は利用者が行う。

### Task 6: cc-session-analyzer に期間指定
- Modify: `cc-session-analyzer/analyze.py` の `main`（`--since`、`--until`、`YYYY-MM-DD`）。`--days` と併用したときは `--since` を優先する。
- 確認：`--since 2026-11-08 --until 2026-12-08 --json` を実行し、セッション数が `--days 30` とほぼ同じになる。
