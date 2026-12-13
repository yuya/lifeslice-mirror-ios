import CoreLocation
import MapKit
import SwiftUI

/// 設定 >「撮らない場所と集中モード」。
/// 職場などの場所を登録し、そこにいる間や、選んだ集中モードの間に、自動撮影を止める／背景ぼかしを強制する。
struct GuardSettingsView: View {
    @ObservedObject private var captureGuard = CaptureGuard.shared
    @State private var editing: GuardPlace?
    @State private var mode = CaptureGuard.shared.mode

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: statusSymbol)
                        .font(.app(.title3))
                        .foregroundStyle(statusColor)
                        .frame(width: 28)
                    Text(statusText)
                        .font(.app(.subheadline))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text(L("いまの状態"))
            }

            Section {
                ForEach(captureGuard.places) { place in
                    Button {
                        editing = place
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(place.name).foregroundStyle(.primary)
                                Text(L("半径 %d m・%@", Int(place.radius), place.action.label))
                                    .font(.app(.footnote))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if captureGuard.insidePlaceIDs.contains(place.id) {
                                Text(L("いまここ"))
                                    .font(.app(.caption, .bold))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    offsets.map { captureGuard.places[$0] }.forEach(captureGuard.remove)
                }
                Button {
                    captureGuard.requestAuthorization()
                    editing = GuardPlace(name: L("職場"), latitude: 0, longitude: 0)
                } label: {
                    Label(L("場所を追加"), systemImage: "plus")
                }
            } header: {
                Text(L("場所"))
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if !captureGuard.places.isEmpty && !captureGuard.locationUsable {
                        Text(L("位置情報が許可されていないため、場所を登録している間は自動撮影を止めています。設定アプリで位置情報を「使用中のみ」にしてください。"))
                            .foregroundStyle(.orange)
                    }
                    Text(L("位置情報は、登録した場所にいるかを確かめるためだけに、鏡を開いている間だけこの iPhone の中で使います。記録も送信もしません。位置の誤差がある分は広めに「いる」と判断します。ロック画面から開いた鏡では、最後にアプリで確かめた結果を使います。"))
                }
            }

            Section {
                HStack {
                    Text(L("いまの集中モード"))
                    Spacer()
                    Text(focusStatus).foregroundStyle(.secondary)
                }
            } header: {
                Text(L("集中モード"))
            } footer: {
                Text(L("iPhone の「設定」>「集中モード」で、仕事などの集中モードを選び、「フォーカスフィルタを追加」から「LifeSlice Mirror」を選ぶと、その集中モードの間「自動撮影を止める」か「背景ぼかしを強制」できます。決まった時間帯に止めたいときは、集中モードのスケジュールを使ってください。"))
            }

            Section {
                Picker(L("発動のしかた"), selection: $mode) {
                    ForEach(GuardMode.allCases) { Text($0.label).tag($0) }
                }
                .onChange(of: mode) { _, next in captureGuard.mode = next }
            } header: {
                Text(L("場所と集中モードの組み合わせ"))
            } footer: {
                Text(mode == .either
                     ? L("登録した場所にいる間と、選んだ集中モードの間の、どちらでも発動します。両方に当てはまるときは、強いほう（自動撮影オフ）が優先されます。")
                     : L("登録した場所にいて、かつ選んだ集中モードがオンのときだけ発動します。場所を登録していないときは、集中モードだけで発動します。"))
            }
        }
        .navigationTitle(L("撮らない場所と集中モード"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { place in
            PlaceEditor(place: place, isNew: !captureGuard.places.contains { $0.id == place.id })
        }
        .onAppear { captureGuard.refreshFocus() }
    }

    private var focusStatus: String {
        if captureGuard.focusPause { return L("自動撮影オフ") }
        if captureGuard.focusBlur { return L("背景ぼかしを強制") }
        return L("発動していません")
    }

    private var statusText: String {
        switch captureGuard.effect.action {
        case .pause?: return L("%@のため、自動撮影を止めています。", captureGuard.effect.reason)
        case .blur?: return L("%@のため、背景ぼかしを強制しています。", captureGuard.effect.reason)
        case nil: return L("制限はかかっていません。")
        }
    }

    private var statusSymbol: String {
        switch captureGuard.effect.action {
        case .pause?: return "pause.circle.fill"
        case .blur?: return "person.and.background.dotted"
        case nil: return "checkmark.circle"
        }
    }

    private var statusColor: Color { captureGuard.effect.action == nil ? .secondary : .orange }
}

/// 場所を 1 つ登録・編集する。地図をタップした位置が中心になる。
private struct PlaceEditor: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var captureGuard = CaptureGuard.shared
    @State private var place: GuardPlace
    @State private var position: MapCameraPosition
    @State private var hasCenter: Bool
    @State private var locatingNow = false
    @State private var confirmDelete = false
    let isNew: Bool

    init(place: GuardPlace, isNew: Bool) {
        self.isNew = isNew
        _place = State(initialValue: place)
        let has = !(place.latitude == 0 && place.longitude == 0)
        _hasCenter = State(initialValue: has)
        _position = State(initialValue: has
            ? .region(MKCoordinateRegion(center: place.coordinate, latitudinalMeters: place.radius * 5,
                                         longitudinalMeters: place.radius * 5))
            : .userLocation(fallback: .automatic))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("名前（例：職場）"), text: $place.name)
                }

                Section {
                    MapReader { proxy in
                        Map(position: $position) {
                            UserAnnotation()
                            if hasCenter {
                                MapCircle(center: place.coordinate, radius: place.radius)
                                    .foregroundStyle(.orange.opacity(0.22))
                                    .stroke(.orange, lineWidth: 2)
                                Marker(place.name, coordinate: place.coordinate)
                                    .tint(.orange)
                            }
                        }
                        .onTapGesture { point in
                            guard let coordinate = proxy.convert(point, from: .local) else { return }
                            place.latitude = coordinate.latitude
                            place.longitude = coordinate.longitude
                            hasCenter = true
                        }
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())

                    Button {
                        useCurrentLocation()
                    } label: {
                        Label(locatingNow ? L("いまいる場所を確認中…") : L("いまいる場所にする"),
                              systemImage: "location.fill")
                    }
                    .disabled(locatingNow)
                } footer: {
                    Text(L("地図をタップした位置が中心になります。"))
                }

                Section {
                    Picker(L("範囲"), selection: $place.radius) {
                        ForEach(GuardPlace.radiusChoices, id: \.self) { radius in
                            Text(radius >= 1000 ? L("半径 %d km", Int(radius / 1000)) : L("半径 %d m", Int(radius)))
                                .tag(radius)
                        }
                    }
                    Picker(L("ここにいる間"), selection: $place.action) {
                        ForEach(GuardAction.allCases) { Text($0.label).tag($0) }
                    }
                } footer: {
                    Text(place.action == .pause
                         ? L("ここにいる間は自動で撮りません。ただの鏡として使えます。")
                         : L("ここにいる間は、人物以外をぼかした絵だけを残します。ぼかせなかったコマは残しません。"))
                }

                if !isNew {
                    Section {
                        Button(L("この場所を削除"), role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? L("場所を追加") : L("場所を編集"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("やめる")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("保存")) {
                        if place.name.trimmingCharacters(in: .whitespaces).isEmpty { place.name = L("職場") }
                        captureGuard.save(place)
                        captureGuard.requestAuthorization()
                        dismiss()
                    }
                    .disabled(!hasCenter)
                }
            }
            .confirmationDialog(L("この場所を削除しますか？"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("削除"), role: .destructive) {
                    captureGuard.remove(place)
                    dismiss()
                }
            }
            .onAppear {
                if !hasCenter { useCurrentLocation() }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func useCurrentLocation() {
        locatingNow = true
        captureGuard.locateOnce { location in
            locatingNow = false
            guard let location else { return }
            place.latitude = location.coordinate.latitude
            place.longitude = location.coordinate.longitude
            hasCenter = true
            position = .region(MKCoordinateRegion(center: location.coordinate,
                                                  latitudinalMeters: place.radius * 5,
                                                  longitudinalMeters: place.radius * 5))
        }
    }
}
