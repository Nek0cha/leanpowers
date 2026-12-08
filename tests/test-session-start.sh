#!/usr/bin/env bash
# session-start.sh のテスト。実行: bash tests/test-session-start.sh
cd "$(dirname "$0")/.." || exit 1
plugin=$PWD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export LEAN_HANDOFF_DIR=$tmp/handoff
export CLAUDE_PLUGIN_ROOT=$plugin
fail=0

ng() { echo "NG: $1"; fail=1; }
win() { if command -v cygpath > /dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }

mkdir -p "$tmp/repo"
git -C "$tmp/repo" init -q -b main
git -C "$tmp/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

run() { (cd "$tmp/repo" && bash "$plugin/hooks/session-start.sh"); }

# メモが無いとき
out=$(run)
printf '%s' "$out" | jq -e . > /dev/null 2>&1 || ng "JSON として不正"
ctx=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext')
[ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.hookEventName')" = SessionStart ] || ng "hookEventName"
[[ $ctx == *"$(head -n 1 rules/core.md)"* ]] || ng "core.md の先頭行が無い"
[[ $ctx == *"$(tail -n 1 rules/core.md)"* ]] || ng "core.md の末尾行が無い"
[[ $ctx == *"wait-log.sh: $(win "$plugin")/scripts/wait-log.sh"* ]] || ng "wait-log.sh のパスが無い"
[[ $ctx != *"引き継ぎメモ:"* ]] || ng "メモが無いのにメモの行がある"

# メモがあるとき
memo=$LEAN_HANDOFF_DIR/_local/repo/main.md
mkdir -p "$(dirname "$memo")"
echo memo > "$memo"
ctx=$(run | jq -r '.hookSpecificOutput.additionalContext')
[[ $ctx == *"このブランチの引き継ぎメモ: $(win "$memo")"* ]] || ng "メモの行が無い"

# 別ブランチではメモを知らせない
git -C "$tmp/repo" checkout -q -b other
ctx=$(run | jq -r '.hookSpecificOutput.additionalContext')
[[ $ctx != *"引き継ぎメモ:"* ]] || ng "別ブランチのメモを知らせている"

# Windows 形式のパスでも / に直す
ctx=$(cd "$tmp/repo" && CLAUDE_PLUGIN_ROOT='C:\x\lean' bash "$plugin/hooks/session-start.sh" | jq -r '.hookSpecificOutput.additionalContext')
[[ $ctx == *"wait-log.sh: C:/x/lean/scripts/wait-log.sh"* ]] || ng "Windows パスの変換"

[ $fail -eq 0 ] && echo "session-start: all passed"
exit $fail
