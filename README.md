# Claude Code セッション台帳

Claude Code のセッション（クラウド・ローカル）を状態別のカンバンで一覧する Artifact ページ。
データは Artifact の db に保存し、各セッションの Claude が `db_write` で自分を登録・更新する。

## 使い方

1. `index.html` を Claude の Artifact として公開する。タイトルは「Claude Code セッション台帳」、capability は `{"db": {}, "user": {}}`（アクセスルールは既定）
2. 公開した Artifact の slug を環境変数 `SESSION_LEDGER_SLUG` に設定する
   - ローカル：`~/.claude/settings.json` の `env`
   - クラウド：環境の設定（環境変数またはセットアップスクリプト）
   - 未設定の場合は、セッション側の Claude がタイトルで Artifact を探す
3. 各セッションに登録用プラグイン `session-ledger` を入れる（下記）

## プラグイン `session-ledger`

このリポジトリはプラグインのマーケットプレイス `session-dashboard` を兼ねる。

- SessionStart フック（startup / resume / clear / compact のすべて）が、文書キー・repo・ブランチなどの値と「作業内容が分かったら登録せよ」という短い指示を注入する
- 登録・更新の手順はスキル `session-ledger` にある。セッション側の Claude が、使える db ツール（`mcp__claude-artifacts__db_*` か `ArtifactData`）を判定して書く
- フックは bash で書いており、Windows のネイティブ環境は想定していない

### 導入

ローカル：

```
claude plugin marketplace add akagaya/session-dashboard
claude plugin install session-ledger@session-dashboard
```

クラウド：環境のセットアップスクリプトに同じ 2 行を書く。`SESSION_LEDGER_SLUG` は環境の環境変数で渡す（ローカルの `~/.claude/settings.json` はクラウドに引き継がれない）。

### 台帳の指定方法

`SESSION_LEDGER_SLUG` には Artifact の UUID（`claude-artifacts` の db ツールが `slug` として受け取る値）を入れる。`ArtifactData` には `https://claude.ai/code/artifact/<slug>` を渡す。

## ファイル

- `index.html` … ページ本体（単一ファイル、外部依存なし）
- `.claude-plugin/marketplace.json` … マーケットプレイス定義
- `plugins/session-ledger/` … プラグイン本体（`hooks/`、`skills/session-ledger/SKILL.md`、`skills/session-ledger/adapters/`）

## データ構造

コレクション `sessions`、1セッション＝1ドキュメント。

| キー | 形式 |
|---|---|
| クラウド | `sessions/session_01...`（URL 側のセッション ID） |
| ローカル | `sessions/local-<CLAUDE_CODE_SESSION_ID>` |

| フィールド | 型 | 内容 |
|---|---|---|
| `title` | string | セッション側の Claude が付けるタイトル |
| `url` | string \| null | `https://claude.ai/code/session_...`（クラウドのみ） |
| `cloudSessionId` | string \| null | teleport 用の ID |
| `localSessionId` | string \| null | `CLAUDE_CODE_SESSION_ID`（UUID、resume 用） |
| `env.kind` | `"cloud"` \| `"local"` | 実行環境の種別 |
| `env.host` | string \| null | PC 名（ローカルのみ、そのまま送る） |
| `env.envType` | string \| null | クラウド環境名（`CLAUDE_CODE_REMOTE_ENVIRONMENT_TYPE` など） |
| `repo` | string \| null | `owner/repo` |
| `branch` | string \| null | ブランチ名 |
| `folder` | string \| null | 作業フォルダの末尾名のみ（フルパスは送らない） |
| `agentState` | string | 下表参照 |
| `agentStateAt` | ISO8601 | 状態の更新時刻 |
| `pr` | object \| null | `{number, url, state}`、state は `open` / `draft` / `merged` / `closed` |
| `createdAt` | ISO8601 | セッション開始時刻 |
| `lastSeenAt` | ISO8601 | 最終更新時刻 |
| `note` | string | 任意のメモ |
| `archived` | boolean | ページから操作する |
| `ext` | object | 拡張欄。下記参照 |

### 拡張欄 `ext`

他のツールやプラグインが持つセッションの状態を載せるための汎用の欄。キーは名前空間で、ページは名前空間の意味を知らずに次の形だけを描画する。

| フィールド | 型 | 内容 |
|---|---|---|
| `ext.<名前空間>` | object \| null | `null` なら表示しない |
| `ext.<名前空間>.label` | string | 見出し |
| `ext.<名前空間>.summary` | string | 1 行の要約 |
| `ext.<名前空間>.items` | `{text: string, flag: boolean}[]` | 項目。`flag: true` は強調。先頭 3 件まで表示 |
| `ext.<名前空間>.updatedAt` | ISO8601 | この内容の時点 |

何をどの名前空間に書くかは、スキルのアダプタ（`plugins/session-ledger/skills/session-ledger/adapters/`）が決める。現在のアダプタ：

| 名前空間 | 元 | 内容 |
|---|---|---|
| `open-items` | [open-items](https://github.com/akagaya/claude-code-mods/tree/main/plugins/open-items) の台帳ツール | 開いている件数と、blocking の項目（最大 3 件、本文は 30 字程度） |

アダプタは、元のツールがそのセッションで使えるときだけ働く。元のプラグインに台帳側の変更は要らない。

### agentState とカンバンの列

| 値 | 列 |
|---|---|
| `waiting_permission`, `waiting_input` | 要対応 |
| `running` | 実行中 |
| `idle` | 待機 |
| `ended`, `unknown` | 終了・不明 |

終了以外で `lastSeenAt` が 12 時間以上前のものは「不明」として扱う。

## 書き込み例（Claude の MCP ツール）

```json
{
  "slug": "<SESSION_LEDGER_SLUG>",
  "ops": [{
    "op": "merge",
    "path": "sessions/session_01XXXX",
    "data": {"agentState": "idle", "agentStateAt": "2026-12-10T09:00:00Z", "lastSeenAt": "2026-12-10T09:00:00Z"}
  }]
}
```

既存ドキュメントへの書き込みには `ifVersion` が必要（`db_get` で取得）。
`ArtifactData` では新規作成が `set`、更新が `update` + `if_version`（`get` で取得した `version`）。
