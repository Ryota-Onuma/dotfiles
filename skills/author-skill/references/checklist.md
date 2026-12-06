# 確認項目

仕様の出典は [Agent Skills Specification](https://agentskills.io/specification)。

- フォルダ名と `name` が一致する
- `name` は 1〜64 文字。小文字、数字、ハイフンのみ。先頭・末尾のハイフンと `--` は不可
- `description` は 1〜1024 文字。何をするかと、いつ使うかの両方がある
- 任意項目は `license`、`compatibility`（500文字まで）、`metadata`（文字列のマップ）、`allowed-tools`（空白区切りの文字列）だけ
- `SKILL.md` がスキルのルートにある
- 本文は手順で、長い資料は `references/`、コマンドは `scripts/`、静的ファイルは `assets/`
- 他ファイルへの参照は相対パスで、`SKILL.md` から1段
- トークン、メールアドレス、社内情報を書いていない

リポジトリでは `./scripts/validate-skills.py` がこのうち形式の項目を調べる。
