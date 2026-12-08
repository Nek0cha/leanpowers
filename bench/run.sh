#!/usr/bin/env bash
# Superpowers と leanpowers を同じお題で実行して比べる。
# 使い方: bash bench/run.sh [お題 ...]   (既定: 01-bug 02-filter 03-overdue)
# 結果は bench/results/<日付>/ に出る。差分とトランスクリプトの対応は公開しない。
#
# 環境変数:
#   BENCH_MODEL    使うモデル (既定 claude-opus-5-5)
#   BENCH_TIMEOUT  1 回の実行の上限秒 (既定 2400)
#   BENCH_DRY=1    claude を呼ばずに流れだけ確かめる

set -u
here=$(cd "$(dirname "$0")" && pwd)
model=${BENCH_MODEL:-claude-opus-5-5}
limit=${BENCH_TIMEOUT:-2400}
stamp=$(date +%Y%m%d-%H%M%S)
day=$(date +%Y-%m-%d)
work_root="${TMPDIR:-${TEMP:-/tmp}}/lpbench-$stamp"
# JSON に書くので C:/... の形 (区切りは /) にそろえる
command -v cygpath > /dev/null 2>&1 && work_root=$(cygpath -m "$work_root")
results="$here/results/$day"
mkdir -p "$work_root" "$results"

tasks=("$@")
[ ${#tasks[@]} -gt 0 ] || tasks=(01-bug 02-filter 03-overdue)

followup='質問には全部、あなたの推測どおりに答えたことにして進めてください。承認が必要な箇所も承認済みとして、最後まで進めてください。実装の進め方を選ぶ場面では、このセッションで自分で実装する方法（Native、インライン実行）を選んでください。'

settings_for() {
  case "$1" in
    superpowers) echo '{"enabledPlugins":{"superpowers@claude-plugins-official":true,"superpowers@synced":true,"leanpowers@leanpowers":false}}' ;;
    leanpowers) echo '{"enabledPlugins":{"superpowers@claude-plugins-official":false,"superpowers@synced":false,"leanpowers@leanpowers":true}}' ;;
  esac
}

log() { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*" | tee -a "$results/run.log"; }

copy_fixture() {
  # $1: 作成先
  mkdir -p "$1"
  (cd "$here/fixture" && tar cf - --exclude=build --exclude=.gradle .) | (cd "$1" && tar xf -)
}

# 合格テストを別のコピーで実行する。結果を "pass" か "fail" で返す
acceptance() {
  # $1: お題, $2: 作業フォルダ
  local check="$2-check"
  rm -rf "$check"
  copy_tree "$2" "$check"
  cp "$here/tasks/$1/acceptance/"*.java "$check/src/test/java/com/example/todo/" 2>/dev/null
  if (cd "$check" && ./gradlew test --console=plain -q > "$check.log" 2>&1); then
    echo pass
  else
    echo fail
  fi
}

copy_tree() {
  mkdir -p "$2"
  (cd "$1" && tar cf - --exclude=build --exclude=.gradle --exclude=.git .) | (cd "$2" && tar xf -)
}

# Windows の Python に渡すパスを C:/... の形にする
winpath() {
  if command -v cygpath > /dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi
}

ends_with_question() {
  # $1: claude の JSON 出力。最後の発言の末尾 300 文字に ? か ？ があれば質問とみなす
  python -c "
import json, sys
try:
    r = json.load(open(sys.argv[1], encoding='utf-8')).get('result') or ''
except Exception:
    r = ''
sys.exit(0 if ('?' in r[-300:] or '？' in r[-300:]) else 1)
" "$(winpath "$1")"
}

session_id() {
  python -c "
import json, sys
try:
    print(json.load(open(sys.argv[1], encoding='utf-8')).get('session_id') or '')
except Exception:
    print('')
" "$(winpath "$1")"
}

run_claude() {
  # $1: 作業フォルダ, $2: アーム, $3: 出力 JSON, $4: 依頼文, $5: 再開するセッション (任意)
  local resume=()
  [ -n "${5:-}" ] && resume=(--resume "$5")
  if [ "${BENCH_DRY:-0}" = 1 ]; then
    printf '{"session_id":"dry","result":"dry run"}' > "$3"
    return 0
  fi
  (cd "$1" && timeout "$limit" claude -p --model "$model" --settings "$(settings_for "$2")" \
     --permission-mode bypassPermissions --output-format json "${resume[@]}" -- "$4" > "$3" 2> "$3.err")
}

# 依存を先にダウンロードしておく (どちらの実行も同じ条件にするため)
log "依存のダウンロード"
warm="$work_root/warmup"
copy_fixture "$warm"
(cd "$warm" && ./gradlew test --console=plain -q > "$warm.log" 2>&1)
(cd "$warm" && ./gradlew --stop -q > /dev/null 2>&1)

i=0
for task in "${tasks[@]}"; do
  # お題ごとに順番を入れ替える
  if [ $((i % 2)) -eq 0 ]; then arms=(superpowers leanpowers); else arms=(leanpowers superpowers); fi
  i=$((i + 1))
  prompt=$(cat "$here/tasks/$task/prompt.md")
  mkdir -p "$results/$task"
  # X/Y の割り当てをランダムに決める
  if [ $((RANDOM % 2)) -eq 0 ]; then x=superpowers; y=leanpowers; else x=leanpowers; y=superpowers; fi
  printf '{"X":"%s","Y":"%s"}\n' "$x" "$y" > "$results/$task/mapping.json"

  for arm in "${arms[@]}"; do
    dir="$work_root/lpbench-$task-$arm-$stamp"
    copy_fixture "$dir"
    (cd "$dir" && git init -q && git config core.autocrlf false && git add -A && git -c user.name=bench -c user.email=bench@example.invalid commit -qm base)
    (cd "$dir" && ./gradlew --stop -q > /dev/null 2>&1)

    log "$task / $arm 開始 ($dir)"
    start=$(date +%s)
    out="$results/$task/$arm-1.json"
    run_claude "$dir" "$arm" "$out" "$prompt"
    sid=$(session_id "$out")
    replies=0
    result=$(acceptance "$task" "$dir")
    while [ "$result" = fail ] && [ $replies -lt 2 ] && ends_with_question "$out"; do
      replies=$((replies + 1))
      log "$task / $arm 決まった返事 $replies 回目"
      out="$results/$task/$arm-$((replies + 1)).json"
      run_claude "$dir" "$arm" "$out" "$followup" "$sid"
      sid=$(session_id "$out")
      result=$(acceptance "$task" "$dir")
    done
    secs=$(( $(date +%s) - start ))

    label=$([ "$arm" = "$x" ] && echo X || echo Y)
    # エージェントがコミットしていても最初の状態と比べる。add の警告で止まらないよう && でつながない
    root=$(git -C "$dir" rev-list --max-parents=0 HEAD)
    git -C "$dir" add -A -- . ':!build' ':!.gradle' > /dev/null 2>&1
    git -C "$dir" diff --cached "$root" -- . ':!build' ':!.gradle' ':!*.log' > "$results/$task/$label.diff"
    printf '{"task":"%s","arm":"%s","dir":"%s","project_key":"lpbench-%s-%s-%s","replies":%d,"acceptance":"%s","seconds":%d}\n' \
      "$task" "$arm" "$dir" "$task" "$arm" "$stamp" "$replies" "$result" "$secs" >> "$results/runs.jsonl"
    log "$task / $arm 終了: 合格テスト $result、決まった返事 $replies 回、$secs 秒"
    (cd "$dir" && ./gradlew --stop -q > /dev/null 2>&1)
  done
done

log "すべて終了。次: python bench/report.py $results"
