#!/usr/bin/env bash
# SessionStart フック: 常駐ルール、wait-log.sh のパス、引き継ぎメモの有無を
# hookSpecificOutput.additionalContext として返す。

root=${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
root=${root//\\//}
# Git Bash の /c/... は Read ツールが別の場所と解釈するので C:/... に直す
if command -v cygpath > /dev/null 2>&1; then
  root=$(cygpath -m "$root")
fi

ctx=$(cat "$root/rules/core.md" 2>/dev/null)
ctx+=$'\n'"- wait-log.sh: $root/scripts/wait-log.sh"

memo=$(bash "$root/scripts/handoff-path.sh" "$PWD" 2>/dev/null)
if [ -n "$memo" ] && [ -f "$memo" ]; then
  when=$(date -r "$memo" '+%Y-%m-%d %H:%M' 2>/dev/null)
  ctx+=$'\n'"- このブランチの引き継ぎメモ: $memo (更新 $when)"
fi

# JSON 文字列としてエスケープする
esc=${ctx//\\/\\\\}
esc=${esc//\"/\\\"}
esc=${esc//$'\t'/\\t}
esc=${esc//$'\r'/}
esc=${esc//$'\n'/\\n}

# Git Bash では stdout が先に閉じられると printf が失敗することがあるので、
# SIGPIPE を無視して書き込みエラーを捨てる。
trap '' PIPE
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$esc" 2>/dev/null || true
exit 0
