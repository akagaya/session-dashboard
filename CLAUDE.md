# CLAUDE.md — Claude Code セッション台帳

このリポジトリは、Claude Code のセッション（クラウド・ローカル）を一覧するダッシュボードと、それに自動登録するためのプラグインを置く場所。
仕組み一式を公開リポジトリとして置く。台帳の slug や実際のセッション ID など、手元固有の情報は `CLAUDE.local.md`（`.gitignore` 済み）に書き、このファイルには書かない。

## 目的

セッションを大量に立てると、どれが何の作業だったか分からなくなる。各セッションが自分を台帳に登録し、状態別のカンバンで一覧できるようにする。

## 現状（2026-12-12 時点）

- ダッシュボード本体 `index.html` は Artifact として公開済み（所有者のみ閲覧可）。capability は `{"db": {}, "user": {}}`
- 台帳への読み書きは、ローカル CLI・クラウドの両方で確認済み（下記「確認済みの事実」）
- スキーマ・状態値・書き込み例は `README.md` を参照
- 汎用の拡張欄 `ext` と、open-items 用のアダプタを追加（session-ledger 0.2.0）。ページの描画はモックデータで確認済み。ローカル CLI の実際のセッションでも、アダプタが未決事項を `ext.open-items` に写し、ページに表示されること、0 件で `null` にして表示が消えることを確認済み（2026-12-12、session-ledger 0.2.1）
- プラグイン `session-ledger` の初版を実装済み（`plugins/session-ledger/`、マーケットプレイスは `.claude-plugin/marketplace.json`）。クラウド（`claude --cloud` 相当の引き継ぎ起点）でフック出力どおりに `ArtifactData` で登録できることを確認済み。モバイルアプリ起点（`remote_mobile`）のクラウドでも、フックの注入・スキルの読み込み・`claude-artifacts` での登録と更新を確認済み（2026-12-11）。ローカル CLI でも、フックの注入・スキルの読み込み・`claude-artifacts` での新規作成（`merge`）と更新（`merge` + `ifVersion`）・ページでの表示を確認済み（2026-12-12）。デスクトップアプリ起点（`remote_desktop`）のクラウドでも、フックの注入・スキルの読み込み・`claude-artifacts` での新規作成（`merge`）と更新（`merge` + `ifVersion`）を確認済み（2026-12-12）。その後、プラグイン 0.2.1 の環境（セッション情報の `origin` が `desktop_app`）で、カードのページ表示と、`ext.open-items` の表示・`null` での消去も確認済み（2026-12-12）。Web 起点（セッション情報の `origin` が `web_claude_ai`）のクラウドでも、フックの注入・スキルの読み込み・`claude-artifacts` での新規作成（`merge`）と更新（`merge` + `ifVersion`）を確認済み（2026-12-12。ページでの表示は未確認）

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
| UI | 業務向け。状態別カンバン（要対応／実行中／待機／終了・不明）、PR はカード内の属性。ライトが主で、カードとボタンは影で浮かせる。1100px 以下は列を横スクロールで切り替え、640px 以下はタブ＋横スワイプで 1 列ずつ表示する |
| UI の禁止事項 | 紺と黄色は使わない。角丸は使わない。パステル・ピル型バッジは使わない。絵文字は控えめに（列見出し・実行環境のみ） |
| テーマ | 自動 → ライト → ダークと回る 1 つのボタン（表示はテキスト）でページ内で切り替える。ビューアが付ける `data-theme` とは別の属性 `data-user-theme` で上書きし、選択は `localStorage` に残す（端末ごと） |
| 他プラグインの情報 | 汎用の拡張欄 `ext.<名前空間>` に、決まった形（`label` / `summary` / `items[{text, flag}]` / `updatedAt`）で載せる。ページは名前空間の意味を知らない |
| 拡張欄への連携の置き場所 | session-ledger のスキルのアダプタ（`skills/session-ledger/adapters/`）。連携元のプラグイン（open-items など）は変更しない。依存は「session-ledger が連携元のツール名を知る」の一方向だけ |
| セッションの終了 | 作業が終わったと Claude が明確に判断したとき（終了の明言、PR のマージまたはクローズで残作業なし、中止・中断の明言、完了の受け取り）に `ended` を書く。迷う場合は `idle`。blocking の未決事項が残っていれば書かない。後から依頼が来たら `running` に戻す |
| open-items の載せ方 | 件数と、開いている項目すべて（blocking を先に並べて `flag: true`、本文 30 字程度）。ページも全件を表示する。既存の状態更新の書き込みに相乗りし、変化があったときだけ書く |

## 確認済みの事実

### 環境変数

| 変数 | ローカル CLI | クラウド |
|---|---|---|
| `CLAUDE_CODE_SESSION_ID` | UUID | UUID（URL 側の ID とは別物） |
| `CLAUDE_CODE_REMOTE` | 未設定 | `true` |
| `CLAUDE_CODE_REMOTE_ENVIRONMENT_TYPE` | 未設定 | `cloud_default` など |
| `CLAUDE_CODE_REMOTE_SESSION_ID` | 未設定 | `cse_...` |
| `CLAUDE_CODE_ENTRYPOINT` | `cli` | `remote_desktop`（デスクトップアプリ起点）、`remote_mobile`（モバイルアプリ起点と推測。名前からの推測で、起動元との対応は未検証）、`remote`（Web 起点で確認。ローカルセッションからの引き継ぎ起点も `remote` としていた）など |
| `CLAUDE_CODE_USER_EMAIL` | — | **実メールアドレスが入っている**。フックで `env` をまとめて送らず、必要な変数だけ名前で取り出すこと |

- URL 側のセッション ID は `CLAUDE_CODE_REMOTE_SESSION_ID` の `cse_` を `session_` に置き換えたもの。公式ドキュメント（claude-code-on-the-web）に `https://claude.ai/code/${CLAUDE_CODE_REMOTE_SESSION_ID/#cse_/session_}` と明記があり、実測でも 2 件一致した
- `CLAUDE_CODE_ENTRYPOINT=remote` は Web 起点でも出るため、この変数だけでは起動元を区別できない。起動元は Claude Code Remote の `get_session` が返す `origin`（Web 起点は `web_claude_ai`、デスクトップアプリ起点は `desktop_app`）で確かめる
- Artifact のページから呼べる Claude Code Remote 系のツールはスケジュールタスク関連のみで、セッション一覧は取れない（だから自己登録方式にしている）

### 台帳 db を触るツール（環境によって違う）

| 環境 | ツール | 新規作成 | 更新 |
|---|---|---|---|
| ローカル CLI | `mcp__claude-artifacts__db_*` | `set` / `merge` | `merge` + `ifVersion` |
| クラウド（デスクトップアプリ起点） | `mcp__claude-artifacts__db_*`（ToolSearch で遅延ロード。プラグイン経由の登録でも確認済み） | `merge` | `merge` + `ifVersion` |
| クラウド（`remote_mobile` 起点） | `mcp__claude-artifacts__db_*`（ToolSearch で遅延ロード。`ArtifactData` は使わずに済んだ） | `merge` | `merge` + `ifVersion` |
| クラウド（Web 起点、`origin: web_claude_ai`、entrypoint は `remote`） | `mcp__claude-artifacts__db_*`（ToolSearch で遅延ロード。プラグイン経由の登録で確認済み） | `merge` | `merge` + `ifVersion` |
| クラウド（CLI の `claude --cloud` 起点、ローカルからの引き継ぎ起点。entrypoint は `remote`） | `ArtifactData`（`claude-artifacts` は無い。entrypoint が同じ `remote` の Web 起点では `claude-artifacts` が使えたので、entrypoint ではどちらのツールかを判別できない） | `set` | `update` + `if_version`（文書が無いと失敗する） |

- 両ツールは同じ db を見ている（`ArtifactData` で書いた文書をローカルの `db_get` で読めた）
- `ArtifactData` の `url` には `https://claude.ai/code/artifact/<slug>`（slug は UUID 形式）を渡せる。`https://claude.ai/artifact/<短い ID>` 形式（`Artifact` の list に出る URL）でも同じ db を読めた
- `ArtifactData` の `update` に古い `if_version` を渡すと `version_mismatch` で失敗し、何も書かれない（競合検出は機能する）
- `claude-artifacts` の `db_write`（`merge`）に古い `ifVersion` を渡した場合も、409 `version_mismatch` で失敗し、何も書かれない
- `claude-artifacts` の `merge` は入れ子のオブジェクトを深くマージする（`ext.a` を書いた後に `ext.b` を書いても `ext.a` は残る）。配列は丸ごと置き換わる。`{"__delete__": true}` は入れ子の中でも効く（2026-12-11、クラウドで確認）
- `ArtifactData` の `update` も入れ子のオブジェクトを深くマージする（`ext.a` を書いた後に `ext.b` を書いても `ext.a` は残る）。`{"__delete__": true}` も入れ子の中で効き、指定したキーだけが消える。確かめたのは 2 段の入れ子（`ext.<名前空間>`）までで、より深い入れ子と配列は未確認（2026-12-12、クラウドで確認）。これを受けて、スキルは両ツールとも `ext` の自分の名前空間だけを送る（session-ledger 0.2.2）
- 環境変数（`SESSION_LEDGER_SLUG` を含む）はクラウド環境ごとに設定する。設定していない環境で起動したセッションには入らない（Default に設定済みでも、別の環境で起動したセッションでは未設定だった）
- `claude -p`（SDK モード）では `claude-artifacts` が既定で読み込まれない（`artifact_tool_off (sdk_default_off)`）
- デスクトップアプリ起点のクラウドでは `CLAUDE_CODE_DISABLE_ARTIFACT=1` でも db ツールは使えた

### フック

- フックの種類に `mcp_tool` はあるが、`claude-artifacts` は明示的に拒否される：`Hooks can't call tools of MCP server 'claude-artifacts' (the Artifacts MCP server), because a hook's call skips your permission rules.`
- SessionStart では起動時点で MCP サーバーが未接続のため `mcp_tool` は飛ばされる（ドキュメントどおり）
- SessionEnd では `mcp_tool` 自体が使えない（`no MCP client context`）
- よって、権限待ち・入力待ちなどモデルが止まっている状態は書けない。SessionEnd での終了記録もできないので、ページ側の「12 時間無更新で不明」で扱う
- SessionStart は `command` と `mcp_tool` のみ対応。`additionalContext` は `hookSpecificOutput` で返すか、標準出力のプレーンテキストでもよい（上限 10,000 文字）
- mod（hooks module）からは、`$.mcp.call("claude-artifacts", "db_get", …)` で台帳を読めた（`isError=false`。2026-12-12、ローカル CLI で確認）。設定ファイルのフックと違い、権限の確認を飛ばすことを理由に拒否されなかった。書き込みも、`$.mcp.call("claude-artifacts", "db_write", …)` の `merge` で `hooktest` に文書を新規作成でき、セッション側の `db_get` で中身を確認した。既にある文書に `ifVersion` なしで書くと 409 `version_mismatch` で失敗し、競合検出は mod 経由でも働く（2026-12-12、ローカル CLI で確認）。mod の中では `new Date().toISOString()` で現在時刻が取れた

### クラウドへの配布

- ユーザー単位のプラグインや `~/.claude/settings.json` はクラウドに引き継がれない
- クラウド環境のセットアップスクリプトで `claude plugin marketplace add <owner/repo>` と `claude plugin install` を実行すれば入る（公開リポジトリで確認済み）
- 非公開リポジトリは取り込めない。クラウドの git 認証はセッションのリポジトリにしか効かず、`could not read Username` で失敗した（セッション内のシェルで確認。セットアップスクリプトでも同じ認証経路と推測）

## 未確認事項

1. GitHub Action 起点のクラウド環境で、どちらの db ツールが提供されるか（`remote_mobile` 起点・Web 起点は `claude-artifacts` と確認済み）
2. mod から台帳に書く場合に、権限待ち・入力待ちなどモデルが止まっている状態を捉えられるイベントがあるか、クラウドに mod を配布できるか（mod から `claude-artifacts` の読み書きができることは確認済み）

## プラグインの構成（実装済み）

| 項目 | 内容 |
|---|---|
| マーケットプレイス名 | `session-dashboard`（`.claude-plugin/marketplace.json`） |
| プラグイン名 | `session-ledger`（`plugins/session-ledger/`） |
| SessionStart フック | `hooks/session-start.sh`。matcher なし（全起動種別）。値と短い指示をプレーンテキストで標準出力に出す。jq に依存しない |
| スキル | `skills/session-ledger/SKILL.md`。台帳の特定、ツール判定、新規作成と更新、書く内容とタイミング。手順の正はこのスキル一箇所 |
| アダプタ | `skills/session-ledger/adapters/*.md`。拡張欄 `ext` に何を写すかを連携元ごとに定める。連携元のツールが使えるときだけ読む（現在は `open-items.md`） |

- フックは単体でも検証済み：ローカル／クラウド、startup／resume／compact、https（トークン入り）・ssh・プロキシ形式のリモート URL、git なし、標準入力が空、detached HEAD、コミットがまだ無いブランチ。いずれも終了コード 0 で、メールアドレス・トークン・フルパスは出力されない
- branch は `git symbolic-ref --short -q HEAD` で取る（`rev-parse --abbrev-ref HEAD` はコミットがまだ無いブランチで失敗するため）。detached HEAD では null
- セッション ID が取れず文書キーが `sessions/(なし)` になった場合、スキルの指示により登録しない
- 状態の更新タイミングは、モデルが動いているとき（開始、質問前、作業完了時、PR 作成時、終了と判断したとき）に限られる。`waiting_permission` は書けない

## 作業ルール

- コメントやドキュメントは日本語で書く（bat / PowerShell など文字化けの恐れがある場合は除く）
- 結果が変わる不明点は推測で進めず、ユーザーに確認する
- 公開リポジトリなので、slug・セッション ID・Artifact の URL をコミットしない。必要なら `CLAUDE.local.md` に書く
  - コミットメッセージ、PR の本文・タイトル、Issue や PR へのコメントも同じ扱い。Claude Code が既定で付ける帰属表示のうち、セッション URL を含むもの（`Claude-Session:` トレーラー、PR 本文末尾の `https://claude.ai/code/session_...`）は付けない。`Co-Authored-By` トレーラーと PR 本文の「Generated with Claude Code」の行は付けてよい
- 外部への通信に個人情報を含めない。PC 名とフォルダ末尾名は上記の決定どおり送ってよいが、それ以外（氏名、メール、フルパスなど）は送る前に確認する
- 作業は新規ブランチで行い、ブランチ名は作業内容が分かるものにする
- コミットの author は `akagaya <8995726+akagaya@users.noreply.github.com>` を使う。Claude が作成したコミットには `Co-Authored-By: Claude` トレーラーを付ける
