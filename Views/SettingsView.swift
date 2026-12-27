import SwiftUI
import UIKit
import SafariServices

struct SettingsView: View {
    @EnvironmentObject private var director: SliceDirector
    @EnvironmentObject private var reels: ReelArchive
    @Environment(\.dismiss) private var dismiss

    @AppStorage(Prefs.Key.preWindow) private var preWindow = 3.0
    @AppStorage(Prefs.Key.postWindow) private var postWindow = 3.0
    @AppStorage(Prefs.Key.autoSlice) private var autoSlice = true
    @AppStorage(Prefs.Key.driftSlice) private var driftSlice = true
    @AppStorage(Prefs.Key.cooldown) private var cooldown = 30.0
    @AppStorage(Prefs.Key.sensitivity) private var sensitivity = 1
    @AppStorage(Prefs.Key.candidBias) private var candidBias = 2
    @AppStorage(Prefs.Key.saveToPhotos) private var saveToPhotos = false
    @AppStorage(Prefs.Key.quietMode) private var quietMode = false
    @AppStorage(Prefs.Key.reelThreshold) private var reelThreshold = 12
    @AppStorage(Prefs.Key.reelHistory) private var reelHistory = 8
    @AppStorage(Prefs.Key.language) private var language = "system"

    @AppStorage(Prefs.Key.slicing) private var slicing = false
    /// 自動撮影に同意した時刻（0 なら未同意）
    @AppStorage(Prefs.Key.consentGrantedAt) private var consentGrantedAt = 0.0
    @State private var showConsent = false
    @ObservedObject private var captureGuard = CaptureGuard.shared
    @State private var showTerms = false
    @State private var showPrivacy = false
    @State private var confirmWithdraw = false
    @AppStorage(Prefs.Key.showShare) private var showShare = false

    private var consented: Bool { consentGrantedAt > 0 }

    @State private var photosDenied = false
    // 全削除は 2 段階で確認する（ダイアログ → 文字を打って確定）
    @State private var confirmDeleteAll = false
    @State private var typeToDeleteAll = false
    @State private var deleteWord = ""

    /// 全削除の最後に打ってもらう言葉
    private var deleteKeyword: String { L("削除") }

    private var windowSummary: String {
        if preWindow < 0.05 && postWindow < 0.05 {
            return L("振り幅ゼロ。止まった瞬間がそのまま残ります。")
        }
        return L("止まった瞬間の %.1f 秒前 〜 %.1f 秒後のどこか 1 コマが残ります。どれになるかは毎回くじ引きです。",
                 preWindow, postWindow)
    }

    private func cooldownLabel(_ seconds: Double) -> String {
        seconds >= 60 ? L("%d分", Int(seconds / 60)) : L("%d秒", Int(seconds))
    }

    var body: some View {
        NavigationStack {
            Form {
                if consented {
                Section {
                    Toggle(L("スライスを集める"), isOn: $slicing)
                        .onChange(of: slicing) { _, _ in CaptureConsent.syncLockedCapture() }
                    NavigationLink {
                        GuardSettingsView()
                    } label: {
                        HStack {
                            Text(L("撮らない場所と集中モード"))
                            Spacer()
                            if captureGuard.effect.action != nil {
                                Text(captureGuard.effect.action == .pause ? L("お休み中") : L("ぼかし強制"))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                } footer: {
                    Text(slicing
                         ? L("鏡を見ている間の不意打ちの 1 コマを、自動で撮って集めます。撮っている間は画面の左上に「自動撮影オン」が出ます。")
                         : L("オフのあいだは、ただの鏡です。映像はどこにも残しません。これまでのスライスとリールはそのまま残ります。"))
                }
                } else {
                Section {
                    Button(L("しくみを読んで自動撮影を使う")) { showConsent = true }
                } header: {
                    Text(L("自動撮影"))
                } footer: {
                    Text(L("自動撮影は使っていません。いまは、ただの鏡です。しくみを読んで同意すると、鏡を見ている間の不意打ちの 1 コマが自動でたまります。"))
                }
                }

                if slicing && consented {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L("前"))
                            Spacer()
                            Text(L("−%.1f 秒", preWindow)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        Slider(value: $preWindow, in: 0...Prefs.windowLimit, step: 0.5)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L("後"))
                            Spacer()
                            Text(L("＋%.1f 秒", postWindow)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        Slider(value: $postWindow, in: 0...Prefs.windowLimit, step: 0.5)
                    }
                } header: {
                    Text(L("不意打ちの振り幅"))
                } footer: {
                    Text(windowSummary)
                }

                Section {
                    Picker(L("隙のある顔"), selection: $candidBias) {
                        ForEach(CandidBias.allCases) { item in
                            Text(item.label).tag(item.rawValue)
                        }
                    }
                } header: {
                    Text(L("どのコマが選ばれやすいか"))
                } footer: {
                    Text(L("振り幅の中から、ブレている・目を閉じている・口が開いている・首が傾いているコマほど当たりやすくします。あくまでくじ引きなので、キメ顔が選ばれることもあります。"))
                }

                Section {
                    Toggle(L("止まったら自動で撮る"), isOn: $autoSlice)
                    if autoSlice {
                        Picker(L("止まった判定"), selection: $sensitivity) {
                            ForEach(StillnessDetector.Sensitivity.allCases) { item in
                                Text(item.label).tag(item.rawValue)
                            }
                        }
                        Picker(L("次に撮るまでの間隔"), selection: $cooldown) {
                            ForEach(Prefs.cooldownChoices, id: \.self) { seconds in
                                Text(cooldownLabel(seconds)).tag(seconds)
                            }
                        }
                    }
                    Toggle(L("止まらなくても 1 枚もらう"), isOn: $driftSlice)
                } header: {
                    Text(L("勝手にたまる仕組み"))
                } footer: {
                    Text(L("顔が映った状態で手が止まると自動で撮ります。一度も撮れないまま閉じたときは、開いていた間の映像から適当に 1 コマだけ残します。顔のあたりが暗いコマ、カメラを開いた直後のコマは残しません。残さなかった映像はその場で捨てています。"))
                }

                }

                Section {
                    Toggle(L("写真アプリにも保存"), isOn: $saveToPhotos)
                        .onChange(of: saveToPhotos) { _, on in
                            guard on else { return }
                            Task {
                                if await PhotoAlbum.requestAccess() == false {
                                    saveToPhotos = false
                                    photosDenied = true
                                }
                            }
                        }
                } header: {
                    Text(L("保存"))
                } footer: {
                    Text(L("スライスはいつもアプリの中に残ります。オンにすると、写真アプリの「%@」アルバムにも同じものを入れます。", PhotoAlbum.title))
                }

                Section {
                    Toggle(L("共有ボタンを出す"), isOn: $showShare)
                } header: {
                    Text(L("共有"))
                } footer: {
                    Text(L("オフのあいだは、スライスやリールを他のアプリへ送るボタンを出しません。写真アプリへの保存はできます。"))
                }

                Section {
                    Toggle(L("振動しない"), isOn: $quietMode)
                } header: {
                    Text(L("撮れたときの合図"))
                } footer: {
                    Text(L("撮れた瞬間は画面が一瞬白く光り、「+1」が出ます。撮っている間の「自動撮影オン」とこの合図は、オフにできません。"))
                }

                Section {
                    Stepper(L("%d 枚たまったら", reelThreshold), value: $reelThreshold, in: 4...60)
                        .onChange(of: reelThreshold) { _, _ in director.store.publishToWidget() }
                } header: {
                    Text(L("リールが作れるようになる枚数"))
                }

                Section {
                    Picker(L("残す本数"), selection: $reelHistory) {
                        ForEach(Prefs.reelHistoryChoices, id: \.self) { count in
                            Text(L("%d 本", count)).tag(count)
                        }
                    }
                    .onChange(of: reelHistory) { _, _ in reels.prune() }
                } header: {
                    Text(L("リールの履歴"))
                } footer: {
                    Text(L("書き出したリールをアプリ内に残します。本数を超えたぶんと、合計が %@ を超えたぶんは古い順に消えます。いまは %d 本・%@ です。",
                           ByteCountFormatter.string(fromByteCount: Int64(ReelArchive.byteLimit), countStyle: .file),
                           reels.records.count,
                           ByteCountFormatter.string(fromByteCount: Int64(reels.totalBytes), countStyle: .file)))
                }

                if UIApplication.shared.supportsAlternateIcons {
                Section {
                    AppIconPicker()
                } header: {
                    Text(L("ホーム画面のアイコン"))
                }
                }

                Section {
                    Button(role: .destructive) {
                        confirmDeleteAll = true
                    } label: {
                        Label(L("すべてのスライスを削除…"), systemImage: "trash")
                    }
                    .disabled(director.store.slices.isEmpty)
                } header: {
                    Text(L("データ"))
                } footer: {
                    Text(L("いまは %d 枚です。1 枚ずつ、または選んで消すときは一覧の「選択」から。写真アプリに保存したぶんは消えません。", director.store.slices.count))
                }

                if consented {
                Section {
                    Button(L("自動撮影のしくみをもう一度見る")) { showConsent = true }
                    Button(L("同意を取り消す"), role: .destructive) { confirmWithdraw = true }
                } header: {
                    Text(L("利用規約への同意"))
                } footer: {
                    Text(L("%@ に同意しました。取り消すと、もう一度同意するまで鏡も使えなくなります。これまでのスライスとリールは残ります。",
                           Date(timeIntervalSince1970: consentGrantedAt)
                               .formatted(.dateTime.year().month().day().hour().minute().locale(L10n.locale))))
                }
                }

                Section {
                    Button(L("利用規約を読む")) { showTerms = true }
                    Button(L("プライバシーポリシーを読む")) { showPrivacy = true }
                } header: {
                    Text(L("利用規約とプライバシー"))
                } footer: {
                    Text(consented
                         ? L("第 %@ 版（%@）に同意しています。", Terms.version, Terms.effective)
                         : L("第 %@ 版（%@）。自動撮影を使うときに同意をお願いしています。", Terms.version, Terms.effective))
                }

                Section {
                    Picker(L("言語"), selection: $language) {
                        Text(L("iPhone の設定に合わせる")).tag("system")
                        Text("日本語").tag("ja")
                        Text("English").tag("en")
                    }
                    Button(L("iPhone の設定アプリで変える")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                } header: {
                    Text(L("言語"))
                } footer: {
                    Text(L("ウィジェットとロック画面の表示は iPhone の設定に従います。"))
                }
            }
            .navigationTitle(L("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("閉じる")) { dismiss() }
                }
            }
            .confirmationDialog(L("%d 枚のスライスをすべて削除しますか？", director.store.slices.count),
                                isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button(L("続ける"), role: .destructive) {
                    deleteWord = ""
                    typeToDeleteAll = true
                }
            } message: {
                Text(L("元に戻せません。"))
            }
            .alert(L("本当に削除しますか？"), isPresented: $typeToDeleteAll) {
                TextField(deleteKeyword, text: $deleteWord)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(L("すべて削除"), role: .destructive) {
                    guard deleteWord.trimmingCharacters(in: .whitespaces) == deleteKeyword else { return }
                    director.store.deleteAll()
                }
                .disabled(deleteWord.trimmingCharacters(in: .whitespaces) != deleteKeyword)
                Button(L("やめる"), role: .cancel) {}
            } message: {
                Text(L("確認のため「%@」と入力してください。", deleteKeyword))
            }
            .confirmationDialog(L("利用規約への同意を取り消しますか？"), isPresented: $confirmWithdraw, titleVisibility: .visible) {
                Button(L("同意を取り消す"), role: .destructive) {
                    CaptureConsent.withdraw()
                    slicing = false
                    consentGrantedAt = 0
                    director.consentChanged()
                    // 鏡に戻ると、同意の画面が出る
                    dismiss()
                }
            } message: {
                Text(L("取り消すと、もう一度同意するまで鏡も使えなくなります。自動撮影もオフになります。これまでのスライスとリールは残ります。"))
            }
            .sheet(isPresented: $showTerms) { TermsView() }
            .sheet(isPresented: $showPrivacy) {
                SafariView(url: Terms.privacyPolicyURL)
                    .ignoresSafeArea()
            }
            .sheet(isPresented: $showConsent) {
                ConsentView(startChecked: consented, startOn: slicing) { agreed, turnOn in
                    if agreed {
                        // 同意の時刻と「スライスを集める」は grant() が書く（@AppStorage にもそのまま反映される）
                        CaptureConsent.grant(turnOn: turnOn)
                    } else if consented {
                        // 説明を見直して「使わない」を選んだら、同意を取り消す
                        CaptureConsent.withdraw()
                        consentGrantedAt = 0
                    }
                    director.consentChanged()
                    showConsent = false
                }
                .font(.app(.body))
            }
            .alert(L("写真へのアクセスが許可されていません"), isPresented: $photosDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(L("設定アプリで写真へのアクセスを許可すると使えます。"))
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// ホーム画面のアイコンを選ぶ。切り替えると iOS が確認のお知らせを出す（消せない）。
private struct AppIconPicker: View {
    private struct Option: Identifiable {
        let id: String?          // nil = 標準のアイコン
        let preview: String
        let label: String
    }
    private let options = [
        Option(id: nil, preview: "IconPreviewDefault", label: L("手鏡")),
        Option(id: "AppIconMirrorType", preview: "IconPreviewMirrorType", label: L("鏡文字")),
        Option(id: "AppIconHandSilver", preview: "IconPreviewHandSilver", label: L("手鏡・銀")),
        Option(id: "AppIconHandFrosted", preview: "IconPreviewHandFrosted", label: L("手鏡・曇り")),
    ]
    @State private var current = UIApplication.shared.alternateIconName

    var body: some View {
        HStack(spacing: 14) {
            ForEach(options) { option in
                Button {
                    guard option.id != current else { return }
                    Task {
                        try? await UIApplication.shared.setAlternateIconName(option.id)
                        current = UIApplication.shared.alternateIconName
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(option.preview)
                            .resizable()
                            .frame(width: 64, height: 64)
                            .clipShape(.rect(cornerRadius: 14, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(option.id == current ? Theme.accent : Color.secondary.opacity(0.25),
                                                  lineWidth: option.id == current ? 3 : 1)
                            }
                        Text(option.label)
                            .font(.app(.caption, option.id == current ? .bold : .regular))
                            .foregroundStyle(option.id == current ? .primary : .secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option.id == current ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}

/// Web ページをアプリの中で開く（Safari の画面をシートで出す）。
/// 中身はアプリから見えず、閲覧の情報もアプリには渡らない。
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
