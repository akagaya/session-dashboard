# CLAUDE.md — Claude Code セッション台帳

このリポジトリは、Claude Code のセッション（クラウド・ローカル）を一覧するダッシュボードと、それに自動登録するためのプラグインを置く場所。
仕組み一式を公開リポジトリとして置く。台帳の slug や実際のセッション ID など、手元固有の情報は `CLAUDE.local.md`（`.gitignore` 済み）に書き、このファイルには書かない。

## 目的

セッションを大量に立てると、どれが何の作業だったか分からなくなる。各セッションが自分を台帳に登録し、状態別のカンバンで一覧できるようにする。

## 現状（2026-12-11 時点）

- ダッシュボード本体 `index.html` は Artifact として公開済み（所有者のみ閲覧可）。capability は `{"db": {}, "user": {}}`
- 台帳への読み書きは、ローカル CLI・クラウドの両方で確認済み（下記「確認済みの事実」）
- スキーマ・状態値・書き込み例は `README.md` を参照
- プラグインは未着手

## 決定事項

| 項目 | 決定 |
|---|---|
| 書き込み経路 | **A 案**：フックで指示を注入し、セッション側の Claude が Artifact の db ツールで書く。フックから直接は書けない（確認済み） |
| 台帳の slug | コードに埋め込まない。環境変数 `SESSION_LEDGER_SLUG` で渡し、未設定なら Claude がタイトル「Claude Code セッション台帳」の Artifact を探す |
| 配布 | このリポジトリを公開し、プラグインのマーケットプレイスとしても使う。クラウドは環境のセットアップスクリプトで `claude plugin marketplace add` / `install` する |
| タイトル | 登録時にセッション側の Claude 自身が付ける |
| PC 名 | そのまま送る（`env.host`） |
| フォルダ | 末尾名のみ送る。フルパスは送らない |
| 状態の持ち方 | エージェント状態（`agentState`）と PR 状態（`pr.state`）は別軸で持つ |
| UI | 業務向け。状態別カンバン（要対応／実行中／待機／終了・不明）、PR はカード内の属性 |
| UI の禁止事項 | 紺と黄色は使わない。角丸は使わない。絵文字・パステル・ピル型バッジは使わない |

## 確認済みの事実

### 環境変数

| 変数 | ローカル CLI | クラウド |
|---|---|---|
| `CLAUDE_CODE_SESSION_ID` | UUID | UUID（URL 側の ID とは別物） |
| `CLAUDE_CODE_REMOTE` | 未設定 | `true` |
| `CLAUDE_CODE_REMOTE_ENVIRONMENT_TYPE` | 未設定 | `cloud_default` など |
| `CLAUDE_CODE_REMOTE_SESSION_ID` | 未設定 | `cse_...` |
| `CLAUDE_CODE_ENTRYPOINT` | `cli` | `remote_desktop`（デスクトップアプリ起点）など |
| `CLAUDE_CODE_USER_EMAIL` | — | **実メールアドレスが入っている**。フックで `env` をまとめて送らず、必要な変数だけ名前で取り出すこと |

- URL 側のセッション ID は `CLAUDE_CODE_REMOTE_SESSION_ID` の `cse_` を `session_` に置き換えたもの。公式ドキュメント（claude-code-on-the-web）に `https://claude.ai/code/${CLAUDE_CODE_REMOTE_SESSION_ID/#cse_/session_}` と明記があり、実測でも 2 件一致した
- Artifact のページから呼べる Claude Code Remote 系のツールはスケジュールタスク関連のみで、セッション一覧は取れない（だから自己登録方式にしている）

### 台帳 db を触るツール（環境によって違う）

| 環境 | ツール | 新規作成 | 更新 |
|---|---|---|---|
| ローカル CLI | `mcp__claude-artifacts__db_*` | `set` / `merge` | `merge` + `ifVersion` |
| クラウド（デスクトップアプリ起点） | `mcp__claude-artifacts__db_*`（ToolSearch で遅延ロード） | `merge` | `merge` + `ifVersion` |
| クラウド（CLI の `claude --cloud` 起点） | `ArtifactData`（`claude-artifacts` は無い） | `set` | `update`（文書が無いと失敗する） |

- 両ツールは同じ db を見ている（`ArtifactData` で書いた文書をローカルの `db_get` で読めた）
- `claude -p`（SDK モード）では `claude-artifacts` が既定で読み込まれない（`artifact_tool_off (sdk_default_off)`）
- デスクトップアプリ起点のクラウドでは `CLAUDE_CODE_DISABLE_ARTIFACT=1` でも db ツールは使えた

### フック

- フックの種類に `mcp_tool` はあるが、`claude-artifacts` は明示的に拒否される：`Hooks can't call tools of MCP server 'claude-artifacts' (the Artifacts MCP server), because a hook's call skips your permission rules.`
- SessionStart では起動時点で MCP サーバーが未接続のため `mcp_tool` は飛ばされる（ドキュメントどおり）
- SessionEnd では `mcp_tool` 自体が使えない（`no MCP client context`）
- よって、権限待ち・入力待ちなどモデルが止まっている状態は書けない。SessionEnd での終了記録もできないので、ページ側の「12 時間無更新で不明」で扱う
- SessionStart は `command` と `mcp_tool` のみ対応。`additionalContext` は `hookSpecificOutput` で返すか、標準出力のプレーンテキストでもよい（上限 10,000 文字）

### クラウドへの配布

- ユーザー単位のプラグインや `~/.claude/settings.json` はクラウドに引き継がれない
- クラウド環境のセットアップスクリプトで `claude plugin marketplace add <owner/repo>` と `claude plugin install` を実行すれば入る（公開リポジトリで確認済み）
- 非公開リポジトリは取り込めない。クラウドの git 認証はセッションのリポジトリにしか効かず、`could not read Username` で失敗した（セッション内のシェルで確認。セットアップスクリプトでも同じ認証経路と推測）

## 未確認事項

1. Web 起点・GitHub Action 起点のクラウド環境で、どちらの db ツールが提供されるか
2. `ArtifactData` の `update` で `ifVersion` 相当の競合検出ができるか

## 次の作業：プラグイン

想定構成（未実装）。

- **SessionStart フック**（`command`）：以下を集めて `additionalContext` で注入する
  - PC 名（`hostname`）、フォルダ末尾名、`owner/repo`、ブランチ、`CLAUDE_CODE_SESSION_ID`、`CLAUDE_CODE_REMOTE` / 環境種別、URL 側のセッション ID、`SESSION_LEDGER_SLUG`
  - 「作業内容が分かった時点でタイトルを付けて `sessions/<key>` に登録せよ」という指示
- **スキル**：状態や PR を更新するときの手順書
  - キーの決め方、slug が未設定のときの探し方
  - 使えるツールの判定（`claude-artifacts` の db ツールか `ArtifactData` か）と、ツールごとの新規作成・更新の操作
- 状態の更新タイミングは、モデルが動いているとき（開始、PR 作成時、作業完了時）に限られる

## 作業ルール

- コメントやドキュメントは日本語で書く（bat / PowerShell など文字化けの恐れがある場合は除く）
- 結果が変わる不明点は推測で進めず、ユーザーに確認する
- 公開リポジトリなので、slug・セッション ID・Artifact の URL をコミットしない。必要なら `CLAUDE.local.md` に書く
- 外部への通信に個人情報を含めない。PC 名とフォルダ末尾名は上記の決定どおり送ってよいが、それ以外（氏名、メール、フルパスなど）は送る前に確認する
- 作業は新規ブランチで行い、ブランチ名は作業内容が分かるものにする
- コミットの author は `akagaya <8995726+akagaya@users.noreply.github.com>` を使う。Claude が作成したコミットには `Co-Authored-By: Claude` トレーラーを付ける
