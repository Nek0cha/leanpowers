# bench: Superpowers との比較

同じお題を Superpowers と leanpowers で1回ずつ実行し、費用、時間、往復の数、成果物を比べます。設計は `docs/specs/2026-12-08-superpowers-comparison-design.md` を参照してください。

## 中身

- `fixture/`: Spring Boot 4 の TODO API（Gradle）。ページ送りのバグを1つ含み、テストが1つ失敗する状態です。
- `tasks/<お題>/prompt.md`: 依頼文。`acceptance/`: 実行中は見せない合格テスト。
- `run.sh`: お題ごとに一時フォルダへコピーし、片方のプラグインだけを有効にして `claude -p` を実行します。
- `report.py`: cc-session-analyzer の数字と合わせて表にします。

## 手順

1. `bash bench/run.sh`（6回の実行。Opus で数十分から数時間かかります）
2. `bench/results/<日付>/<お題>/X.diff` と `Y.diff` を読み、`bench/results/<日付>/verdict.md` に、お題ごとに良い方と理由を書く。`mapping.json` はこの時点では開かない。
3. `python bench/report.py bench/results/<日付>` で `summary.md` を作る。
4. `mapping.json` を開いて、判定がどちらのプラグインだったかを `verdict.md` に書き足し、もう一度 3 を実行する。

## 前提

- JDK 25、Git Bash、cc-session-analyzer がこのリポジトリと同じ階層にあること（`--analyzer` で変更できます）。
- 片方だけを有効にするため、`--settings` で `enabledPlugins` を上書きします。プラグインの入れ方が違う場合は `run.sh` の `settings_for` を直してください。
- 公開するのは `summary.md` と `verdict.md` だけです。差分、出力、金額を含む `details-private.md` は `.gitignore` で除外しています。
