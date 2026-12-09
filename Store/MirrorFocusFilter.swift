import AppIntents

/// 集中モードのフォーカスフィルタ。
/// iPhone の「設定 > 集中モード >（仕事など）> フォーカスフィルタを追加 > LifeSlice Mirror」で追加すると、
/// その集中モードの間、自動撮影を止める／背景ぼかしを強制する。
/// 集中モードが終わると、システムが既定値（どちらも false）でもう一度 perform を呼ぶ。
/// 取りこぼしに備えて、鏡を開くたびに `current` も読み直している（CaptureGuard.refreshFocus）。
struct MirrorFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "LifeSlice Mirror"
    static let description = IntentDescription("Pause auto capture or force background blur while this Focus is on.")

    @Parameter(title: "Pause auto capture", default: false)
    var pauseCapture: Bool

    @Parameter(title: "Force background blur", default: false)
    var forceBlur: Bool

    var displayRepresentation: DisplayRepresentation {
        let subtitle: LocalizedStringResource
        if pauseCapture {
            subtitle = "Pause auto capture"
        } else if forceBlur {
            subtitle = "Force background blur"
        } else {
            subtitle = "No change"
        }
        return DisplayRepresentation(title: "LifeSlice Mirror", subtitle: subtitle)
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        CaptureGuard.shared.setFocus(pause: pauseCapture, blur: forceBlur)
        return .result()
    }
}
