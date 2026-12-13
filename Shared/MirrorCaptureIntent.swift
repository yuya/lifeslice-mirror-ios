import AppIntents

/// カメラコントロール／アクションボタンから鏡を開くためのインテント（カメラ用）。
/// アプリ本体・ウィジェット拡張・キャプチャ拡張の 3 ターゲットすべてに含める必要がある。
/// アプリ本体からロック中の鏡（キャプチャ拡張）へ渡す設定。拡張は UserDefaults を読めないため。
struct MirrorAppContext: Codable, Sendable {
    /// 自動で撮ってよいか（自動撮影に同意済み、かつ「スライスを集める」がオン）。
    /// 未設定（古い形式・一度もアプリで同意していない）は nil で、撮らない扱い。
    var autoCapture: Bool? = nil
    /// 場所や集中モードで背景ぼかしを強制しているか（最後にアプリで判定した結果）。
    var forceBlur: Bool? = nil
    /// 利用規約に同意しているか。同意していなければ、ロック中の鏡も映さない。
    var termsAgreed: Bool? = nil
}

struct MirrorCaptureIntent: CameraCaptureIntent {
    typealias AppContext = MirrorAppContext

    static let title: LocalizedStringResource = "Open Mirror"
    static let description = IntentDescription("Opens LifeSlice Mirror for a quick face check.")

    @MainActor
    func perform() async throws -> some IntentResult {
        // 解除中はアプリ本体が開く。そのとき鏡の画面から始める
        MirrorLaunch.request()
        return .result()
    }
}
