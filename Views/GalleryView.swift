import SwiftUI
import UIKit

/// たまったスライスの一覧。ここからリール作りへ。
struct GalleryView: View {
    @EnvironmentObject private var store: SliceStore
    @EnvironmentObject private var reels: ReelArchive
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.Key.reelThreshold) private var threshold = 12

    @State private var selected: Slice?
    @State private var playing: ReelRecord?
    @State private var showStudio = false
    // 選んで捨てるモード
    @State private var selecting = false
    @State private var picked: Set<UUID> = []
    @State private var confirmDeletePicked = false
    // 写真アプリのように、指をすべらせてまとめて選ぶ
    @State private var cellFrames: [UUID: CGRect] = [:]
    @State private var dragSelect: DragSelect?

    /// 指をすべらせて選んでいる途中の状態
    private struct DragSelect {
        var active: Bool            // 横向きに動き出した＝選ぶ操作（縦なら普通のスクロールに任せる）
        let anchor: Int             // 指を置いたスライスの位置
        let adding: Bool            // 置いたスライスが未選択なら「選ぶ」、選択済みなら「外す」
        let base: Set<UUID>         // すべらせ始める前の選択
    }

    private struct Month: Identifiable {
        let id: Date
        let title: String
        let slices: [Slice]
    }

    private var months: [Month] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: store.slices) { slice -> DateComponents in
            calendar.dateComponents([.year, .month], from: slice.date)
        }
        return grouped
            .compactMap { key, value -> (Date, [Slice])? in
                guard let date = calendar.date(from: key) else { return nil }
                return (date, value.sorted { $0.date < $1.date })
            }
            // 写真アプリと同じく、古いものが上・新しいものが下
            .sorted { $0.0 < $1.0 }
            .map { entry in
                Month(id: entry.0,
                      title: entry.0.formatted(.dateTime.year().month(.wide).locale(L10n.locale)),
                      slices: entry.1)
            }
    }

    /// 一覧と同じ並び（古い順）
    private var flat: [Slice] { months.flatMap(\.slices) }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if store.slices.isEmpty {
                        emptyState
                    }

                    ForEach(months) { month in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(month.title).font(.app(.headline))
                                Text("\(month.slices.count)")
                                    .font(.app(.subheadline).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 16)

                            LazyVGrid(columns: columns, spacing: 3) {
                                ForEach(month.slices) { slice in
                                    cell(slice)
                                }
                            }
                        }
                    }

                    // 新しいものが下なので、リールまわりも親指の届く下に置く
                    if !reels.records.isEmpty {
                        reelHistory
                            .padding(.horizontal, 16)
                    }

                    reelCard
                        .padding(.horizontal, 16)
                }
                .padding(.vertical, 12)
                .coordinateSpace(.named(Self.gridSpace))
                .simultaneousGesture(selectDrag, isEnabled: selecting)
            }
            // 開いたときは、いちばん下（最新）から見せる
            .defaultScrollAnchor(.bottom)
            // 指をすべらせて選んでいる間は、一覧を動かさない
            .scrollDisabled(dragSelect?.active == true)
            // 横にスワイプすると鏡にもどる（選択中は、すべらせて選ぶ操作を優先）
            .simultaneousGesture(swipeBack, isEnabled: !selecting)
            .background(Theme.ink)
            .navigationTitle(L("スライス"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L("鏡にもどる"), systemImage: "chevron.down") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.slices.isEmpty {
                        Button(selecting ? L("完了") : L("選択")) {
                            withAnimation(.snappy(duration: 0.2)) {
                                selecting.toggle()
                                picked.removeAll()
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if selecting { selectionBar } else { backBar }
            }
            .confirmationDialog(L("%d 枚のスライスを捨てますか？", picked.count),
                                isPresented: $confirmDeletePicked, titleVisibility: .visible) {
                Button(L("%d 枚を捨てる", picked.count), role: .destructive) {
                    store.delete(picked)
                    picked.removeAll()
                    selecting = false
                }
            } message: {
                Text(L("元に戻せません。"))
            }
            .sheet(item: $selected) { slice in
                SlicePagerView(startAt: slice)
                    .environmentObject(store)
                    .tint(Theme.accent)
                    .font(.app(.body))
            }
            .navigationDestination(isPresented: $showStudio) {
                ReelStudioView()
                    .environmentObject(store)
                    .environmentObject(reels)
            }
        }
        .preferredColorScheme(.dark)
    }

    private static let gridSpace = "gallery.grid"

    /// 横スワイプ（左右どちらでも）で鏡にもどる。縦のスクロールとは向きで見分ける。
    private var swipeBack: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                if abs(dx) > 90, abs(dx) > abs(dy) * 2 { dismiss() }
            }
    }

    /// 選択モードで、指をすべらせた範囲（並び順で始点から今の位置まで）をまとめて選ぶ／外す。
    private var selectDrag: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .named(Self.gridSpace))
            .onChanged { value in
                let list = flat
                if dragSelect == nil {
                    // 動き始めの向きで決める：横なら選ぶ操作、縦ならスクロールに任せる
                    let dx = abs(value.translation.width), dy = abs(value.translation.height)
                    guard let index = sliceIndex(at: value.startLocation, in: list) else {
                        dragSelect = DragSelect(active: false, anchor: 0, adding: true, base: picked)
                        return
                    }
                    let adding = !picked.contains(list[index].id)
                    dragSelect = DragSelect(active: dx > dy, anchor: index, adding: adding, base: picked)
                }
                guard let state = dragSelect, state.active,
                      let current = sliceIndex(at: value.location, in: list) else { return }
                let range = min(state.anchor, current)...max(state.anchor, current)
                let ids = Set(list[range].map(\.id))
                let next = state.adding ? state.base.union(ids) : state.base.subtracting(ids)
                if next != picked {
                    picked = next
                    UISelectionFeedbackGenerator().selectionChanged()
                }
            }
            .onEnded { _ in dragSelect = nil }
    }

    private func sliceIndex(at point: CGPoint, in list: [Slice]) -> Int? {
        list.firstIndex { cellFrames[$0.id]?.contains(point) == true }
    }

    /// ふだんの下の帯：親指で届く「鏡にもどる」。下へスワイプしても戻る。
    private var backBar: some View {
        Button { dismiss() } label: {
            Label(L("鏡にもどる"), systemImage: "chevron.down")
                .font(.app(.subheadline, .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .background(.ultraThinMaterial)
        .simultaneousGesture(
            DragGesture(minimumDistance: 15)
                .onEnded { value in
                    if value.translation.height > 40 { dismiss() }
                }
        )
    }

    /// 選択モードの下の帯：選んだ枚数と「捨てる」。
    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text(picked.isEmpty ? L("捨てるスライスを選んでください") : L("%d 枚を選択中", picked.count))
                .font(.app(.subheadline, .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button(role: .destructive) {
                confirmDeletePicked = true
            } label: {
                Label(L("捨てる"), systemImage: "trash")
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(.red)
            .disabled(picked.isEmpty)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private func cell(_ slice: Slice) -> some View {
        let isPicked = picked.contains(slice.id)
        return Button {
            if selecting {
                if isPicked { picked.remove(slice.id) } else { picked.insert(slice.id) }
            } else {
                selected = slice
            }
        } label: {
            Color.clear
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay(SliceThumb(slice: slice, url: store.url(for: slice)))
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    Text("\(Calendar.current.component(.day, from: slice.date))")
                        .font(.app(size: 11, .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                        .padding(5)
                }
                .overlay {
                    if selecting {
                        ZStack(alignment: .topTrailing) {
                            Color.black.opacity(isPicked ? 0.35 : 0)
                            Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(isPicked ? Theme.accent : .white)
                                .background(Circle().fill(isPicked ? .white : .black.opacity(0.25)).padding(2))
                                .padding(6)
                        }
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.gridSpace)) } action: { frame in
            cellFrames[slice.id] = frame
        }
        .accessibilityAddTraits(selecting && isPicked ? .isSelected : [])
    }

    private var reelCard: some View {
        let count = store.slices.count
        let ready = count >= threshold
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(count)")
                    .font(.app(size: 44, .heavy))
                    .monospacedDigit()
                Text("slices")
                    .font(.app(.title3, .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            if ready {
                Text(L("もう十分たまってます。ぱらぱら動かしてみましょう。"))
                    .font(.app(.subheadline))
                    .foregroundStyle(.secondary)
                Button {
                    showStudio = true
                } label: {
                    Label(L("リールにする"), systemImage: "film.stack")
                        .font(.app(.headline))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            } else {
                ProgressView(value: Double(count), total: Double(max(threshold, 1)))
                    .tint(Theme.accent)
                Text(L("あと %d 枚でリールが作れます。鏡を見るたびに勝手にたまります。", threshold - count))
                    .font(.app(.subheadline))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .background(Theme.card, in: .rect(cornerRadius: 24))
    }

    /// これまでに書き出したリール（本数の上限は設定で変えられる）。
    private var reelHistory: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("これまでのリール")).font(.app(.headline))
                Text("\(reels.records.count)")
                    .font(.app(.subheadline).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(reels.records) { record in
                    Button {
                        playing = record
                    } label: {
                        ReelPoster(record: record, posterURL: reels.posterURL(for: record))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $playing) { record in
            ReelPlayerSheet(record: record)
                .environmentObject(reels)
                .tint(Theme.accent)
                .font(.app(.body))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "face.dashed")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(L("まだ 1 枚もありません"))
                .font(.app(.headline))
            Text(CaptureConsent.isGranted
                 ? L("いつもどおり鏡として使ってください。\n止まった瞬間の前後から、自動で 1 コマ撮って残します。")
                 : L("自動撮影は使っていません。\n設定の「しくみを読んで自動撮影を使う」から始められます。"))
                .font(.app(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
        .padding(.horizontal, 30)
    }
}

/// 1 枚を大きく見る。左右スワイプで前後のスライスへ。
struct SlicePagerView: View {
    @EnvironmentObject private var store: SliceStore
    /// 共有ボタンは、設定でオンにしたときだけ出す（シェアをあおらない）
    @AppStorage(Prefs.Key.showShare) private var showShare = false
    @Environment(\.dismiss) private var dismiss
    @State private var currentID: UUID
    @State private var confirmDelete = false

    init(startAt slice: Slice) {
        _currentID = State(initialValue: slice.id)
    }

    /// 一覧と同じく古い順（左へスワイプで新しいほうへ）。
    private var ordered: [Slice] { store.slices }
    private var current: Slice? { store.slices.first { $0.id == currentID } }

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $currentID) {
                ForEach(ordered) { slice in
                    SlicePage(url: store.url(for: slice))
                        .padding(.horizontal, 16)
                        .tag(slice.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .padding(.top, 20)

            if let current {
                VStack(spacing: 4) {
                    Text(current.date.formatted(.dateTime.year().month().day().weekday().hour().minute()
                        .locale(L10n.locale)))
                        .font(.app(.headline))
                    Text(current.caption)
                        .font(.app(.subheadline))
                        .foregroundStyle(.secondary)
                    if let index = ordered.firstIndex(where: { $0.id == current.id }) {
                        Text("\(index + 1) / \(ordered.count)")
                            .font(.app(.caption).monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                }

                HStack(spacing: 12) {
                    if showShare {
                        ShareLink(item: store.url(for: current)) {
                            Label(L("共有"), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                    }

                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label(L("捨てる"), systemImage: "trash")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
        .background(Theme.ink)
        .preferredColorScheme(.dark)
        .confirmationDialog(L("このスライスを捨てますか？"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L("捨てる"), role: .destructive) { deleteCurrent() }
        }
    }

    private func deleteCurrent() {
        guard let current, let index = ordered.firstIndex(where: { $0.id == current.id }) else { return }
        // 捨てたあとは隣のスライスへ。最後の 1 枚なら閉じる。
        let list = ordered
        let neighbor = index + 1 < list.count ? list[index + 1] : (index > 0 ? list[index - 1] : nil)
        store.delete(current)
        if let neighbor {
            currentID = neighbor.id
        } else {
            dismiss()
        }
    }
}

private struct SlicePage: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.clear
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 22))
            } else {
                ProgressView()
            }
        }
        .task(id: url) {
            let target = url
            image = await Task.detached { () -> UIImage? in
                guard let cg = ImageLoader.downsampled(url: target, maxPixel: 1600) else { return nil }
                return UIImage(cgImage: cg)
            }.value
        }
    }
}
