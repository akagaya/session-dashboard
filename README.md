# Claude Code セッション台帳

Claude Code のセッション（クラウド・ローカル）を状態別のカンバンで一覧する Artifact ページ。
データは Artifact の db に保存し、各セッションの Claude が `db_write` で自分を登録・更新する。

## 使い方

1. `index.html` を Claude の Artifact として公開する。タイトルは「Claude Code セッション台帳」、capability は `{"db": {}, "user": {}}`（アクセスルールは既定）
2. 公開した Artifact の slug を環境変数 `SESSION_LEDGER_SLUG` に設定する
   - ローカル：`~/.claude/settings.json` の `env`
   - クラウド：環境の設定（環境変数またはセットアップスクリプト）
   - 未設定の場合は、セッション側の Claude がタイトルで Artifact を探す
3. 各セッションに登録用プラグインを入れる（未実装）

## ファイル

- `index.html` … ページ本体（単一ファイル、外部依存なし）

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
