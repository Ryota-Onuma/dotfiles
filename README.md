# dotfiles

個人用の Agent Skills を置くリポジトリ。正本はここにある `skills/`。各 PC では1つのコマンドが、Cursor、Claude Code、Codex の読取先へシンボリックリンクを張る。

## ディレクトリ

```text
skills/<name>/SKILL.md    スキル本体。name はフォルダ名と一致させる
skills/<name>/scripts/    任意。エージェントが実行するコマンド
skills/<name>/references/ 任意。必要なときだけ読む資料
skills/<name>/assets/     任意。雛形や静的ファイル
scripts/install-skills.sh スキルと onu-review のエージェントをホームへリンクする
scripts/new-skill.sh      新しいスキルの雛形を作る
scripts/validate-skills.py 形式を調べ、scrub-check も走らせる
scripts/templates/        new-skill.sh が使う雛形
```

スキルはコピーしない。リンクの先を編集すると、どのツールから見ても同じファイルになる。`git pull` のあと、もう一度 `./scripts/install-skills.sh` を実行する。

常時読み込まれる `AGENTS.md` や `CLAUDE.md` は置いていない。手順はスキルに書き、毎回の文脈には載せない。

## リンク先

| ツール | リンク先 | 理由 |
| --- | --- | --- |
| Cursor | `~/.agents/skills/<name>` | Agents Window と Terminal UI の両方が読む、共通の個人ディレクトリ |
| Codex | `~/.agents/skills/<name>` | 現行ドキュメントのユーザースコープ。Cursor と同じリンク |
| Claude Code | `~/.claude/skills/<name>` | 個人スキルを読む場所はここ。`~/.agents/skills` は見ない |

既定では次にはリンクしない。

- `~/.cursor/skills`。Cursor はすでに `~/.agents/skills` を読む。同じ名前のスキルは `/` メニューで別の行になる。このパスは Cloud Agents への同期用で、Terminal UI は読まない。
- `~/.codex/skills`。Codex の古い場所。現行の案内は `~/.agents/skills` で、実装は古い場所もまだ走査する。両方に置くと Codex で重複する。Cursor の互換読込でもう1件になる。
- `~/.grok/skills`。Cursor の Terminal UI はここも読むが、`~/.agents/skills` を読めば足りる。

親ディレクトリごと（`~/.claude/skills` 自体）は置き換えない。すでに入っている他のスキルを残すため、スキルごとにリンクする。リンク先に実体のファイルやディレクトリがあるときは消さず、`~/.local/share/dotfiles-skill-backups/` へ退避してからリンクする。

残る重複は1つ。Cursor は互換のため `~/.claude/skills` も読むので、同じスキルがメニューに2行出ることがある。中身は1つのディレクトリ。Claude Code に渡すにはこのパスが必要で、追加の検索パスはドキュメントにない。

## エージェント

`onu-review` はツールごとの定義を `skills/onu-review/agents/` に置く。`install-skills.sh` はスキルと同じやり方で、次のファイルへリンクする。

| ツール | リンク先 |
| --- | --- |
| Claude Code | `~/.claude/agents/` |
| Cursor | `~/.cursor/agents/` |
| Codex | `~/.codex/agents/` |

Cursor は同じ名前が `~/.claude/agents/` にもあるとき、`~/.cursor/agents/` を優先する。Terminal UI が読む `~/.grok/agents/` には張らない。Codex の TOML は Cursor のエージェント一覧には入らない。

## 新しい PC

macOS と Linux。Python 3 が要る。

```bash
git clone https://github.com/Ryota-Onuma/dotfiles.git
cd dotfiles
./scripts/install-skills.sh
```

確認はスクリプトの最後に出る。`cursor`、`claude`、`codex` の各行が、リポジトリの `skills/<name>` を指していればよい。

## スキルを足す

```bash
./scripts/new-skill.sh my-skill "何をするか。いつ使うか。"
./scripts/validate-skills.py
./scripts/install-skills.sh
```

`new-skill.sh` が作る名前は、小文字・数字・ハイフン（連続しない）に限る。仕様は Unicode の文字も許すが、その場合はフォルダを手で作り、`validate-skills.py` を通す。`synced` と `anthropic-skills` は Claude Code の予約名。雛形は `scripts/templates/SKILL.template.md`。

## TypeScript と Kotlin

`skills/onu-typescript` と `skills/onu-kotlin` は、その言語の実装、設計、レビューで使う。原則は各スキルの `SKILL.md` に短く書き、細目は `references/` にある。二つの言語で共通の文は短いので、別のスキルには分けていない。

`onu-review` は差分に `.ts` / `.tsx` または `.kt` / `.kts` があると、ゲートの `languages` にその言語の `references/review.md` と検証スクリプトを載せる。レビューはそのファイルをその言語の基準として読む。`SKILL.md` には基準の中身をコピーしない。

検証スクリプトは `skills/onu-typescript/scripts/verify-ts.sh` と `skills/onu-kotlin/scripts/verify-kotlin.sh`。プロジェクトにあるツールだけを、決まった順で実行する。無いツールは結果に `skip` と出て、インストールはしない。書くときの手順は固定で、レビューの判断は失敗が言えるときだけ指摘にする。

## レビュー

`skills/onu-review/` は差分のレビュー手順。手動でも、スケジュールされた非対話の実行でも使う。途中で人に質問しない。モデルの選び方は `skills/onu-review/references/model-tiers.md` にあり、2026-12-08 に確認した内容に合わせてある。言語ごとの基準は上の TypeScript と Kotlin の節。

学び、評価ケース、ログはリポジトリの外、`~/.local/share/onu-review/` に置く。公開してよい抽象的なルールだけを、プルリクエストで `assets/global-rules.json` に足す。`scripts/scrub-check.py` がパス、メール、内部ホスト名、トークンらしい文字列を見て、検証のときにも走る。

## 公開リポジトリ

トークン、メールアドレス、社内の情報、秘密の URL はコミットしない。スキルの本文にも書かない。`.gitignore` は `.env`、鍵、認証情報、`*.local` を除外する。

## 以前の設定ファイル

2025-02-15 の `chore: 🤖 rm all files` で、vim、zsh、karabiner などの設定はリポジトリから外れている。作業ツリーに残っていたのは空の README だけだった。あの削除は意図したものとして、この変更では戻していない。

## ドキュメント

2026-12-06 に確認した。

- [Agent Skills 仕様](https://agentskills.io/specification)。フォルダと `SKILL.md`。必須は `name` と `description`。任意の移植用フィールドは `license`、`compatibility`、`metadata`、`allowed-tools`。`name` はフォルダ名と一致する。
- [Cursor の Agent Skills](https://cursor.com/docs/skills)。個人用は `~/.agents/skills` と `~/.cursor/skills`。Terminal UI は `~/.grok/skills` と `~/.agents/skills`。互換で `~/.claude/skills` と `~/.codex/skills` も読む。同じ名前はメニューで別行になる。
- [Claude Code の Skills](https://code.claude.com/docs/en/skills)。個人用は `~/.claude/skills/<name>/SKILL.md`。スキルフォルダのシンボリックリンクを読む。
- [Codex の Build skills](https://developers.openai.com/codex/skills)。ユーザーの場所は `$HOME/.agents/skills`。スキルフォルダのシンボリックリンクを読む。`~/.codex/skills` は古い名前で、ドキュメントの表にはない。
- [Claude Code のサブエージェント](https://code.claude.com/docs/en/sub-agents)、[Cursor の Subagents](https://cursor.com/docs/subagents)、[Codex の Subagents](https://developers.openai.com/codex/subagents)。2026-12-08 に確認。モデル欄の違いは `skills/onu-review/references/model-tiers.md`。
