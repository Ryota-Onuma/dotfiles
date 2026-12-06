---
name: author-skill
description: "Create or fix an Agent Skill. Write SKILL.md so the folder name matches name, and description says what the skill does and when to use it. Put commands in scripts/, long notes in references/, and templates in assets/. Use when adding a skill, editing SKILL.md, copying the template, or checking the Agent Skills format. 新しいスキルを追加するとき、SKILL.md を書くか直すとき、雛形から作るとき、形式を確認するときに使う。"
compatibility: "No extra packages or network. Any agent that follows the Agent Skills specification."
metadata:
  author: personal
  version: "1.0"
---

# スキルを書く

個人用の Agent Skill を、仕様に合う1つのフォルダとして追加または修正する。

## 手順

1. フォルダ名を決める。`name` と同じにする。使える文字は小文字、数字、ハイフン。先頭と末尾のハイフン、連続したハイフンは使わない。64文字まで。`synced` と `anthropic-skills` は Claude Code の予約名なので使わない。
2. `SKILL.md` の先頭に YAML frontmatter を書く。必須は `name` と `description`。`description` には、何をするかと、いつ使うかの両方を書く。1024文字まで。
3. 任意の項目は `license`、`compatibility`（500文字まで）、`metadata`（文字列から文字列へのマップ）、`allowed-tools`（空白区切りの1つの文字列。実験的）。これ以外のキーは、仕様の検証ではエラーになる。
4. 本文は手順にする。目安は500行以内。長い資料は `references/`、実行するコマンドは `scripts/`、雛形や静的ファイルは `assets/` に置く。ファイルへの参照は、スキルのルートからの相対パスで、1段までにする。
5. 雛形は [assets/SKILL.template.md](assets/SKILL.template.md)。確認項目は [references/checklist.md](references/checklist.md)。
6. この dotfiles リポジトリに置くスキルなら、リポジトリのルートで次を実行する。

```bash
./scripts/new-skill.sh <name> "<description>"
./scripts/validate-skills.py
./scripts/install-skills.sh
```

`install-skills.sh` は `~/.agents/skills/<name>`（Cursor と Codex）と `~/.claude/skills/<name>`（Claude Code）へシンボリックリンクを張る。`~/.cursor/skills` と `~/.codex/skills` には張らない。理由はリポジトリの README に書いてある。

## 書いてはいけないもの

このリポジトリは公開されている。トークン、メールアドレス、社内の情報、秘密の URL をスキルに書かない。
