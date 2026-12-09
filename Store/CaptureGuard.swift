import Combine
import CoreLocation
import Foundation

/// 登録した場所や集中モードの間にすること。
enum GuardAction: String, Codable, CaseIterable, Identifiable {
    /// 自動撮影を止める（ただの鏡になる）
    case pause
    /// 背景ぼかしを強制する（ぼかせなかったコマは残さない）
    case blur

    var id: String { rawValue }
    var label: String { self == .pause ? L("自動撮影オフ") : L("背景ぼかしを強制") }
    /// 強いほう（止める＞ぼかす）
    static func strongest(_ a: GuardAction?, _ b: GuardAction?) -> GuardAction? {
        if a == .pause || b == .pause { return .pause }
        if a == .blur || b == .blur { return .blur }
        return nil
    }
}

/// 職場など、自動撮影を止める（またはぼかしを強制する）場所。円で登録する。
struct GuardPlace: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    var radius: Double = 200
    var action: GuardAction = .pause

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }

    static let radiusChoices: [Double] = [100, 200, 500, 1000]
}

/// 場所と集中モードを、どう組み合わせて発動させるか。
enum GuardMode: String, CaseIterable, Identifiable {
    /// どちらか一方でも発動
    case either
    /// 登録した場所にいて、かつ集中モードのときだけ発動
    case both

    var id: String { rawValue }
    var label: String { self == .either ? L("どちらかで発動") : L("両方そろったときだけ発動") }
}

/// 撮ってはいけない場所・時間に、自動撮影を止める（または背景ぼかしを強制する）係。
/// - 場所：登録した円の中にいる間。位置は鏡を開いている間だけ確かめ、端末の外へは出さず、記録もしない。
///   判定は控えめ側に倒す（位置の誤差の分だけ円を広く見る。位置がまだわからない間や、位置情報が使えないときは止める）。
/// - 集中モード：フォーカスフィルタ（MirrorFocusFilter）で選んだ集中モードの間。
/// - 両方に当てはまれば、強いほう（止める＞ぼかす）。
/// - ロック中の鏡（キャプチャ拡張）は位置を読めないので、最後にアプリで判定した結果を AppContext で渡す。
final class CaptureGuard: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = CaptureGuard()

    struct Effect: Equatable {
        /// nil なら制限なし
        var action: GuardAction?
        /// 合図に出す理由（場所の名前、「集中モード」など）
        var reason = ""
        static let none = Effect()
    }

    @Published private(set) var places: [GuardPlace] = []
    @Published private(set) var effect = Effect.none
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    /// いま中にいる登録場所（いなければ空）
    @Published private(set) var insidePlaceIDs: Set<UUID> = []
    /// 集中モードのフォーカスフィルタで選ばれていること
    @Published private(set) var focusPause = false
    @Published private(set) var focusBlur = false
    /// 登録した場所の判定に使える位置が、まだ来ていない
    @Published private(set) var locating = false

    var mode: GuardMode {
        get { GuardMode(rawValue: defaults.string(forKey: Prefs.Key.guardMode) ?? "") ?? .either }
        set {
            defaults.set(newValue.rawValue, forKey: Prefs.Key.guardMode)
            objectWillChange.send()
            recompute()
        }
    }

    var pausesCapture: Bool { effect.action == .pause }
    var forcesBlur: Bool { effect.action == .blur }
    var locationUsable: Bool { authorization == .authorizedWhenInUse || authorization == .authorizedAlways }

    private let defaults = UserDefaults.standard
    private let manager = CLLocationManager()
    private var watching = false
    private var lastLocation: CLLocation?
    private var oneShot: [(CLLocation?) -> Void] = []

    private override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 25
        if let data = defaults.data(forKey: Prefs.Key.guardPlaces),
           let saved = try? JSONDecoder().decode([GuardPlace].self, from: data) {
            places = saved
        }
        focusPause = defaults.bool(forKey: Prefs.Key.focusPause)
        focusBlur = defaults.bool(forKey: Prefs.Key.focusBlur)
        // 最後に確かめた場所の判定を引き継ぐ（ロック中の鏡へ渡す値のため）
        insidePlaceIDs = Set((defaults.stringArray(forKey: Prefs.Key.guardInsideIDs) ?? []).compactMap(UUID.init))
        // ここで同期すると shared の初期化中に shared を読むことになるので、合図は送らない
        recompute(sync: false)
    }

    // MARK: 場所の登録

    func save(_ place: GuardPlace) {
        if let index = places.firstIndex(where: { $0.id == place.id }) {
            places[index] = place
        } else {
            places.append(place)
        }
        persistPlaces()
    }

    func remove(_ place: GuardPlace) {
        places.removeAll { $0.id == place.id }
        persistPlaces()
    }

    private func persistPlaces() {
        if let data = try? JSONEncoder().encode(places) {
            defaults.set(data, forKey: Prefs.Key.guardPlaces)
        }
        if watching { updateWatching() }
        evaluate(lastLocation ?? manager.location)
    }

    func requestAuthorization() {
        if authorization == .notDetermined { manager.requestWhenInUseAuthorization() }
    }

    /// 今いる場所を 1 回だけ知る（場所の登録用）。
    func locateOnce(_ completion: @escaping (CLLocation?) -> Void) {
        if let recent = manager.location, -recent.timestamp.timeIntervalSinceNow < 30 {
            completion(recent)
            return
        }
        oneShot.append(completion)
        if locationUsable {
            manager.requestLocation()
        } else {
            requestAuthorization()
            if authorization != .notDetermined {
                // 許可されていない
                oneShot.removeAll()
                completion(nil)
            }
        }
    }

    // MARK: 集中モード

    /// フォーカスフィルタから呼ばれる（集中モードが変わるたび。終わったときは両方 false で呼ばれる）。
    func setFocus(pause: Bool, blur: Bool) {
        defaults.set(pause, forKey: Prefs.Key.focusPause)
        defaults.set(blur, forKey: Prefs.Key.focusBlur)
        focusPause = pause
        focusBlur = blur
        recompute()
    }

    /// 取りこぼしに備えて、いまの集中モードのフィルタを読み直す。
    func refreshFocus() {
        Task { @MainActor in
            guard let current = try? await MirrorFocusFilter.current else { return }
            self.setFocus(pause: current.pauseCapture, blur: current.forceBlur)
        }
    }

    // MARK: 見張る（鏡を開いている間だけ）

    func setWatching(_ on: Bool) {
        watching = on
        if on { refreshFocus() }
        updateWatching()
    }

    private func updateWatching() {
        if watching && !places.isEmpty && locationUsable {
            // 少し前の位置があれば、それで先に判定しておく（位置が来るまで待たせない）
            if let recent = manager.location, -recent.timestamp.timeIntervalSinceNow < 600 {
                evaluate(recent)
            } else {
                locating = true
                recompute()
            }
            manager.startUpdatingLocation()
        } else {
            manager.stopUpdatingLocation()
            if locating {
                locating = false
                recompute()
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        // 許可を待っていた「今いる場所」の問い合わせを、許可が出たらやり直す
        if !oneShot.isEmpty {
            if locationUsable {
                manager.requestLocation()
            } else if authorization != .notDetermined {
                let callbacks = oneShot
                oneShot.removeAll()
                callbacks.forEach { $0(nil) }
            }
        }
        updateWatching()
        recompute()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let callbacks = oneShot
        oneShot.removeAll()
        callbacks.forEach { $0(location) }
        evaluate(location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let callbacks = oneShot
        oneShot.removeAll()
        callbacks.forEach { $0(nil) }
    }

    /// 円の中にいるかを判定する。位置の誤差の分だけ円を広く見る（迷ったら「中にいる」）。
    private func evaluate(_ location: CLLocation?) {
        if let location {
            lastLocation = location
            locating = false
            let slack = max(0, min(location.horizontalAccuracy, 1000))
            insidePlaceIDs = Set(places
                .filter { location.distance(from: $0.location) - slack <= $0.radius }
                .map(\.id))
            defaults.set(insidePlaceIDs.map(\.uuidString), forKey: Prefs.Key.guardInsideIDs)
        }
        recompute()
    }

    // MARK: 判定

    private func recompute(sync: Bool = true) {
        // 場所の側
        var placeAction: GuardAction?
        var placeReason = ""
        if !places.isEmpty {
            if !locationUsable {
                placeAction = .pause
                placeReason = L("位置情報が使えません")
            } else if locating {
                placeAction = .pause
                placeReason = L("場所を確認中")
            } else {
                let inside = places.filter { insidePlaceIDs.contains($0.id) }
                for place in inside {
                    placeAction = GuardAction.strongest(placeAction, place.action)
                }
                placeReason = inside.first(where: { $0.action == placeAction })?.name ?? ""
            }
        }
        // 集中モードの側
        let focusAction: GuardAction? = focusPause ? .pause : (focusBlur ? .blur : nil)

        var next = Effect.none
        switch mode {
        case .either:
            next.action = GuardAction.strongest(placeAction, focusAction)
        case .both:
            // 場所の登録がないときは、集中モードだけで判断する
            if places.isEmpty {
                next.action = focusAction
            } else if placeAction != nil && focusAction != nil {
                next.action = GuardAction.strongest(placeAction, focusAction)
            }
        }
        if next.action != nil {
            next.reason = (next.action == placeAction && !placeReason.isEmpty) ? placeReason : L("集中モード")
        }
        if next != effect {
            effect = next
            if sync { CaptureConsent.syncLockedCapture() }
        }
    }
}
