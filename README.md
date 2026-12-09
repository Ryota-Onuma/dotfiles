# dotfiles

個人用の Agent Skills と共通の指示を置くリポジトリ。正本は `skills/`、`agents/core/AGENTS.md`、`agents/claude/settings.json`。新しい PC では `./scripts/install.sh` が Cursor と Claude Code の読取先を用意する。

リポジトリのルートにシェル設定や別の起動スクリプトはない。入口は `scripts/install.sh` で、`scripts/install-skills.sh` はそれを呼ぶ。

## ディレクトリ

```text
skills/<name>/SKILL.md       スキル本体。name はフォルダ名と一致させる
skills/<name>/scripts/       任意。エージェントが実行するコマンド
skills/<name>/references/    任意。必要なときだけ読む資料
skills/<name>/assets/        任意。雛形や静的ファイル
agents/core/AGENTS.md        共通の指示。Claude Code へリンクし、Cursor には手で貼る
agents/claude/settings.json  Claude Code に書く所有キー。モデルは置かない
scripts/install.sh           スキル、エージェント、設定をホームへ入れる
scripts/install-skills.sh    install.sh を呼ぶ
scripts/new-skill.sh         新しいスキルの雛形を作る
scripts/validate-skills.py   形式を調べ、scrub-check も走らせる
scripts/templates/           new-skill.sh が使う雛形
```

スキルはコピーしない。リンクの先を編集すると、どのツールから見ても同じファイルになる。`git pull` のあと、もう一度 `./scripts/install.sh` を実行する。手順の詳細はスキルに書き、毎回の文脈には載せない。

## リンク先

| ツール | リンク先 | 理由 |
| --- | --- | --- |
| Cursor | `~/.agents/skills/<name>` | Agents Window と Terminal UI の両方が読む、共通の個人ディレクトリ |
| Claude Code | `~/.claude/skills/<name>` | 個人スキルを読む場所はここ。`~/.agents/skills` は見ない |

既定では次にはリンクしない。

- `~/.cursor/skills`。Cursor はすでに `~/.agents/skills` を読む。同じ名前のスキルは `/` メニューで別の行になる。このパスは Cloud Agents への同期用で、Terminal UI は読まない。
- `~/.grok/skills`。Terminal UI はここも読むが、`~/.agents/skills` を読めば足りる。

親ディレクトリごと（`~/.claude/skills` 自体）は置き換えない。すでに入っている他のスキルを残すため、スキルごとにリンクする。リンク先に実体のファイルやディレクトリがあるときは消さず、`~/.local/share/dotfiles-skill-backups/` へ退避してからリンクする。

残る重複は1つ。Cursor は互換のため `~/.claude/skills` も読むので、同じスキルがメニューに2行出ることがある。中身は1つのディレクトリ。Claude Code に渡すにはこのパスが必要で、追加の検索パスはドキュメントにない。

## エージェント

`onu-review` はツールごとの定義を `skills/onu-review/agents/` に置く。`install.sh` はスキルと同じやり方で、次のファイルへリンクする。

| ツール | リンク先 |
| --- | --- |
| Claude Code | `~/.claude/agents/` |
| Cursor | `~/.cursor/agents/` |

`~/.cursor/agents/` はエディタとセルフホストのワーカーが読む。ホストされた Cloud Agents とレガシーの `cursor-agent` はホームのサブエージェントを読まない。Terminal UI が読む `~/.grok/agents/` には張らない。定義の形式が違う。

Cursor は同じ名前が `~/.claude/agents/` にもあるとき、`~/.cursor/agents/` を優先する。

## 新しい PC

macOS と Linux。Python 3 が要る。

```bash
git clone https://github.com/Ryota-Onuma/dotfiles.git
cd dotfiles
./scripts/install.sh
./scripts/install.sh doctor
```

確認はスクリプトの最後に出る。`cursor` と `claude` の各行が、リポジトリの `skills/<name>` を指していればよい。`doctor` はファイルを変更しない。

## Claude Code の設定

所有キーの正本は `agents/claude/settings.json`。`install.sh` はそれを `~/.claude/settings.json` にマージする。ファイル全体はシンボリックリンクにしない。Claude Code がこのファイルを自分で書き換える。

書くのは次だけ。

- `effortLevel` は `high`。他のキーは触らない。`model` は置かない。
- `permissions.deny` に、このリポジトリの拒否ルールが無いときだけ足す。すでに入っている他の拒否ルールは残す。

拒否ルールは、コマンドの先頭が次の形のときだけ効く。

- `git merge`
- `gh pr merge`
- `git push --force`、`git push --force-with-lease`、`git push -f`、`git push -uf`

秘密らしいファイルは `Read(.env)`、`Read(.env.*)`、`Read(secrets/**)`、`Read(*.pem)`、`Read(credentials.json)`、`Read(id_rsa)`、`Read(id_ed25519)`、`Read(id_ecdsa)`。`Read` の拒否は、同じパスの Edit と Write も止める。

`git push origin --force` のようにフラグが後ろにある形、`git -c` やパス付きの `git`、`sh -c` の中は、Bash のルールでは止まらない。ルールはコマンド文字列の照合で、サンドボックスではない。

`~/.claude/settings.json` の `effortLevel` は、Opus 5.5、Sonnet 5.5、Haiku 5.5、Fable 5.2 とそれより新しいモデルでは無視される。使っているモデルで一度 `/effort high` を実行する。これはそのモデルの `modelSettings` に保存され、リポジトリにはモデル名を書かない。`CLAUDE_CODE_EFFORT_LEVEL` は置かない。この環境変数は `/effort` より優先される。

2回目は、所有キーが既にあればファイルを書き換えない。`CLAUDE_CONFIG_DIR` が `$HOME/.claude` 以外のときは、書いたファイルは読まれない。`doctor` がそのことを出す。

## Cursor

ファイルから入るものは `install.sh` が用意する。

| 場所 | 扱い |
| --- | --- |
| `~/.agents/skills/<name>` | リンクする。Agents Window と Terminal UI の共通の個人スキル |
| `~/.cursor/agents/` | リンクする。エディタのサブエージェント |
| `~/.claude/CLAUDE.md` | リンクする。Claude Code の個人の指示 |
| `~/.claude/settings.json` | 上の所有キーをマージする |
| `~/.grok/config.toml` | 同じ拒否を `[permission].rules` に足す。`action`、`tool`、`pattern`。Terminal UI の権限ファイル |

書かないもの:

- `~/.cursor/cli-config.json`。CLI のリファレンスは権限の場所を `~/.grok/config.toml` の `[permission]` としている。
- `~/.cursor/permissions.json`。これは許可リストで、キーを置くとその種類のアプリ内リストを置き換える。拒否は書けない。
- `~/.cursor/hooks.json`。上の拒否ルールで表せる範囲にはフックを足さない。
- `~/.cursor/mcp.json`。共有するサーバーが無い。秘密の値は置かない。Claude Code のユーザー MCP は `~/.claude.json` にあり、アカウント情報と同じファイルなので触らない。

User Rules は Customize → Rules に手で貼る。正本は `agents/core/AGENTS.md`。`doctor` がそのパスと本文を出す。Cursor は `~/.claude/CLAUDE.md` も、`~/.agents` 配下の指示ファイルも読まない。

Grok Build の Agents Window とホストされた Cloud Agents は、アカウントの User Rules とリポジトリの `AGENTS.md` を読む。ホームのグローバル `AGENTS.md` は読まない。Terminal UI のグローバル規則のファイル名はドキュメントが一つに決めていないので、ここからは足さない。同じツールが二つのパスから同じ文を読まない。

`~/.grok/config.toml` に他の設定があるときは、足りない `[permission].rules` だけを足す。各要素は `action = "deny"` で、`tool` は `bash` か `read`、`pattern` は Claude のルールから括弧の中を取り出したコマンドかパスである。`Bash(...)` という文字列の配列は書かない。Terminal UI はその形を読まない。2回目は、ルールが既にあれば書き換えない。パターンはコマンド文字列の照合で、サンドボックスではない。`GROK_HOME` が `$HOME/.grok` 以外のときは、書いたファイルは読まれない。

`~/.codex/AGENTS.md` や `~/.codex/agents/` がこのリポジトリへのシンボリックリンクなら、そのリンクだけ外す。実体のファイルは残す。

## スキルを足す

```bash
./scripts/new-skill.sh my-skill "何をするか。いつ使うか。"
./scripts/validate-skills.py
./scripts/install.sh
```

`new-skill.sh` が作る名前は、小文字・数字・ハイフン（連続しない）に限る。仕様は Unicode の文字も許すが、その場合はフォルダを手で作り、`validate-skills.py` を通す。`synced` と `anthropic-skills` は Claude Code の予約名。雛形は `scripts/templates/SKILL.template.md`。

## TypeScript と Kotlin

`skills/onu-typescript` と `skills/onu-kotlin` は、その言語の実装、設計、レビューで使う。原則は各スキルの `SKILL.md` に短く書き、細目は `references/` にある。二つの言語で共通の文は短いので、別のスキルには分けていない。

`onu-review` は差分に `.ts` / `.tsx` または `.kt` / `.kts` があると、ゲートの `languages` にその言語の `references/review.md` と検証スクリプトを載せる。レビューはそのファイルをその言語の基準として読む。`SKILL.md` には基準の中身をコピーしない。

検証スクリプトは `skills/onu-typescript/scripts/verify-ts.sh` と `skills/onu-kotlin/scripts/verify-kotlin.sh`。プロジェクトにあるツールだけを、決まった順で実行する。無いツールは結果に `skip` と出て、インストールはしない。書くときの手順は固定で、レビューの判断は失敗が言えるときだけ指摘にする。

## レビュー

`skills/onu-review/` は差分のレビュー手順。手動でも、スケジュールされた非対話の実行でも使う。途中で人に質問しない。モデルの選び方は `skills/onu-review/references/model-tiers.md` にある。言語ごとの基準は上の TypeScript と Kotlin の節。

学び、評価ケース、ログはリポジトリの外、`~/.local/share/onu-review/` に置く。公開してよい抽象的なルールだけを、プルリクエストで `assets/global-rules.json` に足す。`scripts/scrub-check.py` がパス、メール、内部ホスト名、トークンらしい文字列を見て、検証のときにも走る。

## 公開リポジトリ

トークン、メールアドレス、社内の情報、秘密の URL はコミットしない。スキルの本文にも書かない。`.gitignore` は `.env`、鍵、認証情報、`*.local` を除外する。

## 共通の指示

正本は `agents/core/AGENTS.md`。`install.sh` は Claude Code の `~/.claude/CLAUDE.md` へシンボリックリンクを張る。リンク先に実体のファイルがあるときは `~/.local/share/dotfiles-skill-backups/` へ移してからリンクする。2回目は変えない。

作業ディレクトリが `agents/core` のときは、グローバルのリンクとこのファイルが重なる。Cowork のデスクトップセッションは、`~/.claude/CLAUDE.md` 自体がシンボリックリンクだと読まない。

`./scripts/install.sh doctor` は欠けたリンク、違うリンク、管理していない実体、壊れたリンク、一つのツールが同じ指示に二度届く状態、所有キーのずれを表示する。変更はしない。

## ドキュメント

- [Agent Skills 仕様](https://agentskills.io/specification)。フォルダと `SKILL.md`。必須は `name` と `description`。任意の移植用フィールドは `license`、`compatibility`、`metadata`、`allowed-tools`。`name` はフォルダ名と一致する。
- [Cursor の Agent Skills](https://cursor.com/docs/skills)。個人用は `~/.agents/skills` と `~/.cursor/skills`。Terminal UI は `~/.grok/skills` と `~/.agents/skills`。互換で `~/.claude/skills` も読む。同じ名前はメニューで別行になる。
- [Claude Code の Skills](https://code.claude.com/docs/en/skills)。個人用は `~/.claude/skills/<name>/SKILL.md`。スキルフォルダのシンボリックリンクを読む。
- [Claude Code のメモリ](https://code.claude.com/docs/en/memory)。個人の指示は `~/.claude/CLAUDE.md`。シンボリックリンクの先を読む。Cowork のデスクトップセッションは、そのファイル自体がシンボリックリンクだと読まない。
- [Claude Code の設定](https://code.claude.com/docs/en/settings)。ユーザー設定は `~/.claude/settings.json`。Claude Code がこのファイルを書く。
- [Claude Code の権限](https://code.claude.com/docs/en/permissions)。拒否、確認、許可の順。Bash のルールはコマンド文字列に合う形だけを止める。
- [Claude Code の effort](https://code.claude.com/docs/en/model-config)。ユーザー設定の `effortLevel` は、Opus 5.5、Sonnet 5.5、Haiku 5.5、Fable 5.2 とそれより新しいモデルでは無視される。
- [Cursor / Agents Window の Rules](https://cursor.com/docs/context/rules)。User Rules は Customize → Rules に書く。`AGENTS.md` はプロジェクトの中にある。
- [Cursor の Subagents](https://cursor.com/docs/subagents)。ユーザー定義は `~/.cursor/agents/`。Terminal UI は `~/.grok/agents/`。
- [Cursor の MCP](https://cursor.com/docs/context/mcp)。グローバルは `~/.cursor/mcp.json`。ホストされた Cloud Agents はこれを読まない。
- [Cursor の permissions.json](https://cursor.com/docs/reference/permissions)。許可リスト。拒否ルールのファイルではない。
- [Cursor CLI の権限](https://cursor.com/docs/cli/reference/permissions)。Terminal UI は `~/.grok/config.toml` の `[permission]`。
- [Cursor の Hooks](https://cursor.com/docs/hooks)。ユーザーのフックは `~/.cursor/hooks.json`。
- [ホームの設定がどこに効くか](https://docs.grok.com/build/agents-window/customize-cursor)。ホストされた Cloud Agent のホームには、こちらのファイルは無い。
- [Terminal UI の AGENTS.md](https://docs.grok.com/build/features/project-rules)。グローバル規則は `~/.grok/`。ディレクトリの中では `AGENTS.md`、`CLAUDE.md` などをまとめて読む。
- [Claude Code のサブエージェント](https://code.claude.com/docs/en/sub-agents)。モデル欄の違いは `skills/onu-review/references/model-tiers.md`。
