import Foundation

/// アプリ本体とウィジェットで共有する置き場所。
/// App Group が未設定でもアプリ本体は動くように、取れなければ通常のコンテナへフォールバックする。
enum AppGroup {
    /// entitlements に書いた App Group の名前（group.$(LS_BUNDLE_ID)）。
    /// Info.plist に同じ式で入れてあるので、Bundle ID を Xcode で直接書き換えても entitlements とずれない。
    /// 読めなければ、従来どおり「group.<アプリ本体の Bundle ID>」。
    static let identifier: String = {
        if let fromPlist = Bundle.main.object(forInfoDictionaryKey: "LSAppGroupIdentifier") as? String,
           fromPlist.hasPrefix("group."), !fromPlist.contains("$(") {
            return fromPlist
        }
        var id = Bundle.main.bundleIdentifier ?? "app.lifeslice.mirror"
        // 拡張（.appex）の中では末尾の ".widgets" などを外して本体の ID に戻す
        if Bundle.main.bundleURL.pathExtension == "appex", let dot = id.lastIndex(of: ".") {
            id = String(id[..<dot])
        }
        return "group." + id
    }()

    static var sharedContainer: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    static var widgetDirectory: URL? {
        guard let base = sharedContainer else { return nil }
        let dir = base.appendingPathComponent("widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        BackupExclusion.apply(to: dir)
        return dir
    }

    static var widgetStateURL: URL? { widgetDirectory?.appendingPathComponent("state.json") }
    static var widgetLatestImageURL: URL? { widgetDirectory?.appendingPathComponent("latest.jpg") }
}

/// ウィジェットに渡す最小限の状態。
struct WidgetState: Codable, Equatable {
    var count: Int = 0
    var lastDate: Date? = nil
    var reelThreshold: Int = 12

    static func load() -> WidgetState {
        guard let url = AppGroup.widgetStateURL,
              let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(WidgetState.self, from: data) else {
            return WidgetState()
        }
        return state
    }

    func save() {
        guard let url = AppGroup.widgetStateURL,
              let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// リール化まであと何枚か（0 ならもう作れる）。
    var remainingToReel: Int { max(0, reelThreshold - count) }
}

/// iCloud バックアップ（と、パソコンへのバックアップ）の対象から外す。
/// 写真・リール・ウィジェット用の縮小画像は、端末の外に出さない。
enum BackupExclusion {
    static func apply(to url: URL) {
        var url = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}
