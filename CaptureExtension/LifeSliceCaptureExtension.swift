import AVKit
import Combine
import LockedCameraCapture
import QuartzCore
import SwiftUI

/// ロック中にカメラコントロール等から起動されたときの、最小限の鏡。
/// アプリ本体と同じく撮影ボタンは無く、止まった瞬間の前後から勝手に 1 コマ残す。
/// ロック中はアプリ本体の保存領域に触れないので、コマは session の一時領域に置き、
/// 次にアプリ本体を開いたとき SliceDirector が取り込む。
@main
struct LifeSliceCaptureExtension: LockedCameraCaptureExtension {
    init() { AppFont.register() }

    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { session in
            LockedMirrorView(slicer: LockedSlicer(directory: session.sessionContentURL))
        }
    }
}

/// ロック中の「いつ・どのコマを残すか」。設定はアプリ本体と共有できないので初期値で動く。
/// ただし「自動で撮ってよいか」（自動撮影に同意済みで、スライスを集めるがオン）だけは
/// カメラ用インテントの AppContext で受け取り、わかるまでは撮らない（ただの鏡）。
final class LockedSlicer: ObservableObject {
    let engine = CameraEngine()
    @Published private(set) var savedCount = 0
    /// 自動で撮っている（映像をバッファに入れている）か。「自動撮影オン」の合図用。
    @Published private(set) var autoCapture = false
    /// AppContext を読み終えたか（読み終えるまでは「自動撮影オフ」の案内も出さない）
    @Published private(set) var contextLoaded = false
    /// 利用規約に同意しているか（アプリ本体から AppContext で受け取る）。同意していなければ鏡も映さない。
    @Published private(set) var termsAgreed = false

    private let directory: URL
    private let detector = StillnessDetector()
    private let window: TimeInterval = 3
    private let cooldown: TimeInterval = 30
    private var lastAutoAt: TimeInterval = 0
    private var startedAt: TimeInterval?
    /// start のたびに増やす。古い start の AppContext 読み込みが、あとから効かないようにする。
    private var generation = 0
    private var cancellables: Set<AnyCancellable> = []

    init(directory: URL) {
        self.directory = directory
        detector.onStill = { [weak self] in self?.handleStill() }
        let detector = self.detector
        engine.motionProvider = { detector.latestRotation }
        // 一時停止などの engine の変化を画面に伝える（「自動撮影オン」の出し分けに使う）
        engine.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    func start() {
        guard startedAt == nil else { return }
        startedAt = CACurrentMediaTime()
        generation += 1
        let current = generation
        engine.buffer.keepSeconds = window * 2 + 1.5
        // 同意がわかるまではカメラを動かさない（利用規約に同意していなければ、鏡も映さない）
        engine.slicingEnabled = false
        Task { @MainActor [weak self] in
            let context = try? await MirrorCaptureIntent.appContext
            let allowed = context?.autoCapture ?? false
            guard let self, self.generation == current, self.startedAt != nil else { return }
            self.termsAgreed = context?.termsAgreed ?? false
            guard self.termsAgreed else {
                self.contextLoaded = true
                return
            }
            self.engine.start()
            // 場所や集中モードで背景ぼかしを強制しているときは、ここでもぼかして残す
            self.engine.forcedBlur = context?.forceBlur ?? false
            self.contextLoaded = true
            self.autoCapture = allowed
            self.engine.slicingEnabled = allowed
            if allowed { self.detector.start() }
        }
    }

    /// 画面を離れるとき。1 枚も残せていなければ、開いていた間のどこか 1 コマを残す。
    func stop() {
        guard let startedAt else { return }
        self.startedAt = nil
        detector.stop()
        if autoCapture, savedCount == 0, CACurrentMediaTime() - startedAt > 1.5, let frame = engine.buffer.pickAny() {
            write(frame, offset: nil)
        }
        autoCapture = false
        contextLoaded = false
        termsAgreed = false
        engine.slicingEnabled = false
        if engine.isFrozen { engine.setFrozen(false) }
        engine.buffer.clear()
        engine.stop()
    }

    private func handleStill() {
        guard autoCapture, startedAt != nil, !engine.isFrozen, engine.faceVisible, !engine.tooDark else { return }
        let now = CACurrentMediaTime()
        guard now - lastAutoAt >= cooldown else { return }
        lastAutoAt = now
        DispatchQueue.main.asyncAfter(deadline: .now() + window + 0.15) { [weak self] in
            guard let self, self.autoCapture, self.startedAt != nil,
                  let frame = self.engine.buffer.pick(from: now - self.window, to: now + self.window) else { return }
            self.write(frame, offset: frame.time - now)
        }
    }

    private func write(_ frame: SurpriseBuffer.Frame, offset: Double?) {
        // ファイル名は "<UUID>_<offset>.jpg"（offset が無いときは UUID だけ）
        var name = UUID().uuidString
        if let offset { name += "_" + String(format: "%.2f", offset) }
        let url = directory.appendingPathComponent(name + ".jpg")
        if (try? frame.jpeg.write(to: url, options: .atomic)) != nil {
            savedCount += 1
        }
    }
}

struct LockedMirrorView: View {
    @StateObject var slicer: LockedSlicer
    @Environment(\.scenePhase) private var scenePhase
    @State private var flash = false
    @State private var pulse = false

    private var engine: CameraEngine { slicer.engine }

    private var recordingBadge: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color.red)
                .frame(width: 9, height: 9)
                .opacity(pulse ? 0.35 : 1)
            Text(L("自動撮影オン"))
                .font(.app(.caption, .bold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.45), in: .capsule)
        .overlay(Capsule().strokeBorder(Color.red.opacity(0.85), lineWidth: 1))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("自動撮影オン。顔が映って手が止まると自動で撮ります"))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if slicer.termsAgreed {
                CameraPreview(engine: slicer.engine)
                    .ignoresSafeArea()
            }

            VStack {
                HStack {
                    // 撮っている間は「自動撮影オン」を出す（消せない合図。アプリ本体と同じ）
                    if slicer.autoCapture && !engine.isFrozen {
                        recordingBadge
                    } else {
                        Text("LifeSlice Mirror")
                            .font(.app(size: 15, .heavy))
                            .foregroundStyle(.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                    }
                    Spacer()
                    if slicer.savedCount > 0 {
                        Text("+\(slicer.savedCount)")
                            .font(.app(size: 13, .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color(red: 0.94, green: 0.36, blue: 0.24), in: .capsule)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                Spacer()
                if slicer.contextLoaded && !slicer.termsAgreed {
                    Text(L("iPhone のロックを解除して LifeSlice Mirror を開き、利用規約を読んで同意すると使えます。"))
                        .font(.app(.footnote, .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.12), in: .rect(cornerRadius: 14))
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                } else if slicer.contextLoaded && !slicer.autoCapture {
                    Text(L("自動撮影はオフです。アプリで自動撮影をオンにすると、ここでも撮れます。"))
                        .font(.app(.footnote, .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.5), in: .rect(cornerRadius: 14))
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                }
            }

            // 撮れた合図
            Color.white
                .opacity(flash ? 1 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        // カメラコントロール／音量ボタンは「一時停止」の切り替え
        .onCameraCaptureEvent { event in
            if event.phase == .ended { slicer.engine.setFrozen(!slicer.engine.isFrozen) }
        }
        .onChange(of: slicer.savedCount) { _, _ in
            flash = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                withAnimation(.easeOut(duration: 0.45)) { flash = false }
            }
        }
        .onAppear { slicer.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { slicer.start() } else { slicer.stop() }
        }
    }
}
