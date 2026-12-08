#!/usr/bin/env bash
# ログファイルに目的の行が出るまで待つ。固定の sleep の代わりに使う。
#
# 使い方:
#   wait-log.sh <ログファイル> <成功の正規表現> [失敗の正規表現] [タイムアウト秒 (既定 300)]
#
# 終了コード:
#   0   成功の行が出た
#   1   失敗の行が出た (該当行とログの末尾を表示する)
#   124 タイムアウト
#   2   引数の誤り
#
# 例: Minecraft の開発サーバーを起動し、起動が終わったらすぐ stop を送る
#   rm -f "$L"
#   { wait-log.sh --from-start "$L" 'Done \(' \
#       'BUILD FAILED|Failed to start the minecraft server|Exception in server tick loop|This crash report has been saved' 240 >&2
#     echo stop; } | timeout 300 ./gradlew runServer --console=plain > "$L" 2>&1
#
# 失敗の正規表現に 'Crash' や 'Exception' だけを使うと、起動時に出る無害な
# スタックトレース (CrashReport.preload など) に一致してしまうので避ける。
# 起動前に stop を送ってもサーバーは止まらないので、全体を timeout で包む。
#
# 呼び出し前からログに残っている行は見ない (追記された行だけを見る)。
# ログを毎回作り直す場合は --from-start を先頭に付けると、ファイル全体を見る。

set -u

from_start=0
if [ "${1:-}" = "--from-start" ]; then
  from_start=1
  shift
fi

if [ $# -lt 2 ]; then
  sed -n '2,15p' "$0" >&2
  exit 2
fi

log=$1
ok=$2
fail=${3:-}
timeout=${4:-300}

# 監視を始めた時点のファイルサイズ (これより後ろだけを見る)
offset=0
if [ $from_start -eq 0 ] && [ -f "$log" ]; then
  offset=$(wc -c < "$log")
fi

start=$(date +%s)
while :; do
  now=$(date +%s)
  elapsed=$((now - start))
  if [ -f "$log" ]; then
    size=$(wc -c < "$log")
    # ログが作り直されて小さくなったら先頭から見直す
    if [ "$size" -lt "$offset" ]; then
      offset=0
    fi
    new=$(tail -c +"$((offset + 1))" "$log" 2>/dev/null)
    if [ -n "$fail" ] && hit=$(printf '%s\n' "$new" | grep -E -m 3 -- "$fail"); then
      echo "wait-log: 失敗の行が出ました (${elapsed}秒)" >&2
      printf '%s\n' "$hit" >&2
      echo "---- ログの末尾 ----" >&2
      tail -n 30 "$log" >&2
      exit 1
    fi
    if hit=$(printf '%s\n' "$new" | grep -E -m 1 -- "$ok"); then
      echo "wait-log: ${elapsed}秒で検出: $hit"
      exit 0
    fi
  fi
  if [ "$elapsed" -ge "$timeout" ]; then
    echo "wait-log: ${timeout}秒たっても出ませんでした: $ok" >&2
    [ -f "$log" ] && { echo "---- ログの末尾 ----" >&2; tail -n 30 "$log" >&2; }
    exit 124
  fi
  sleep 0.5
done
