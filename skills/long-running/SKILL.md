---
name: long-running
description: ビルド、テスト、サーバーやゲームの起動など、時間がかかるか出力が長いコマンドを実行する前に使う。待ち方と出力の絞り方を定める。
---

# long-running: 待たずに、出力を絞って実行する

## 1. 終わるコマンド（ビルド、テスト）
- `run_in_background` で実行し、完了の通知を待つ。sleep やループで様子を見に行かない。
- 出力はログファイルに書き出す。終わったら末尾とエラー行だけを読む。

```bash
./gradlew compileJava --console=plain -q > build.log 2>&1; echo "exit=$?"
tail -n 30 build.log
grep -nE "error|FAILED" build.log | head -n 20
```

- 数十秒で終わる短いコマンドは、前景で実行してよい。その場合も出力はファイルに書き出す。

## 2. 終わらないコマンド（開発サーバー、ゲームの起動）
`wait-log.sh` でログの完了行を待つ。パスはセッション開始時に示されている。

```
bash "<wait-log.sh のパス>" [--from-start] <ログ> <成功の正規表現> [失敗の正規表現] [タイムアウト秒 (既定 300)]
終了コード: 0 成功 / 1 失敗の行が出た / 124 タイムアウト / 2 引数の誤り
```

例: Minecraft の開発サーバーを起動し、起動が終わったら stop を送る。

```bash
WAIT_LOG="<セッション開始時に示された wait-log.sh のパス>"
L=run.log; rm -f "$L"
{ bash "$WAIT_LOG" --from-start "$L" 'Done \(' \
    'BUILD FAILED|Failed to start the minecraft server|Exception in server tick loop|This crash report has been saved' 240 >&2
  echo stop; } | timeout 300 ./gradlew runServer --console=plain > "$L" 2>&1
```

- 失敗の正規表現に `Crash` や `Exception` だけを使わない。起動時に出る無害なスタックトレースに一致してしまう。
- 全体を `timeout` で包む。
- ログを毎回作り直すときは `--from-start` を付ける。付けないと、呼び出し後に追記された行だけを見る。

## 3. Gradle
- `--console=plain` と `-q` を付ける。
- `build` ではなく、必要なタスクを指定する（`compileJava`、`:module:test` など）。
- `clean` は、キャッシュが原因と分かったときだけ使う。
- daemon を止めない（`--no-daemon` を付けない）。

## 4. Cargo
- コンパイルの確認は `cargo check` を使う（`cargo build` より速い）。
- `-q` と `--message-format short` を付ける。
- `-p <クレート>` とテスト名で絞る: `cargo test -q -p core parse_`。

## 5. テスト
- 作業中は、触った部分のテストだけを実行する。
  - Gradle: `./gradlew :module:test --tests 'com.example.FooTest' --console=plain -q`
  - Cargo: `cargo test -q -p <クレート> <テスト名>`
- `runGameTest` のような全体のテストは、作業の最後に1回だけ実行する。
- 失敗したら、失敗したテストだけを再実行する。
