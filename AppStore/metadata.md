# App Store 申請用の文言（LifeSlice Mirror 1.0）

App Store Connect の欄の順に並べています。日本語と英語（U.S.）の2言語ぶんです。
カッコ内は文字数の上限です（すべて上限内に収めてあります）。

---

## 共通の設定

| 項目 | 値 |
| --- | --- |
| プライマリカテゴリ | 写真/ビデオ（Photo & Video） |
| セカンダリカテゴリ | ライフスタイル（Lifestyle） |
| 年齢制限 | 4+（すべての質問に「なし」） |
| 価格 | 無料（必要に応じて） |
| 著作権 | 2026 Yuya Hashimoto |
| App のプライバシー | 「データの収集なし」（Data Not Collected）。トラッキングなし |
| 輸出コンプライアンス | 暗号化なし（Info.plist に ITSAppUsesNonExemptEncryption = NO 済み） |
| サポート URL | https://yuya.github.io/lifeslice-mirror/ （アプリのトップページ。問い合わせ先を載せる） |
| 利用規約（EULA） | App Store Connect の EULA は **Apple 標準のまま**にする（カスタム EULA にすると Apple が求める最低限の条項を全部入れる必要があるため）。`AppStore/terms.md` は Web ページに置き、説明文にリンクを書く。アプリ内の規約は標準 EULA に加えて適用される（第1条2項） |
| プライバシーポリシー URL | https://yuya.github.io/lifeslice-mirror/privacy/ （アプリの設定画面からも開けます。下の「プライバシーポリシー」の文に差し替えてから申請する） |

---

## 日本語

### 名前（30）
LifeSlice Mirror

### サブタイトル（30）
鏡を見るたび、素の自分がたまる

### プロモーションテキスト（170）
ただの鏡として使うだけ。手が止まった瞬間の前後から、気を抜いた1コマを自動で残します。たまった顔は、ぱらぱら動くGIFやMP4に。

### 説明（4000）
LifeSlice Mirror は、いつもの鏡のように使うだけで、ふだんの自分の顔が少しずつたまっていくアプリです。

前髪を直す、歯に何かついていないか見る、出かける前にちらっと確認する。そんな何気ない瞬間に、手が止まった前後の数秒から1コマだけを選んで残します。キメ顔ではなく、まばたきの途中や、ぼんやりした顔が選ばれやすいのがポイントです。

■ 鏡として
・インカメラの鏡。「鏡」と「相手から見た向き」を切り替え
・ピンチで拡大、明るさの調整、画面を明るくするライト
・タップで一時停止して、止めたまま拡大して細かく確認
・4:3 の引きの絵、背景ぼかし
・ロック中でも、カメラコントロールやアクションボタン、ロック画面のボタンからすぐ鏡に

■ 自動で残る「スライス」
・顔が映って手が止まると、その前後（初期設定は前後3秒、0〜5秒で変更可）から1コマを抽選
・ブレ・まばたき・口が開いている・首が傾いているコマほど当たりやすく（強さは調整可）
・暗すぎるコマは選びません
・撮った瞬間は画面が白く光り「+1」が出るので、知らないうちに撮られることはありません
・上の「自動撮影オン」をタップすると、いつでもオフにしてただの鏡として使えます
・残すのは選んだ1コマだけ。映像は保存せず、端末の容量を圧迫しません

■ リールにする
・たまったスライスを、ぱらぱら動く GIF / MP4 に
・月や期間で範囲を選択。速さ、大きさ、縦横比（9:16 / 3:4 / 1:1）
・フィルタ、日付スタンプ（書き方・フォント・色・位置）
・256色〜白黒2値まで減色。携帯ゲーム機風の4階調や、ドット感を出すピクセル化も
・書き出したリールはアプリ内に残り、すぐ共有できます

■ そのほか
・ホーム画面とロック画面のウィジェット
・写真アプリの「LifeSlice Mirror」アルバムへの自動保存（任意）
・日本語と英語に対応

■ プライバシー
写真も映像も、すべて端末の中だけで処理します。サーバーへの送信、アカウント登録、広告、トラッキングは一切ありません。

### キーワード（100）
鏡,ミラー,手鏡,自撮り,セルフィー,GIF,パラパラ,タイムラプス,日記,記録,顔,ライフログ,インカメラ,ドット絵

### このバージョンの新機能
（初回リリースでは入力不要）

---

## English (U.S.)

### Name (30)
LifeSlice Mirror

### Subtitle (30)
A candid you, every glance

### Promotional Text (170)
Just use it as a mirror. When you hold still, it quietly keeps one off-guard frame from around that moment. Flip them into a GIF or MP4 later.

### Description (4000)
LifeSlice Mirror is a mirror that quietly collects the real you, one glance at a time.

Fixing your hair, checking your teeth, a quick look before heading out. In those everyday moments, it picks a single frame from the few seconds around when you held still. Not your posed face: blinks, half-yawns and blank stares are more likely to win.

MIRROR
- Front camera mirror. Switch between mirror view and how others see you
- Pinch to zoom, adjust brightness, light up the screen
- Tap to freeze, then zoom into the paused mirror
- 4:3 wide view and background blur
- Opens right from the Camera Control, the Action button or the Lock Screen

SLICES, AUTOMATICALLY
- When your face is in view and you hold still, one frame is drawn from around that moment (3 seconds either side by default, adjustable from 0 to 5)
- Blurry, blinking, open-mouthed or tilted frames get more lottery tickets (adjustable)
- Frames that are too dark are skipped
- The screen flashes white and shows "+1" when a slice is kept, so nothing happens behind your back
- Tap "Auto capture on" at any time to turn it off and use a plain mirror
- Only the chosen frame is kept. No video is stored, so it won't eat your storage

MAKE A REEL
- Turn your slices into a flipbook GIF or MP4
- Pick a month or a date range. Choose speed, size and shape (9:16, 3:4, 1:1)
- Filters and date stamps (format, font, color, position)
- Reduce colors from 256 down to 1-bit, including a 4-shade handheld game look and a chunky pixelate option
- Reels are kept in the app and ready to share

ALSO
- Home Screen and Lock Screen widgets
- Optional auto-save to a "LifeSlice Mirror" album in Photos
- English and Japanese

PRIVACY
Everything is processed on your iPhone. No servers, no accounts, no ads, no tracking.

### Keywords (100)
mirror,selfie,candid,gif,flipbook,timelapse,diary,face,lifelog,front camera,pixel,makeup,grooming

### What's New
(Not needed for the first release)

---

## 審査メモ（App Review Information > Notes）

英語で書くのが無難です。

```
LifeSlice Mirror is a front-camera mirror app.

How auto capture works
- On first launch, a consent screen explains auto capture. The camera does not start until the user answers.
- While the mirror is open and auto capture is on, a red "Auto capture on" badge is always visible (it cannot be hidden in Settings). Tapping it turns auto capture off.
- When the face is visible and the device is held still for about 1 second, the app keeps ONE frame chosen from a few seconds (3 s by default) around that moment. The frame is chosen about 3 seconds later, once the "after" part of the window has been buffered. The screen flashes white and shows "+1" each time. A minimum interval (30 seconds by default) applies between captures.
- Only that single JPEG is stored, inside the app. The short frame buffer lives in memory and is discarded when the mirror closes. No video is recorded or saved.
- Nothing leaves the device: no network requests, no accounts, no analytics, no ads.

How to test
1. Launch the app and accept the consent screen.
2. Look at the screen and hold the iPhone still. About 4 seconds later the screen flashes and "+1" appears.
3. Tap the thumbnail at the bottom left to see slices, then "Make a reel" (needs 12 slices by default; the threshold can be lowered in Settings).

Lock Screen / Camera Control
- The LifeSliceCapture extension (LockedCameraCapture) opens the same mirror while the device is locked. It can be assigned to the Camera Control or the Action button ("LifeSlice Mirror Camera" control).

No login is required.
```

---

## プライバシーポリシー（URL 用のページに置く文）

### 日本語
LifeSlice Mirror（以下「本アプリ」）は、利用者の情報を収集しません。

- 本アプリはインカメラの映像を、鏡として表示するためと、利用者が許可した場合に1コマを保存するためだけに使います。
- 保存した画像と書き出したリールは、利用者の端末の中（本アプリの保存領域、および利用者が選んだ場合は写真アプリ）にだけ保存されます。
- 映像・画像・利用状況を含め、いかなる情報も外部のサーバーへ送信しません。アカウント登録、広告、解析ツール、トラッキングはありません。
- 端末の動き（モーションセンサー）は、手が止まったことを知るためだけに端末内で使い、記録しません。
- 位置情報は、利用者が「撮らない場所」を登録したときだけ、その場所にいるかを確かめるために、鏡を開いている間だけ端末内で使います。記録も送信もしません。
- 本アプリ内の画像は、iCloud バックアップおよびパソコンへのバックアップの対象外です。
- 本アプリを削除すると、本アプリ内のデータはすべて消えます。写真アプリに保存したものは残ります。

お問い合わせ: （メールアドレスまたはサポートページ）
制定日: 2026年12月

### English
LifeSlice Mirror ("the app") does not collect any information about you.

- The app uses the front camera only to show a mirror and, if you allow it, to keep single frames.
- Saved images and exported reels stay on your device (in the app's storage, and in Photos if you choose).
- No data of any kind, including video, images or usage, is sent to any server. There are no accounts, ads, analytics or tracking.
- Motion sensor data is used on the device only to detect when you hold still, and is not recorded.
- Location is used only if you register places where auto capture should pause, only to check whether you are at one of them, only on the device and only while the mirror is open. It is never recorded or sent.
- Images inside the app are excluded from iCloud Backup and computer backups.
- Deleting the app removes all of its data. Anything you saved to Photos stays there.

Contact: (email address or support page)
Effective: December 2026

---

## スクリーンショット

- `python3 AppStore/make_screenshots.py` で、必須の中サイズ（1206 x 2622）と大サイズ（1320 x 2868）を日英ぶん作れます。App Store Connect には少なくとも中サイズを入れます。
- 元のスクショは `AppStore/source/` に置きます（1-mirror.png, 2-pause.png, 3-slice.png, 4-reel.png）。顔が写るので、このフォルダと出力先の `AppStore/screenshots/` は git に入れない設定にしてあります。
- アプリアイコン（1024）は `App/Assets.xcassets/AppIcon.appiconset/icon-1024.png` がそのまま使えます。
