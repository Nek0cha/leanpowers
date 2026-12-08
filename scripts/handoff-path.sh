#!/usr/bin/env bash
# 現在のリポジトリとブランチに対応する引き継ぎメモのパスを1行で出力する。
# 使い方: handoff-path.sh [ディレクトリ (既定: カレント)]
# 規則:
#   ~/.claude/handoff/<owner>/<repo>/<branch>.md
#   remote が無い     → ~/.claude/handoff/_local/<リポジトリのルートのフォルダ名>/<branch>.md
#   git でない        → ~/.claude/handoff/_local/<フォルダ名>/_nogit.md
#   ブランチ名の / は __ に置き換える。detached HEAD は _detached。

dir=${1:-$PWD}
base="${LEAN_HANDOFF_DIR:-$HOME/.claude/handoff}"

# Git Bash の /c/Users/... は Read/Write ツールが別の場所と解釈するので、
# C:/Users/... の形に直して出力する
emit() {
  local p=$1
  if command -v cygpath > /dev/null 2>&1; then
    p=$(cygpath -m "$p")
  fi
  printf '%s\n' "$p"
}

if ! top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null); then
  name=$(basename "$dir")
  case "$name" in "" | / | . ) name=root ;; esac
  emit "$base/_local/$name/_nogit.md"
  exit 0
fi

# worktree でも同じ名前になるよう、共通の .git の親をルートとみなす
common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
root_name=$(basename "$(dirname "$common")")
[ -n "$common" ] || root_name=$(basename "$top")

url=$(git -C "$dir" remote get-url origin 2>/dev/null)
url=${url//\\//}
case "$url" in
  "" | /* | ./* | ../* | [A-Za-z]:/* | file://*)
    # remote が無い、またはローカルのパスを指す remote
    key="_local/$root_name" ;;
  *)
    # https://host[:port]/grp/sub/repo(.git)(/) と git@host:grp/repo(.git) に対応。
    # ホストより後ろのパスをそのまま使う (GitLab のサブグループも区別する)
    path=${url%/}
    path=${path%.git}
    case "$path" in
      *://*) path=${path#*://}; path=${path#*@}; path=${path#*/} ;;
      *) path=${path#*@}; path=${path#*:} ;;
    esac
    key=$path ;;
esac

branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null)
if [ -z "$branch" ]; then
  branch=_detached
else
  branch=${branch//\//__}
fi

emit "$base/$key/$branch.md"
