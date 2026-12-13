import Foundation

/// 設定のキーと初期値。SwiftUI 側は @AppStorage、ロジック側は Prefs.xxx で読む。
enum Prefs {
    enum Key {
        static let preWindow = "surprise.pre"            // 止まった瞬間より前の振り幅（秒）
        static let postWindow = "surprise.post"          // 止まった瞬間より後の振り幅（秒）
        static let slicing = "slicing.enabled"           // スライスを集めるか（オフ＝ただの鏡）
        static let backgroundBlur = "mirror.blur"        // 背景ぼかし
        static let wideView = "mirror.wide"              // 4:3（引きの絵）
        static let showShare = "ui.showShare"            // 共有ボタンを出すか（既定はオフ。シェアをあおらない）
        static let autoSlice = "auto.still"              // 静止を検知して自動で撮る
        static let driftSlice = "auto.drift"             // 静止しなかったら立ち去り際に 1 コマ
        static let cooldown = "auto.cooldown"            // 自動スライスの最短間隔（秒）
        static let sensitivity = "auto.sensitivity"
        static let candidBias = "auto.candid"            // 隙のある顔を選びやすくする度合い
        static let saveToPhotos = "photos.autosave"
        static let quietMode = "ui.quiet"                // 撮れたときに振動しない（白く光る合図は消せない）
        static let reelThreshold = "reel.threshold"
        static let reelHistory = "reel.history"          // 書き出したリールを何本まで残すか
        static let lastReelOptions = "reel.lastOptions"  // 前回書き出したときの設定（JSON）
        static let lastReelRange = "reel.lastRange"
        static let language = "app.language"             // "system" / "ja" / "en"
        static let consentGrantedAt = "consent.autoCapture.grantedAt" // 自動撮影に同意した時刻（0 なら未同意）
        static let consentAnswered = "consent.autoCapture.answered"   // 初回の説明に答えたか（使わないを選んでも true）
        static let termsVersion = "consent.terms.version"             // 同意した利用規約の版（Terms.version）
        static let guardPlaces = "guard.places"           // 自動撮影を止める場所（JSON）
        static let guardInsideIDs = "guard.insideIDs"     // 最後に確かめたとき中にいた場所
        static let guardMode = "guard.mode"               // 場所と集中モードの組み合わせ（either / both）
        static let focusPause = "guard.focus.pause"       // 集中モードのフィルタで「自動撮影を止める」
        static let focusBlur = "guard.focus.blur"         // 集中モードのフィルタで「背景ぼかしを強制」
        static let pendingDriftNotice = "notice.pendingDrift"         // 立ち去りスライスのうち、まだ知らせていない枚数
    }

    static let defaults: [String: Any] = [
        Key.preWindow: 3.0,
        Key.postWindow: 3.0,
        // 自動撮影は、同意したうえで自分でオンにしたときだけ動く
        Key.slicing: false,
        Key.backgroundBlur: false,
        Key.wideView: false,
        Key.showShare: false,
        Key.autoSlice: true,
        Key.driftSlice: true,
        Key.cooldown: 30.0,
        Key.sensitivity: 1,
        Key.candidBias: 2,
        Key.saveToPhotos: false,
        Key.quietMode: false,
        Key.reelThreshold: 12,
        Key.reelHistory: 8,
    ]

    /// 振り幅スライダーの上限（秒）。
    static let windowLimit: Double = 5

    /// リール履歴の本数の選択肢。合計サイズの上限は ReelArchive 側で別に持つ。
    static let reelHistoryChoices = [3, 5, 8]

    /// 「次に撮るまで」の選択肢（秒）。
    static let cooldownChoices: [Double] = [5, 15, 30, 45, 60]

    static func register() {
        UserDefaults.standard.register(defaults: defaults)
        // 以前の選択肢（10 秒・5 分）が残っていたら既定値に戻す。
        if !cooldownChoices.contains(UserDefaults.standard.double(forKey: Key.cooldown)) {
            UserDefaults.standard.set(30.0, forKey: Key.cooldown)
        }
    }

    private static var ud: UserDefaults { .standard }
    static var preWindow: Double { ud.double(forKey: Key.preWindow) }
    static var postWindow: Double { ud.double(forKey: Key.postWindow) }
    static var slicing: Bool { ud.bool(forKey: Key.slicing) }
    /// 実際にスライスを集めてよいか。「スライスを集める」がオンで、かつ自動撮影に同意しているとき。
    /// いま自動で撮ってよいか（同意済み・自分でオンにしている・場所や集中モードで止めていない）。
    static var collecting: Bool { slicing && CaptureConsent.isGranted && !CaptureGuard.shared.pausesCapture }
    static var autoSlice: Bool { ud.bool(forKey: Key.autoSlice) }
    static var driftSlice: Bool { ud.bool(forKey: Key.driftSlice) }
    static var cooldown: Double { ud.double(forKey: Key.cooldown) }
    static var sensitivity: Int { ud.integer(forKey: Key.sensitivity) }
    static var candidBias: Int { ud.integer(forKey: Key.candidBias) }
    static var saveToPhotos: Bool { ud.bool(forKey: Key.saveToPhotos) }
    static var quietMode: Bool { ud.bool(forKey: Key.quietMode) }
    static var reelThreshold: Int { max(2, ud.integer(forKey: Key.reelThreshold)) }
    static var reelHistory: Int {
        let value = ud.integer(forKey: Key.reelHistory)
        return reelHistoryChoices.contains(value) ? value : 8
    }
}

/// 自動撮影への同意（App Store Review Guideline 2.5.14）。
/// 同意するまでは、映像をバッファに入れることも、スライスを残すことも、
/// ロック中の鏡で撮ったぶんを取り込むこともしない（ただの鏡として動く）。
enum CaptureConsent {
    private static var ud: UserDefaults { .standard }

    /// 同意した時刻。同意していなければ nil。
    static var grantedAt: Date? {
        let time = ud.double(forKey: Prefs.Key.consentGrantedAt)
        return time > 0 ? Date(timeIntervalSince1970: time) : nil
    }

    static var isGranted: Bool { grantedAt != nil && !needsReconsent }

    /// 同意したあとで利用規約の版が上がった。同意し直すまで自動では撮らず、説明画面をもう一度出す。
    static var needsReconsent: Bool {
        grantedAt != nil && ud.string(forKey: Prefs.Key.termsVersion) != Terms.version
    }

    /// 初回の説明画面に答えたか（「使わない」を選んだときも true）。答えるまでカメラは動かさない。
    /// 鏡を使いはじめてよいか。利用規約（いまの版）に同意していること。鏡として使うだけでも必要。
    static var isAnswered: Bool { ud.bool(forKey: Prefs.Key.consentAnswered) && isGranted }

    /// 同意する。自動撮影をオンにするかは、同意の画面で利用者が自分で選ぶ（turnOn）。
    static func grant(turnOn: Bool) {
        ud.set(Date().timeIntervalSince1970, forKey: Prefs.Key.consentGrantedAt)
        ud.set(Terms.version, forKey: Prefs.Key.termsVersion)
        ud.set(true, forKey: Prefs.Key.consentAnswered)
        ud.set(turnOn, forKey: Prefs.Key.slicing)
        syncLockedCapture()
    }

    /// 同意しない／同意を取り消す。これまでのスライスとリールは消さない。
    static func withdraw() {
        ud.set(0.0, forKey: Prefs.Key.consentGrantedAt)
        ud.set(true, forKey: Prefs.Key.consentAnswered)
        syncLockedCapture()
    }

    /// ロック中の鏡（キャプチャ拡張）は UserDefaults を読めないので、
    /// カメラ用インテントの AppContext で「自動で撮ってよいか」を渡しておく。
    /// 同意・取り消し・「スライスを集める」の切り替えのたびと、起動のたびに呼ぶ。
    static func syncLockedCapture() {
        let context = MirrorAppContext(autoCapture: Prefs.collecting,
                                       forceBlur: CaptureGuard.shared.forcesBlur,
                                       termsAgreed: CaptureConsent.isGranted)
        Task {
            try? await MirrorCaptureIntent.updateAppContext(context)
        }
    }
}
