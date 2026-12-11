#!/usr/bin/env bash
# SessionStart フック：台帳への登録に必要な情報を集め、標準出力のプレーンテキストで注入する。
#
# 注意：
# - 環境変数はまとめて扱わず、必要なものだけ名前で取り出す
#   （CLAUDE_CODE_USER_EMAIL などに個人情報が入っているため）
# - フォルダはフルパスではなく末尾名のみ出す
# - git のリモート URL は認証情報を含みうるので、owner/repo だけを取り出す
# - jq などの外部コマンドに依存しない（macOS の標準環境でも動かすため）
# - 失敗してもセッション開始を妨げないよう、常に終了コード 0 で終わる

set -u

# --- 標準入力（フックの入力 JSON）から必要な値だけ取り出す ---
input="$(cat 2>/dev/null || true)"

json_str() {
  # 1 行 JSON / 整形 JSON のどちらでも、"key": "value" の value を取り出す（エスケープは考慮しない）
  printf '%s' "$input" | tr '\n' ' ' | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p"
}

source_kind="$(json_str source)"
[ -n "$source_kind" ] || source_kind="startup"
hook_cwd="$(json_str cwd)"

# --- 実行環境 ---
local_session_id="${CLAUDE_CODE_SESSION_ID:-}"
[ -n "$local_session_id" ] || local_session_id="$(json_str session_id)"

if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ]; then
  kind="cloud"
  remote_id="${CLAUDE_CODE_REMOTE_SESSION_ID:-}"
  if [ -n "$remote_id" ]; then
    cloud_session_id="session_${remote_id#cse_}"
    key="$cloud_session_id"
    url="https://claude.ai/code/$cloud_session_id"
  else
    cloud_session_id=""
    key=""
    url=""
  fi
  host=""
  env_type="${CLAUDE_CODE_REMOTE_ENVIRONMENT_TYPE:-}"
else
  kind="local"
  cloud_session_id=""
  url=""
  if [ -n "$local_session_id" ]; then
    key="local-$local_session_id"
  else
    key=""
  fi
  host="$(hostname 2>/dev/null || true)"
  env_type=""
fi

# --- 作業フォルダ・リポジトリ ---
work_dir="${CLAUDE_PROJECT_DIR:-}"
[ -n "$work_dir" ] || work_dir="$hook_cwd"
[ -n "$work_dir" ] || work_dir="$PWD"
folder="$(basename "$work_dir")"

repo=""
branch=""
if command -v git >/dev/null 2>&1 && git -C "$work_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  remote_url="$(git -C "$work_dir" remote get-url origin 2>/dev/null || true)"
  if [ -n "$remote_url" ]; then
    # https://host/owner/repo(.git)、git@host:owner/repo(.git)、プロキシ経由の .../git/owner/repo のいずれも
    # 末尾 2 要素を owner/repo とみなす
    repo="$(printf '%s' "$remote_url" | sed -E 's#\.git/?$##; s#/+$##; s#^.*[:/]([^/:]+)/([^/:]+)$#\1/\2#')"
    case "$repo" in
      */*) ;;
      *) repo="" ;;
    esac
  fi
  # symbolic-ref はコミットがまだ無いブランチでも名前を返す。detached HEAD では失敗するので空になる
  branch="$(git -C "$work_dir" symbolic-ref --short -q HEAD 2>/dev/null || true)"
fi

# --- 台帳 ---
slug="${SESSION_LEDGER_SLUG:-}"

now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# --- 出力 ---
v() { [ -n "$1" ] && printf '%s' "$1" || printf '(なし)'; }

case "$source_kind" in
  startup)
    action="作業内容が分かった時点で、タイトルを付けて台帳に登録してください（agentState は running）。挨拶だけのやりとりなど、作業内容が決まる前には登録しません。"
    ;;
  resume)
    action="再開されたセッションです。台帳に文書があれば agentState を running、lastSeenAt を更新してください。無ければ、作業内容が分かった時点で登録してください。"
    ;;
  *)
    action="コンテキストが圧縮またはクリアされました。台帳に登録済みかは文書の有無で判断し、未登録なら作業内容が分かった時点で登録してください。キーは下記のとおりです。"
    ;;
esac

cat <<EOF
[session-ledger] このセッションは「Claude Code セッション台帳」に自分を登録・更新します。
登録・更新の手順はスキル session-ledger に従ってください（ツールの選び方、新規作成と更新の違い、競合時の扱い）。

${action}

- 台帳 slug（SESSION_LEDGER_SLUG）: $(v "$slug")
- 文書キー: sessions/$(v "$key")
- env.kind: ${kind}
- env.host: $(v "$host")
- env.envType: $(v "$env_type")
- url: $(v "$url")
- cloudSessionId: $(v "$cloud_session_id")
- localSessionId: $(v "$local_session_id")
- repo: $(v "$repo")
- branch: $(v "$branch")
- folder: $(v "$folder")
- 起動種別: ${source_kind}
- フック実行時刻（UTC）: ${now}

(なし) の項目は null として書いてください。上記以外の環境変数やフルパスは台帳に書かないでください。
EOF

exit 0
