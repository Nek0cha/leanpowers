#!/usr/bin/env bash
# handoff-path.sh のテスト。実行: bash tests/test-handoff-path.sh
cd "$(dirname "$0")/.." || exit 1
script=$PWD/scripts/handoff-path.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export LEAN_HANDOFF_DIR=/H
fail=0

# Windows では出力が C:/... の形になるので、期待値も同じ形に直す
win() { if command -v cygpath > /dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }

check() {
  # $1: 期待値, $2: ディレクトリ
  local got exp
  got=$(bash "$script" "$2")
  exp=$(win "$1")
  if [ "$got" != "$exp" ]; then
    echo "NG: expected $exp, got $got"
    fail=1
  fi
}

g() { git -C "$tmp/repo" "$@" > /dev/null 2>&1; }

mkdir -p "$tmp/repo" "$tmp/plain"
g init -b main
g -c user.name=t -c user.email=t@t commit --allow-empty -m init

check /H/_local/repo/main.md "$tmp/repo"

g remote add origin https://github.com/alice/proj.git
check /H/alice/proj/main.md "$tmp/repo"

g remote set-url origin git@github.com:alice/proj.git
check /H/alice/proj/main.md "$tmp/repo"

g remote set-url origin https://github.com/alice/proj
check /H/alice/proj/main.md "$tmp/repo"

g remote set-url origin ssh://git@example.com:2222/alice/proj.git
check /H/alice/proj/main.md "$tmp/repo"

g remote set-url origin https://gitlab.com/grp/sub/proj.git/
check /H/grp/sub/proj/main.md "$tmp/repo"

g remote set-url origin 'C:\repos\proj'
check /H/_local/repo/main.md "$tmp/repo"

g remote set-url origin https://github.com/alice/proj.git
g checkout -b feature/foo
check /H/alice/proj/feature__foo.md "$tmp/repo"

g checkout --detach
check /H/alice/proj/_detached.md "$tmp/repo"

g checkout main
g worktree add "$tmp/wt" -b feature/bar
check /H/alice/proj/feature__bar.md "$tmp/wt"

g remote remove origin
check /H/_local/repo/feature__bar.md "$tmp/wt"

check /H/_local/plain/_nogit.md "$tmp/plain"
check /H/_local/root/_nogit.md /

[ $fail -eq 0 ] && echo "handoff-path: all passed"
exit $fail
