# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.039 |
| アプリ名 | あいぞめ広げ / Indigo Spread（AI が決めた。本人の許可 2026-11-04） |
| サポート URL | https://github.com/enludus-daily/app-20261217-indigo-spread/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261217-indigo-spread/blob/main/PRIVACY.md |
| 年齢区分の答え | 下書き：すべて「なし」（布と壺の絵だけ。暴力・ギャンブル・Web・生成 AI・ユーザー作成コンテンツなし）。API では入れないので本人が入力 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：道具ではなく、決まりのあるパズルゲーム（30 枚＋毎日かわる 60 枚、解き手で確かめた中身、重ね染め・絞り・媒染の判断）
- 既存のアプリとの意味のある違い：色を広げるパズルはあるが、どれも色の点のマス目で、「同じ色を重ねて濃くし、お手本の濃さに合わせる」型と、染めた布が記録として物干しに並ぶ型は見当たらない
- 長く使える価値（4.2）：毎日の布と続けた日数、染めた反物の長さ、自分の染め方で並ぶ物干し
- 他社の名前・商標・見た目を使っていないか：使っていない（色を広げる仕組みだけを借り、名前・絵は自作。キーワードにも他社の名前なし）
- Apple Intelligence を使う場合、使えない端末での動き：使わない

## 収益の道筋（本人が選ぶ）

- 選んだ形：**買い切りの Pro ¥480**（`com.enludus.daily.039.pro`、家族共有あり。StoreKit 2・`Configuration.storekit`）
- 理由：中身は「布の追加・もどす・布の種類」の解放で、あとから増え続けるものではない（サブスクにする理由がない）。詳しくは README の「課金」
- App 内課金の商品は App Store Connect の App ができてから `asc.yml` の products で作る（枠 039 の App が無いため未作成）

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
