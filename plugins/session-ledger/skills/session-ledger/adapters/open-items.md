# アダプタ：open-items

open-items プラグインの台帳ツール（`mcp__open-items__ledger`）にある開いている未決事項をすべて `ext.open-items` に写します。open-items 側は台帳のことを知りません。写す作業はこのセッションの Claude が行います。

## 書く内容

| フィールド | 値 |
|---|---|
| `label` | `"未決"` |
| `summary` | `"<開いている件数> 件（blocking <件数>）"`。blocking が 0 件なら `"<開いている件数> 件"` |
| `items` | 開いている項目すべて。blocking の項目を先に、それぞれ古い順。各項目は `{"text": "<ID> <本文>", "flag": <blocking なら true、それ以外は false>}` |
| `updatedAt` | 現在時刻（UTC、ISO8601。書き込みの直前に `date -u +%Y-%m-%dT%H:%M:%SZ` で取得） |

- 本文は 30 字程度で切り、切った場合は末尾に `…` を付ける
- 開いている項目が 0 件になったら、`ext.open-items` を `null` にする

## いつ書くか

- 台帳ツールの最新の結果（どの操作も、開いている項目の一覧を返す）を元にする。書くためだけに台帳ツールを呼ばない
- 前回写した内容（項目の追加・解決・再開、blocking の変化）から変わったときだけ書く。変わっていなければ送らない
- 書き方はスキル本体の「6. 拡張欄 ext」の共通ルールに従う

## 例

```json
"ext": {
  "open-items": {
    "label": "未決",
    "summary": "3 件（blocking 1）",
    "items": [
      {"text": "Q2 A〜D のどれで進めるか", "flag": true},
      {"text": "Q1 既定のポート番号は 8080 と仮定", "flag": false},
      {"text": "Q3 API の上限値は未検証", "flag": false}
    ],
    "updatedAt": "2026-12-11T09:00:00Z"
  }
}
```
