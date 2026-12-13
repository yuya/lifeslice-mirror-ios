import AVKit
import SwiftUI
import UIKit

/// メイン画面。まず鏡であること。撮影ボタンは置かない（スライスは勝手にたまる）。
struct MirrorView: View {
    @EnvironmentObject private var director: SliceDirector
    @EnvironmentObject private var engine: CameraEngine
    @EnvironmentObject private var store: SliceStore
    @EnvironmentObject private var reels: ReelArchive

    /// オンのときは振動だけ止める。白く光る合図と「+1」、「自動撮影オン」は消せない（2.5.14）。
    @AppStorage(Prefs.Key.quietMode) private var quietMode = false
    @AppStorage(Prefs.Key.consentAnswered) private var consentAnswered = false
    /// 同意した利用規約の版。版が上がったら説明画面をもう一度出す。
    @AppStorage(Prefs.Key.termsVersion) private var termsVersion = ""
    @AppStorage(Prefs.Key.consentGrantedAt) private var consentGrantedAt: Double = 0
    @AppStorage(Prefs.Key.backgroundBlur) private var backgroundBlur = false
    @AppStorage(Prefs.Key.wideView) private var wideView = false
    @AppStorage(Prefs.Key.slicing) private var slicing = false
    @Environment(\.scenePhase) private var scenePhase

    private enum Tool { case zoom, brightness }

    @State private var tool: Tool?
    @State private var chromeHidden = false
    @State private var lightOn = false
    @State private var flash = false
    @State private var pinchBase: CGFloat?
    // 一時停止中の拡大（止めた 1 枚を指で拡大・移動する）
    @State private var stillScale: CGFloat = 1
    @State private var stillOffset: CGSize = .zero
    @State private var stillDragBase: CGSize?
    @State private var showGallery = false
    @State private var showSettings = false
    @State private var plusOne = false
    /// 上の帯のすぐ下に出すひとこと（左右の切り替え、場所や集中モードの説明）
    private struct Toast: Equatable {
        let text: String
        let symbol: String
    }
    @State private var toast: Toast?
    /// 同意していない人が「自動撮影オフ」をタップしたときに、しくみと同意の画面を出す
    @State private var showConsentSheet = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            preview

            if engine.authorization == .denied || engine.authorization == .restricted {
                notice(title: L("カメラが使えません"),
                       message: L("鏡になるにはカメラへのアクセスが必要です。"),
                       button: L("設定をひらく")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } else if !engine.hasCamera {
                notice(title: L("インカメラが見つかりません"),
                       message: L("シミュレータでは鏡は映りません。実機で試してください。"),
                       button: nil, action: {})
            }

            if !chromeHidden {
                VStack(spacing: 0) {
                    topBar
                    Spacer()
                    bottomTray
                }
                .transition(.opacity)
            }

            // 撮影中の合図とお知らせ。上の帯を隠していても必ず出す。
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    if showsRecordingBadge || showsOffBadge || showsGuardBadge {
                        // タップで自動撮影のオン／オフを切り替える
                        Button {
                            badgeTapped()
                        } label: {
                            Group {
                                if showsGuardBadge {
                                    GuardBadge(reason: director.captureGuard.effect.reason)
                                } else {
                                    RecordingBadge(isOn: showsRecordingBadge)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(showsRecordingBadge ? L("タップで自動撮影をオフにします")
                                           : showsGuardBadge ? L("タップで理由を表示します")
                                           : L("タップで自動撮影をオンにします"))
                        .transition(.opacity)
                    }
                    Spacer(minLength: 0)
                }
                .frame(height: 48)
                if let notice = director.notice {
                    noticeBanner(notice)
                        .frame(maxWidth: .infinity)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .animation(.easeOut(duration: 0.25), value: showsRecordingBadge)
            .animation(.easeOut(duration: 0.25), value: showsOffBadge)
            .animation(.easeOut(duration: 0.25), value: showsGuardBadge)
            .animation(.spring(duration: 0.35), value: director.notice)

            // 撮れた合図。Photo Booth のように一瞬だけ画面を白くする。
            Color.white
                .opacity(flash ? 1 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .statusBarHidden(chromeHidden)
        .persistentSystemOverlays(chromeHidden ? .hidden : .automatic)
        // カメラコントロール／音量ボタンは「一時停止」の切り替え（撮影ではない）
        .onCameraCaptureEvent { event in
            if event.phase == .ended { togglePause() }
        }
        // 撮れた合図（白く光る＋「+1」）。設定では消せない。振動だけは「撮れたときに振動しない」で止められる。
        .onChange(of: director.savedTick) { _, _ in
            flash = true
            Task {
                try? await Task.sleep(nanoseconds: 70_000_000)
                withAnimation(.easeOut(duration: 0.45)) { flash = false }
            }
            withAnimation(.spring(duration: 0.35)) { plusOne = true }
            Task {
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                withAnimation(.easeOut(duration: 0.4)) { plusOne = false }
            }
        }
        // 撮れた合図の振動。軽い impact だと気づけないほど弱いので、はっきりした「成功」の振動にする
        .onChange(of: director.savedTick) { _, _ in
            guard !quietMode else { return }
            let haptic = UINotificationFeedbackGenerator()
            haptic.prepare()
            haptic.notificationOccurred(.success)
        }
        .onChange(of: lightOn) { _, on in ScreenLight.set(on: on) }
        .onAppear {
            engine.backgroundBlur = backgroundBlur
            engine.wideView = wideView
        }
        .onChange(of: backgroundBlur) { _, on in engine.backgroundBlur = on }
        .sheet(isPresented: $showConsentSheet) {
            ConsentView(startChecked: CaptureConsent.isGranted) { _, turnOn in
                CaptureConsent.grant(turnOn: turnOn)
                director.consentChanged()
                director.setCollecting(turnOn)
                showConsentSheet = false
            }
            .font(.app(.body))
        }
        .onChange(of: wideView) { _, on in engine.wideView = on }
        // 鏡から始める合図：開いている一覧・リール・設定を閉じ、ツールのパネルも畳む
        .onChange(of: director.returnToMirrorTick) { _, _ in
            showGallery = false
            showSettings = false
            tool = nil
        }
        // アプリを離れている間は画面の明るさを元に戻し、戻ってきたら点け直す
        .onChange(of: scenePhase) { _, phase in ScreenLight.set(on: lightOn && phase == .active) }
        .onDisappear { ScreenLight.set(on: false) }
        // 初回：しくみを説明し、利用規約を最後まで読んで同意してもらう。鏡として使うだけでも同意が要る。
        // 同意するまでカメラは動かさない（SliceDirector.reconcile）。規約の版が上がったときも、もう一度出す。
        .fullScreenCover(isPresented: Binding(get: {
            !consentAnswered || consentGrantedAt <= 0 || termsVersion != Terms.version
        }, set: { _ in })) {
            ConsentView { _, turnOn in
                CaptureConsent.grant(turnOn: turnOn)
                consentAnswered = true
                director.consentChanged()
            }
            .interactiveDismissDisabled()
            .font(.app(.body))
        }
        // お知らせは数秒で消す
        .task(id: director.notice?.id) {
            guard director.notice != nil else { return }
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { director.dismissNotice() }
        }
        .fullScreenCover(isPresented: $showGallery, onDismiss: { director.setMirrorVisible(true) }) {
            GalleryView()
                .environmentObject(director)
                .environmentObject(store)
                .environmentObject(reels)
                .environment(\.returnToMirror, { showGallery = false })
                .tint(Theme.accent)
                .font(.app(.body))
        }
        .sheet(isPresented: $showSettings, onDismiss: { director.setMirrorVisible(true) }) {
            SettingsView()
                .environmentObject(director)
                .environmentObject(reels)
                .tint(Theme.accent)
                .font(.app(.body))
        }
    }

    // MARK: 鏡

    private var preview: some View {
        GeometryReader { geo in
            ZStack {
                // 4:3 のときの上下の余白：映像を引き伸ばしてぼかしたもの
                if wideView {
                    BackdropPreview(engine: engine)
                }

                // 止めている間は、止まったプレビューごと拡大・移動して見る
                ZStack {
                    CameraPreview(engine: engine, wide: wideView)
                        // プレビューは標準で鏡像。「相手から」は左右を戻す。
                        .scaleEffect(x: engine.mode == .trueView ? -1 : 1, y: 1)

                    // 背景ぼかし中は、加工した映像を上に重ねる（左右はもう合わせてある）
                    if backgroundBlur || engine.forcedBlur {
                        BlurredPreview(engine: engine, wide: wideView)
                            .scaleEffect(x: engine.isFrozen && stillFlipped ? -1 : 1, y: 1)
                    }
                }
                .scaleEffect(engine.isFrozen ? stillScale : 1)
                .offset(engine.isFrozen ? stillOffset : .zero)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
            .contentShape(Rectangle())
            // ワンタップで一時停止／再開（ツールのパネルが出ているときは、まずパネルを閉じる）
            .onTapGesture {
                if tool != nil {
                    withAnimation(.easeInOut(duration: 0.2)) { tool = nil }
                } else {
                    togglePause()
                }
            }
            .gesture(
                MagnifyGesture()
                    .onChanged { value in
                        if engine.isFrozen {
                            let base = pinchBase ?? stillScale
                            pinchBase = base
                            stillScale = min(max(1, base * value.magnification), 6)
                            stillOffset = clamped(stillOffset, in: geo.size)
                        } else {
                            let base = pinchBase ?? engine.zoom
                            pinchBase = base
                            engine.setZoom(base * value.magnification)
                        }
                    }
                    .onEnded { _ in pinchBase = nil }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        guard engine.isFrozen, stillScale > 1.01 else { return }
                        let base = stillDragBase ?? stillOffset
                        stillDragBase = base
                        stillOffset = clamped(CGSize(width: base.width + value.translation.width,
                                                     height: base.height + value.translation.height), in: geo.size)
                    }
                    .onEnded { _ in stillDragBase = nil }
            )
        }
        .ignoresSafeArea()
    }

    private var zoomLabel: String? {
        let value = engine.isFrozen ? stillScale * engine.zoom : engine.zoom
        return value > 1.04 ? String(format: "%.1f×", value) : nil
    }

    /// 止めた 1 枚を撮ったあとで左右を切り替えたら、絵のほうも反転させる
    private var stillFlipped: Bool {
        (engine.mode == .trueView) != engine.frozenWasTrueView
    }

    /// 拡大した絵の端が画面の内側に入りこまないよう、移動量を抑える
    private func clamped(_ offset: CGSize, in size: CGSize) -> CGSize {
        let maxX = (stillScale - 1) * size.width / 2
        let maxY = (stillScale - 1) * size.height / 2
        return CGSize(width: min(max(offset.width, -maxX), maxX),
                      height: min(max(offset.height, -maxY), maxY))
    }

    private func togglePause() {
        let freeze = !engine.isFrozen
        engine.setFrozen(freeze)
        if !freeze {
            stillScale = 1
            stillOffset = .zero
        }
    }

    private func notice(title: String, message: String, button: String?, action: @escaping () -> Void) -> some View {
        VStack(spacing: 12) {
            Text(title).font(.app(.title3, .bold))
            Text(message)
                .font(.app(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let button {
                Button(button, action: action)
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
            }
        }
        .padding(28)
        .glassPanel()
        .padding(32)
    }

    // MARK: 上

    /// 「自動撮影オン」を出すか。映像をバッファに入れている間（＝自動で撮りうる間）はずっと出す。
    private var showsRecordingBadge: Bool {
        director.isCollecting && !engine.isFrozen && engine.authorization == .authorized && engine.hasCamera
    }

    /// 「自動撮影オフ」を出すか。オフにしているとき、または同意していないとき（タップでオンにできるように）。
    private var showsOffBadge: Bool {
        (!CaptureConsent.isGranted || !slicing) && !engine.isFrozen
            && engine.authorization == .authorized && engine.hasCamera
    }

    /// 「自動撮影お休み中」を出すか。オンにしているが、場所や集中モードで止めているとき。
    private var showsGuardBadge: Bool {
        CaptureConsent.isGranted && slicing && director.captureGuard.pausesCapture && !engine.isFrozen
            && engine.authorization == .authorized && engine.hasCamera
    }

    private func badgeTapped() {
        if showsRecordingBadge {
            director.setCollecting(false)
            UISelectionFeedbackGenerator().selectionChanged()
        } else if showsGuardBadge {
            let reason = director.captureGuard.effect.reason
            showToast(L("%@のため、自動撮影を止めています。設定の「撮らない場所と集中モード」で変えられます。", reason),
                      symbol: "location.slash.fill", seconds: 3.5)
        } else if CaptureConsent.isGranted {
            director.setCollecting(true)
            UISelectionFeedbackGenerator().selectionChanged()
        } else {
            // 自動撮影は、しくみを読んで同意し、自分でオンにしたときだけ動く
            showConsentSheet = true
        }
    }

    private func showToast(_ text: String, symbol: String, seconds: Double = 1.3) {
        let next = Toast(text: text, symbol: symbol)
        withAnimation(.easeOut(duration: 0.15)) { toast = next }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            // その間に別のひとことを出していたら、新しいほうを消さない
            if toast == next {
                withAnimation(.easeOut(duration: 0.3)) { toast = nil }
            }
        }
    }

    private var topBar: some View {
        HStack {
            // 撮影中は同じ場所に「自動撮影オン」が出るので、名前は隠す
            Text("LifeSlice Mirror")
                // 鏡文字アイコンと同じ書体（Jost ExtraBold）
                .font(.app(size: 17, .heavy, relativeTo: .subheadline))
                .foregroundStyle(.white.opacity(0.9))
                .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                .opacity(showsRecordingBadge || showsOffBadge || showsGuardBadge ? 0 : 1)
                .accessibilityHidden(showsRecordingBadge || showsOffBadge || showsGuardBadge)
            Spacer()
            ToolButton(symbol: "aspectratio", text: "4:3", isOn: wideView) {
                wideView.toggle()
            }
            .accessibilityLabel(wideView ? L("4:3（引き）：オン") : L("4:3（引き）：オフ"))
            ToolButton(symbol: backgroundBlur || engine.forcedBlur ? "person.and.background.dotted" : "person.and.background.striped.horizontal",
                       isOn: backgroundBlur || engine.forcedBlur) {
                if engine.forcedBlur {
                    // 場所や集中モードで強制している間は、オフにできない
                    showToast(L("%@のため、背景ぼかしを強制しています", director.captureGuard.effect.reason),
                              symbol: "lock.fill", seconds: 2.5)
                } else {
                    backgroundBlur.toggle()
                }
            }
            .accessibilityLabel(engine.forcedBlur ? L("背景ぼかし：強制中")
                                : backgroundBlur ? L("背景ぼかし：オン") : L("背景ぼかし：オフ"))
            ToolButton(symbol: "gearshape.fill") {
                director.setMirrorVisible(false)
                showSettings = true
            }
        }
        .overlay(alignment: .top) {
            // 状態のひとこと（一時停止中／左右を切り替えた直後）。ボタンと重ならないよう、上の帯のすぐ下に出す
            if engine.isFrozen {
                statusCapsule(L("とめています"), symbol: "pause.fill")
            } else if let toast {
                statusCapsule(toast.text, symbol: toast.symbol)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
    }

    /// 立ち去りスライスや、ロック中の鏡で撮ったぶんのお知らせ。タップで一覧へ。
    private func noticeBanner(_ notice: SliceDirector.Notice) -> some View {
        Button {
            director.dismissNotice()
            director.setMirrorVisible(false)
            showGallery = true
        } label: {
            Label(notice.text, systemImage: "camera.fill")
                .font(.app(.subheadline, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .glassCapsule()
        }
        .buttonStyle(.plain)
        .accessibilityHint(L("スライス一覧をひらきます"))
    }

    private func statusCapsule(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.app(.caption, .bold))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: 320)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(.white)
            // ボタン（ガラス）と見分けがつくよう、黒い半透明にする
            .background(Color.black.opacity(0.55), in: .capsule)
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5))
            .offset(y: 60)
            .allowsHitTesting(false)
    }

    // MARK: 下

    private var bottomTray: some View {
        VStack(spacing: 12) {
            if let tool {
                toolPanel(tool)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: 8) {
                galleryButton
                Spacer(minLength: 0)
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        ToolButton(symbol: "plus.magnifyingglass",
                                   text: zoomLabel,
                                   isOn: tool == .zoom) { toggle(.zoom) }
                        ToolButton(symbol: "sun.max.fill",
                                   isOn: tool == .brightness || abs(engine.exposureBias) > 0.05) { toggle(.brightness) }
                        ToolButton(symbol: lightOn ? "lightbulb.fill" : "lightbulb", isOn: lightOn) { lightOn.toggle() }
                        ToolButton(symbol: engine.isFrozen ? "play.fill" : "pause.fill", isOn: engine.isFrozen) {
                            togglePause()
                        }
                        ToolButton(symbol: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill",
                                   isOn: engine.mode == .trueView) { flipMode() }
                            .accessibilityLabel(L("左右の切り替え、いまは%@", engine.mode.label))
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 14)
    }

    private func toggle(_ next: Tool) {
        withAnimation(.snappy(duration: 0.25)) {
            tool = (tool == next) ? nil : next
        }
    }

    private func flipMode() {
        engine.mode = engine.mode == .mirror ? .trueView : .mirror
        showToast(engine.mode.label, symbol: "arrow.left.and.right")
    }

    @ViewBuilder
    private func toolPanel(_ tool: Tool) -> some View {
        HStack(spacing: 12) {
            switch tool {
            case .zoom:
                Image(systemName: "minus.magnifyingglass")
                if engine.isFrozen {
                    // 止めている間は、止めた 1 枚の拡大率
                    Slider(value: Binding(get: { stillScale }, set: { stillScale = $0; stillOffset = .zero }),
                           in: 1...6)
                    Image(systemName: "plus.magnifyingglass")
                    resetButton(isDefault: stillScale < 1.01) { stillScale = 1; stillOffset = .zero }
                } else {
                    Slider(value: Binding(get: { engine.zoom }, set: { engine.setZoom($0) }),
                           in: 1...max(1.01, engine.maxZoom))
                    Image(systemName: "plus.magnifyingglass")
                    resetButton(isDefault: engine.zoom < 1.01) { engine.setZoom(1) }
                }
            case .brightness:
                Image(systemName: "sun.min.fill")
                Slider(value: Binding(get: { Double(engine.exposureBias) },
                                      set: { engine.setExposureBias(Float($0)) }),
                       in: -2...2)
                Image(systemName: "sun.max.fill")
                resetButton(isDefault: abs(engine.exposureBias) < 0.01) { engine.setExposureBias(0) }
            }
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .frame(height: 54)
        .glassPanel(cornerRadius: 27)
        .padding(.horizontal, 16)
    }

    /// スライダーを初期値に戻すボタン。すでに初期値のときは薄く表示する。
    private func resetButton(isDefault: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(isDefault ? .white.opacity(0.35) : Theme.accent)
                .frame(width: 40, height: 40)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isDefault)
        .accessibilityLabel(L("初期値に戻す"))
    }

    private var galleryButton: some View {
        Button {
            director.setMirrorVisible(false)
            showGallery = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let latest = store.latest {
                        SliceThumb(slice: latest, url: store.url(for: latest), maxPixel: 200)
                    } else {
                        ZStack {
                            Theme.card
                            Image(systemName: "square.stack")
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(.rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.8), lineWidth: 1.5))
                .padding(6)

                if plusOne {
                    Text("+1")
                        .font(.app(size: 13, .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Theme.accent, in: .capsule)
                        .offset(x: 8, y: -8)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("スライス一覧、%d 枚", store.slices.count))
    }
}
