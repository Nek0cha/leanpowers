#!/usr/bin/env bash
# PreToolUse フック: 固定の sleep と、sleep を使った待機ループを止める。
# stdin に PreToolUse の JSON を受け取り、止めるときだけ deny の JSON を出す。
#
# 止める条件:
#   - コマンド中の固定の sleep の合計が 2 秒以上
#   - ループ (while/until/for/foreach/do) の後ろに 1 秒以上の sleep がある
# 1 秒未満の sleep (API の間隔調整など) はループの中でも止めない。
# 引用符の中身と heredoc の本文は判定から外す。

input=$(cat)

# 早く抜ける: sleep を含まないものは見ない
case "$input" in *[Ss][Ll][Ee][Ee][Pp]*) ;; *) exit 0 ;; esac

case "$input" in
  *'"tool_name":"Bash"'* | *'"tool_name": "Bash"'*) ;;
  *'"tool_name":"PowerShell"'* | *'"tool_name": "PowerShell"'*) ;;
  *) exit 0 ;;
esac

# "command":"..." の中身を取り出す
if command -v jq > /dev/null 2>&1; then
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
else
  cmd=""
fi
if [ -z "$cmd" ]; then
  cmd=$(printf '%s' "$input" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p' | head -n 1)
  # \\ を先に目印へ退避してから他のエスケープを戻す
  mark=$'\001'
  cmd=${cmd//\\\\/$mark}
  cmd=${cmd//\\n/$'\n'}
  cmd=${cmd//\\t/ }
  cmd=${cmd//\\\"/\"}
  cmd=${cmd//$mark/\\}
fi

# 非常に長いコマンドは先頭だけを見る (フックの時間切れを防ぐ)
cmd=${cmd:0:20000}

# heredoc の本文を外し、引用符の中身を空にする (1 文字ずつ見て、引用符の対応を正しく取る)
plain=$(printf '%s\n' "$cmd" | awk '
  heredoc != "" { t = $0; gsub(/^[ \t]+|[ \t]+$/, "", t); if (t == heredoc) heredoc = ""; next }
  {
    nh = ""
    if (q == "" && match($0, /<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*/)) {
      nh = substr($0, RSTART, RLENGTH); sub(/^<<-?[ \t]*["\047]?/, "", nh)
    }
    out = ""; n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q == "") {
        if (c == "\047" || c == "\"") q = c
        out = out c
      } else if (q == "\"" && c == "\\") {
        i++
      } else if (c == q) {
        q = ""; out = out c
      }
    }
    print out
    heredoc = nh
  }')
lower=$(printf '%s' "$plain" | tr '[:upper:]' '[:lower:]')

# コマンドの先頭になりうる位置 (行頭、改行、; & | ( { ` の後、do/then/else の後)
# と、前置きのコマンド (timeout N, nohup, sudo)
pos=$'(^|[\n;&|({`]|[[:space:]]do|[[:space:]]then|[[:space:]]else)[[:space:]]*((timeout[[:space:]]+[0-9.]+[smhd]?|nohup|sudo)[[:space:]]+)*'
re_sleep="${pos}sleep[[:space:]]+([0-9]+(\.[0-9]+)?[smhd]?)"
re_ps="${pos}start-sleep([[:space:]]+-([a-z]+)(:|[[:space:]]+)|[[:space:]]+)([0-9]+(\.[0-9]+)?)"
re_loop="${pos}(while|until|for|foreach|do)([[:space:]]|\(|\{|$)"

# 文字列中の sleep の秒数を「秒数 区切り」の形で列挙する
collect() {
  local s=$1 v unit
  while [[ $s =~ $re_sleep ]]; do
    v=${BASH_REMATCH[4]}
    case "$v" in *m) v="${v%m}*60" ;; *h) v="${v%h}*3600" ;; *d) v="${v%d}*86400" ;; *s) v=${v%s} ;; esac
    printf '%s\n' "$v"
    s=${s#*"${BASH_REMATCH[0]}"}
  done
  s=$1
  while [[ $s =~ $re_ps ]]; do
    unit=${BASH_REMATCH[5]}
    v=${BASH_REMATCH[7]}
    case "$unit" in mi* | ms | m) v="$v/1000" ;; esac
    printf '%s\n' "$v"
    s=${s#*"${BASH_REMATCH[0]}"}
  done
}

all=$(collect "$lower")
[ -n "$all" ] || exit 0

in_loop=""
if [[ $lower =~ $re_loop ]]; then
  in_loop=$(collect "${lower#*"${BASH_REMATCH[0]}"}")
fi

# 1 回の awk で判定する: 合計 2 秒以上、またはループ後ろに 1 秒以上
if awk -v all="$all" -v loop="$in_loop" '
  function val(e,  p) {
    if (split(e, p, "*") == 2) return p[1] * p[2]
    if (split(e, p, "/") == 2) return p[1] / p[2]
    return e + 0
  }
  BEGIN {
    n = split(all, a, "\n"); total = 0
    for (i = 1; i <= n; i++) if (a[i] != "") total += val(a[i])
    m = split(loop, b, "\n"); inloop = 0
    for (i = 1; i <= m; i++) if (b[i] != "" && val(b[i]) >= 1) inloop = 1
    exit !(total >= 2 || inloop)
  }'; then
  reason="固定の sleep や sleep を使ったループで待たないでください。終わるコマンド (ビルド、テスト) は run_in_background で実行して完了の通知を待ってください。終わらないコマンド (サーバーの起動など) は wait-log.sh でログの完了行を待ってください (詳しくは long-running スキル)。待機ではない文字列を誤って止めた場合は、そのコマンドをファイルに書き出して実行してください。"
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$reason"
fi
exit 0
