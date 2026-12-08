# leanpowers

Superpowers を置き換える、軽量な Claude Code プラグインです。設計・実装・デバッグの進め方と、セッションの費用と待ち時間を抑える習慣をまとめています。設計は `docs/specs/2026-12-08-leanpowers-design.md` を参照してください。

## 中身

| 種類 | 名前 | 役割 |
|---|---|---|
| フック | SessionStart | 常駐ルール（`rules/core.md`）、`wait-log.sh` のパス、このブランチの引き継ぎメモの有無を差し込む |
| フック | PreToolUse | 合計2秒以上の固定の sleep と、ループの中の1秒以上の sleep を止める |
| スキル | design | たたき台、推測つきのまとめた質問、spec |
| スキル | build | Native での実装、確認、最終レビュー、仕上げと worktree の片付け |
| スキル | debug | 原因が読めればすぐ直し、読めなければ再現と仮説で調べる |
| スキル | long-running | バックグラウンド実行、`wait-log.sh`、Gradle と Cargo の静かな実行 |
| スキル | handoff | `/leanpowers:handoff` で呼べる。引き継ぎメモ（`~/.claude/handoff/<owner>/<repo>/<branch>.md`） |


## 入れ方

```powershell
claude plugin marketplace add Nek0cha/leanpowers
claude plugin install leanpowers@leanpowers
```

手元で編集しながら使う場合は、クローンしたフォルダを `claude plugin marketplace add <フォルダのパス>` で登録してください。編集は次のセッション開始時か `/reload-plugins` で反映されます。

フックは Bash で動きます。Windows では Git Bash（Claude Code が前提とするもの）を使います。

Superpowers と一緒に入れると、常駐する文章と手順が重なります。入れたあと、Superpowers を無効にしてください。

```powershell
claude plugin disable superpowers
```

## テスト

```bash
bash tests/test-block-sleep.sh
bash tests/test-handoff-path.sh
bash tests/test-session-start.sh
```

テストには jq が必要です。フック本体は jq があれば使い、無ければ sed で代用します。

## ライセンス

MIT
