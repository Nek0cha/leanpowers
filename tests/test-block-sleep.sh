#!/usr/bin/env bash
# block-sleep.sh のテスト。実行: bash tests/test-block-sleep.sh
cd "$(dirname "$0")/.." || exit 1
hook=hooks/block-sleep.sh
fail=0

json() {
  # $1: ツール名, $2: コマンド (JSON 用にエスケープする)
  local c=${2//\\/\\\\}
  c=${c//\"/\\\"}
  c=${c//$'\n'/\\n}
  printf '{"session_id":"x","tool_name":"%s","tool_input":{"command":"%s","description":"d"}}' "$1" "$c"
}

expect() {
  # $1: deny|allow, $2: ツール名, $3: コマンド
  local out
  out=$(json "$2" "$3" | bash "$hook")
  local got=allow
  [[ $out == *'"permissionDecision":"deny"'* ]] && got=deny
  if [ "$got" != "$1" ]; then
    echo "NG: expected $1, got $got: [$2] ${3:0:80}"
    fail=1
  fi
  if [ "$got" = deny ] && ! printf '%s' "$out" | jq -e . > /dev/null 2>&1; then
    echo "NG: 出力が JSON として不正: $out"
    fail=1
  fi
}

expect deny  Bash 'sleep 5'
expect deny  Bash 'sleep 2'
expect deny  Bash 'sleep 10 && cat log'
expect deny  Bash 'cd foo; sleep 3m'
expect deny  PowerShell 'Start-Sleep -Seconds 3'
expect deny  PowerShell 'Start-Sleep 5'
expect deny  PowerShell 'Start-Sleep -Milliseconds 3000'
expect deny  Bash 'while ! curl -s x; do sleep 1; done'
expect deny  Bash 'until grep -q Done log; do sleep 2; done'
expect deny  Bash 'for i in 1 2 3; do sleep 1; done'
expect deny  Bash $'for i in 1 2 3\ndo\n  sleep 1\ndone'
expect deny  PowerShell 'while (-not (Test-Path x)) { Start-Sleep 1 }'

expect allow Bash 'sleep 0.5'
expect allow Bash 'sleep 1'
expect allow PowerShell 'Start-Sleep -Milliseconds 500'
expect allow Bash "wait-log.sh log 'Done' '' 60"
expect allow Bash 'grep sleep file'
expect allow Bash 'git log --grep=sleep'
expect allow Bash 'echo "sleep 5"'
expect allow Bash 'for f in *.txt; do wc -l "$f"; done'
expect allow Read 'sleep 5'

# レビューの指摘で足したもの
expect deny  Bash $'cd x\nsleep 5'
expect deny  PowerShell $'Start-Process x\nStart-Sleep -Seconds 10'
expect deny  Bash $'npm start\nsleep 10\ncurl x'
expect deny  PowerShell 'Start-Sleep -Seconds:5'
expect deny  PowerShell 'Start-Sleep -Sec 5'
expect deny  Bash 'timeout 30 sleep 5'
expect deny  Bash 'nohup sleep 5'
expect deny  Bash 'x=`sleep 5`'
expect deny  Bash 'sleep 1; sleep 1; sleep 1'
expect deny  Bash 'cat wait-log.sh; sleep 30'
expect deny  Bash "echo \"it's\"; sleep 5; echo 'x'"
expect allow Bash 'sleep 0.5; for f in *.log; do wc -l "$f"; done'
expect allow PowerShell 'Start-Sleep -Milliseconds 500; foreach ($f in ls) { $f }'
expect allow Bash 'for f in a b; do gh api x; sleep 0.3; done'
expect allow Bash $'cat > x.sh <<\'EOF\'\nsleep 5\nEOF\nbash -n x.sh'
expect allow Bash 'ls C:\new\temp'
expect allow Bash '{ wait-log.sh --from-start run.log "Done" "" 240 >&2; echo stop; } | timeout 300 ./gradlew runServer > run.log 2>&1'

# 長い入力でも時間内に終わる
long=$(printf 'sleep 0.1; %.0s' $(seq 1 2000))
start=$(date +%s)
expect deny Bash "$long"
[ $(( $(date +%s) - start )) -lt 10 ] || { echo "NG: 長い入力に10秒以上かかった"; fail=1; }

[ $fail -eq 0 ] && echo "block-sleep: all passed"
exit $fail
