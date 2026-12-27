import SwiftUI

/// 自動撮影のしくみを説明して、同意をもらう画面（App Store Review Guideline 2.5.14）。
/// 初回起動時は鏡より先に出す（答えるまでカメラは動かさない）。設定からもう一度開くこともできる。
/// 同意しなければ自動撮影はせず、ただの鏡として使える。同意しても、自分でオンにするまでは撮らない。
struct ConsentView: View {
    /// 設定から見直すときは、いまの状態（同意済みか・オンか）から始める。
    var startChecked = false
    var startOn = false
    /// 利用規約に同意したか、自動撮影を自分でオンにしたか、の 2 つで呼ぶ。
    /// 同意しても、オンにしなければ自動撮影は動かない。
    let onAnswer: (_ agreed: Bool, _ turnOn: Bool) -> Void
    @State private var termsChecked = false
    @State private var turnOn = false
    /// 利用規約の全文を最後まで読んだか。読むまでは同意のチェックを入れられない（＝はじめられない）。
    @State private var termsRead = false
    @State private var showTerms = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("LifeSlice Mirror の自動撮影について"))
                            .font(.app(.title2, .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L("自動撮影は、あなたが自分でオンにしたときだけ動きます。オンにする前に、しくみを確認してください。"))
                            .font(.app(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 36)

                    point(symbol: "camera.viewfinder",
                          title: L("鏡を見ている間、直近の数秒の映像を手元に置きます"),
                          detail: L("選ぶためにメモリに置いているだけで、残さなかった映像はすぐ捨てます。動画ファイルは作りません。"))
                    point(symbol: "hand.raised.fill",
                          title: L("顔が映って手が止まると、自動で 1 枚撮ります"),
                          detail: L("止まった瞬間の前後から 1 コマを選んで保存します。撮影ボタンはありません。ブレた顔や目をつむった顔が選ばれやすくなっています。"))
                    point(symbol: "rectangle.portrait.and.arrow.right",
                          title: L("1 枚も撮れないままアプリを離れるときも、1 枚残します"),
                          detail: L("開いていた間の映像から 1 コマです。ロック画面やカメラコントロールから開いた鏡でも、同じように撮ります。"))
                    point(symbol: "record.circle",
                          title: L("撮っている間は、いつも合図を出します"),
                          detail: L("画面の左上に赤い「自動撮影オン」が出ます。撮れた瞬間は画面が白く光り、離れるときの 1 枚は次に開いたときにお知らせします。この合図は設定でも消せません。"),
                          tint: .red)
                    point(symbol: "iphone",
                          title: L("写真はこの iPhone の中に残ります"),
                          detail: L("このアプリが写真をどこかへ送ることはありません。写真アプリにも保存するのは、設定でオンにしたときだけです。自動撮影はいつでも設定でやめられ、撮った写真は 1 枚ずつでもまとめてでも消せます。"))
                    point(symbol: "exclamationmark.triangle.fill",
                          title: L("写ったもの・共有したものの責任は、使う人にあります"),
                          detail: L("自動撮影は、あなたが意図しない瞬間を撮ります。職場の画面や書類、他の人など、人に見せてはいけないものが写ることがあります。写真を保存・共有するかはあなたが決めることで、開発者は関与しません。その結果（勤務先や第三者とのトラブルを含む）はあなたの責任になります。撮影が禁止されている場所や職場では、自動撮影をオフにしてください。設定の「撮らない場所と集中モード」で、職場にいる間や仕事の集中モードの間は自動で止められます。"),
                          tint: .yellow)
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 24)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Button {
                        if termsRead {
                            termsChecked.toggle()
                            if !termsChecked { turnOn = false }
                        } else {
                            // まだ読んでいなければ、チェックの代わりに全文を開く
                            showTerms = true
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: termsChecked ? "checkmark.square.fill" : "square")
                                .font(.title3)
                                .foregroundStyle(termsChecked ? Theme.accent : .secondary)
                                .opacity(termsRead ? 1 : 0.45)
                            Text(L("利用規約を読み、内容に同意します"))
                                .font(.app(.subheadline, .semibold))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(termsChecked ? .isSelected : [])
                    Spacer(minLength: 0)
                    Button(termsRead ? L("全文を読む") : L("全文を読む（必須）")) { showTerms = true }
                        .font(.app(.subheadline))
                        .foregroundStyle(Theme.accent)
                }

                // 自動撮影は、同意したうえで自分でオンにしたときだけ動く（最初はオフ）
                Toggle(isOn: $turnOn) {
                    Text(L("自動撮影をオンにする"))
                        .font(.app(.subheadline, .semibold))
                }
                .tint(.red)
                .disabled(!termsChecked)

                Text(!termsRead
                     ? L("はじめるには、利用規約を最後まで読んでから、同意にチェックを入れてください。鏡として使うときも同じです。")
                     : !termsChecked
                     ? L("同意にチェックを入れると、はじめられます。")
                     : L("オフのままでも、鏡アプリとして使えます。あとから左上の「自動撮影オフ」をタップするか、設定でオンにできます。"))
                    .font(.app(.footnote))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    onAnswer(true, turnOn)
                } label: {
                    Text(termsChecked && turnOn ? L("自動撮影をオンにしてはじめる") : L("鏡としてはじめる"))
                        .font(.app(.headline))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(termsChecked && turnOn ? Color.red : Theme.accent)
                .disabled(!termsChecked)
                .padding(.top, 2)
            }
            .padding(.horizontal, 26)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showTerms) {
            TermsView { termsRead = true }
        }
        .onAppear {
            termsRead = startChecked
            termsChecked = startChecked
            turnOn = startChecked && startOn
        }
    }

    private func point(symbol: String, title: String, detail: String, tint: Color = Theme.accent) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.app(.headline))
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.app(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// 「自動撮影お休み中」の合図。オンにしているが、場所や集中モードで止めている間に出す。
struct GuardBadge: View {
    let reason: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "pause.circle.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.orange)
            Text(L("自動撮影お休み中・%@", reason))
                .font(.app(.caption, .bold))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.45), in: .capsule)
        .overlay(Capsule().strokeBorder(Color.orange.opacity(0.7), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("自動撮影お休み中。%@のため、自動では撮りません", reason))
    }
}

/// 「自動撮影オン」の合図。映像をバッファに入れている間はずっと出す（設定では消せない）。
/// 鏡の画面ではタップでオン／オフを切り替えられる。オフのときは灰色の「自動撮影オフ」になる。
struct RecordingBadge: View {
    var isOn = true
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(isOn ? Color.red : Color.gray)
                .frame(width: 9, height: 9)
                .opacity(isOn && pulse ? 0.35 : 1)
            Text(isOn ? L("自動撮影オン") : L("自動撮影オフ"))
                .font(.app(.caption, .bold))
                .foregroundStyle(.white.opacity(isOn ? 1 : 0.75))
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.45), in: .capsule)
        .overlay(Capsule().strokeBorder(isOn ? Color.red.opacity(0.85) : Color.white.opacity(0.3), lineWidth: 1))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isOn ? L("自動撮影オン。顔が映って手が止まると自動で撮ります")
                                 : L("自動撮影オフ。ただの鏡として使っています"))
    }
}

// MARK: - 利用規約

/// 自動撮影の利用規約。文面を変えたら version を上げる（上げると、同意済みの人にもう一度同意をお願いする）。
/// 同じ文面を AppStore/terms.md にも置いている（Web ページと App Store Connect の EULA 用）。
/// 消費者契約法 8 条に合わせて、開発者の責任を「全部なくす」条項は置かない。
/// 軽い過失の場合だけ上限を設け、そのことを条文で明記している（8 条 3 項）。
enum Terms {
    static let version = "1"
    /// 公開しているプライバシーポリシーのページ（App Store Connect に入れる URL と同じ）。
    static let privacyPolicyURL = URL(string: "https://yuya.github.io/lifeslice-mirror/privacy/")!

    struct Article: Identifiable {
        let title: String
        let items: [String]
        var id: String { title }
    }

    static var effective: String { L10n.code == "ja" ? "2026年12月10日" : "December 10, 2026" }
    static var articles: [Article] { L10n.code == "ja" ? ja : en }

    static let ja: [Article] = [
        Article(title: "第1条（この規約について）", items: [
            "1. この規約は、LifeSlice Mirror（以下「本アプリ」）の提供者として App Store に表示される者（以下「開発者」）と、本アプリを使う方（以下「利用者」）との間で、本アプリ、特にその自動撮影機能の利用条件を定めるものです。",
            "2. この規約は、App Store を通じて本アプリを入手したときに適用される使用許諾契約に加えて適用されます。両者の内容が異なる場合、自動撮影機能とそれによって撮影された画像の扱いについては、この規約が優先します。",
            "3. 本アプリは、利用者がこの規約を最後まで読み、同意した場合に限り使えます（自動撮影を使わず鏡として使う場合を含みます）。利用者は、同意の画面でチェックを入れてはじめるボタンを押すことにより、この規約の内容に同意し、これを本アプリの利用に関する契約の内容とすることに合意します。",
            "4. 利用者が未成年の場合は、親権者などの法定代理人の同意を得たうえで同意してください。",
        ]),
        Article(title: "第2条（自動撮影のしくみ）", items: [
            "1. 自動撮影機能は、利用者がこの規約に同意したうえで、自らオンにした場合に限り動作します。オンにしている間は、利用者が撮影の操作をしなくても、自動で画像を保存します。たとえば、インカメラに顔が映って端末の動きが止まったとき、および1枚も撮れないまま本アプリを離れるときに撮影します。ロック画面やカメラコントロールから本アプリを開いたときも同様です。どの瞬間が撮られるかを利用者があらかじめ選ぶことはできず、利用者の意図しない瞬間が撮られることが、この機能の本来の性質です。",
            "2. 画像には、利用者の顔だけでなく、背景や周りにあるもの（他の人、住まいの中、パソコンやスマートフォンの画面、書類、その他、人に見せるべきでない情報を含みます）が写ることがあります。",
            "3. 撮影された画像は利用者の端末に保存されます。本アプリが画像を開発者その他の第三者に送信することはなく、開発者は、利用者が撮影した画像を見ること、取得すること、管理することができません。本アプリ内の画像は、iCloud バックアップおよびパソコンへのバックアップの対象外としています。ただし、利用者が写真アプリに保存した画像は、利用者の設定により iCloud 写真などの機能で利用者のアカウントに保存されることがあります。",
            "4. 自動撮影をしている間は、画面に「自動撮影オン」の表示が出ます。利用者は、自動撮影をいつでも画面上の表示または設定で止めることができ、撮った画像をいつでも削除できます。",
            "5. 本アプリには、利用者が登録した場所にいる間や、利用者が選んだ集中モードの間に、自動撮影を止め、または背景ぼかしを強制する機能があります。この機能のために、位置情報を鏡を開いている間だけ端末の中で使い、記録も送信もしません。この機能は利用者の設定と、端末が得る位置情報の精度に依存するため、開発者はあらゆる場合に確実に作動することを約束するものではありません。",
        ]),
        Article(title: "第3条（利用者の責任）", items: [
            "1. 自動撮影を使うかどうか、いつ・どこで使うか、撮影の範囲に何が映るかは、利用者が自ら判断し、管理するものとします。",
            "2. 撮影された画像を、書き出し、送信、SNS などへの投稿その他の方法で他人が見られる状態にすること、写真アプリに保存すること（自動で保存する設定をオンにすることを含みます）、ホーム画面のウィジェットに表示させること（以下あわせて「共有等」）は、すべて利用者自身の判断と操作によって行われる、利用者の行為です。共有等をするかどうかを決めること、共有等の前に画像に何が写っているかを確かめることは、利用者の責任とします。",
            "3. 利用者は、本アプリの利用と共有等にあたり、他人の肖像権・プライバシー・著作権その他の権利を侵害しないこと、勤務先や取引先の秘密情報や個人情報を漏らさないこと、勤務先の就業規則や秘密保持の約束、撮影を禁止・制限している場所の決まりその他の法令や約束を守ることについて、自ら責任を負います。撮影が禁止または制限されている場所（職場を含みます）では、自動撮影をオフにするか、第2条5項の機能を設定してください。",
            "4. 共有等その他の利用者の行為によって、利用者と第三者（勤務先、取引先、写り込んだ人などを含みます）との間に紛争が生じたときは、利用者が自らの責任と費用で解決するものとします。",
        ]),
        Article(title: "第4条（禁止事項）", items: [
            "利用者は、次のことをしてはいけません。",
            "(1) 他人を、その人の同意なく撮影する目的で本アプリを使うこと（隠し撮りや、他人の端末で本アプリを無断で動かすことを含みます）",
            "(2) 法令もしくは公序良俗に反する目的、または利用者が負っている秘密保持義務に反する目的で本アプリを使うこと",
            "(3) 第三者の権利を侵害する目的で本アプリを使うこと",
        ]),
        Article(title: "第5条（開発者の責任）", items: [
            "1. 開発者は、自動撮影機能が利用者の望む瞬間を撮ること、または望まない瞬間を撮らないことを約束するものではありません（第2条1項のとおり、意図しない瞬間を撮ることがこの機能の性質です）。",
            "2. 共有等は利用者の行為であり、開発者は共有等に関与しません。",
            "3. 開発者の責めに帰すべき事由（債務不履行または不法行為）によって利用者に損害が生じた場合、開発者はその損害を賠償します。ただし、開発者の軽過失による場合（開発者の故意または重大な過失による場合、および人の生命または身体に損害が生じた場合を除きます）に限り、開発者が賠償するのは現実に生じた直接かつ通常の損害とし、その額は1万円を上限とします。",
        ]),
        Article(title: "第6条（利用者による賠償）", items: [
            "利用者の責めに帰すべき事由による規約違反または第三者の権利の侵害によって、開発者が第三者から請求を受け、または損害を受けたときは、利用者は、これと相当因果関係のある範囲で、開発者に生じた損害（相当な範囲の弁護士費用を含みます）を賠償するものとします。この場合、利用者と開発者は、紛争の解決に互いに協力します。",
        ]),
        Article(title: "第7条（同意の記録）", items: [
            "利用者が同意した日時と、同意した規約の版は、利用者の端末に記録されます。この記録は開発者に送信されません。",
        ]),
        Article(title: "第8条（規約の変更）", items: [
            "1. 開発者は、変更が利用者の一般の利益に適合する場合、または変更が契約の目的に反せず、変更の必要性、変更後の内容の相当性その他の事情に照らして合理的なものである場合に、民法第548条の4の定めに従い、この規約を変更することがあります。",
            "2. 変更するときは、変更の効力が生じる日と変更後の内容を、効力が生じる日より前に本アプリ内または Web ページで知らせます。利用者に重要な影響がある変更をしたときは、本アプリ内であらためて同意をお願いし、同意するまで自動撮影は動きません。",
        ]),
        Article(title: "第9条（一部が無効な場合）", items: [
            "この規約のある条項またはその一部が、消費者契約法その他の法令により無効または取り消されるものとされた場合でも、この規約の残りの部分は引き続き効力を持ちます。",
        ]),
        Article(title: "第10条（準拠法・裁判所）", items: [
            "1. この規約は日本法に従って解釈されます。",
            "2. 本アプリに関して開発者と利用者との間で紛争が生じたときは、開発者の住所地を管轄する地方裁判所または簡易裁判所を第一審の専属的合意管轄裁判所とします。",
            "3. 日本国外に住む利用者に対して、住んでいる国または地域の法律が、合意によっても排除できない権利を認めている場合は、この規約はその権利を妨げません。",
        ]),
        Article(title: "第11条（お問い合わせ）", items: [
            "この規約と本アプリについてのお問い合わせは、App Store の本アプリのページに表示されるサポート窓口で受け付けます。",
        ]),
    ]

    static let en: [Article] = [
        Article(title: "1. About these terms", items: [
            "1.1 These terms set out the conditions for using LifeSlice Mirror (\"the app\"), and in particular its auto capture feature, between the person shown on the App Store as the provider of the app (\"the developer\") and you, the person using it.",
            "1.2 These terms apply in addition to the license agreement that applies when you obtain the app through the App Store. Where the two differ, these terms prevail with respect to auto capture and the images it captures.",
            "1.3 You may use the app only if you read these terms to the end and agree to them, including when you use it only as a mirror without auto capture. By checking the box and tapping the start button on the consent screen, you agree to these terms and agree that they form the contract for your use of the app.",
            "1.4 If you are a minor, get the consent of a parent or legal guardian before you agree.",
        ]),
        Article(title: "2. How auto capture works", items: [
            "2.1 Auto capture runs only if you agree to these terms and turn it on yourself. While it is on, it saves images automatically, without you pressing any button. For example, it captures when your face is in view of the front camera and the device stops moving, and when you leave the app without any image having been captured. The same applies when you open the app from the Lock Screen or with Camera Control. You cannot choose in advance which moment is captured. Capturing moments you did not intend is the nature of this feature.",
            "2.2 Images may show not only your face but also your surroundings, including other people, the inside of your home, computer or phone screens, documents, and any other information that should not be shown to others.",
            "2.3 Images are stored on your device. The app never sends them to the developer or anyone else, and the developer cannot see, obtain or manage any image you capture. Images inside the app are excluded from iCloud Backup and computer backups. However, images you save to Photos may be stored in your account by features such as iCloud Photos, depending on your settings.",
            "2.4 While auto capture is running, the screen shows an \"Auto capture on\" badge. You can stop auto capture at any time from the screen or in Settings, and you can delete captured images at any time.",
            "2.5 The app can pause auto capture or force background blur while you are at places you register or while a Focus you choose is on. For this, the app uses location only on the device and only while the mirror is open, and never records or sends it. Because this feature depends on your settings and on the accuracy of the location the device obtains, the developer does not promise that it will work in every case.",
        ]),
        Article(title: "3. Your responsibilities", items: [
            "3.1 You decide and control whether to use auto capture, when and where you use it, and what is within the camera's view.",
            "3.2 Making images visible to others by exporting, sending, posting to social media or any other means, saving them to Photos (including turning on automatic saving), and showing them in a Home Screen widget (together, \"sharing\") are always your own acts, carried out by your own decision and operation. Deciding whether to share, and checking what an image shows before you share it, is your responsibility.",
            "3.3 You are responsible for making sure that your use of the app and your sharing do not infringe anyone's portrait, privacy, copyright or other rights, do not disclose confidential or personal information of your employer or business partners, and comply with your employer's rules, any confidentiality obligations, the rules of places where photography is prohibited or restricted, and all other laws and agreements. In places where photography is prohibited or restricted, including your workplace, turn auto capture off or set up the feature described in 2.5.",
            "3.4 If a dispute arises between you and a third party (including your employer, business partners or people who appear in an image) because of your sharing or other actions, you will resolve it at your own responsibility and expense.",
        ]),
        Article(title: "4. Prohibited use", items: [
            "You must not:",
            "(1) use the app to photograph anyone without their consent (including covert photography or running the app on another person's device without permission);",
            "(2) use the app for any purpose that breaks the law or public order, or breaches a confidentiality obligation you owe;",
            "(3) use the app to infringe the rights of any third party.",
        ]),
        Article(title: "5. The developer's liability", items: [
            "5.1 The developer does not promise that auto capture will capture the moments you want, or that it will not capture moments you do not want (as stated in 2.1, capturing unintended moments is the nature of this feature).",
            "5.2 Sharing is your act, and the developer takes no part in it.",
            "5.3 If you suffer loss for which the developer is responsible (whether in contract or in tort), the developer will compensate you for it. However, only where the loss is caused by the developer's ordinary negligence (that is, excluding loss caused by the developer's intent or gross negligence and excluding death or personal injury), compensation is limited to direct and ordinary loss actually incurred, up to 10,000 Japanese yen.",
        ]),
        Article(title: "6. Your liability to the developer", items: [
            "If, because you through your fault breached these terms or infringed a third party's rights, the developer receives a claim from a third party or suffers loss, you will compensate the developer for the loss reasonably caused by it, including reasonable attorney's fees. In that case, you and the developer will cooperate with each other to resolve the dispute.",
        ]),
        Article(title: "7. Record of consent", items: [
            "The date and time you agreed and the version of the terms you agreed to are recorded on your device. This record is not sent to the developer.",
        ]),
        Article(title: "8. Changes to these terms", items: [
            "8.1 The developer may change these terms in accordance with Article 548-4 of the Civil Code of Japan, where the change is in the general interest of users, or where it does not conflict with the purpose of the contract and is reasonable in light of the need for the change, the appropriateness of the new terms and other circumstances.",
            "8.2 Before a change takes effect, the developer will announce the effective date and the new terms in the app or on a web page. For a change that significantly affects you, the app will ask for your consent again, and auto capture will not run until you agree.",
        ]),
        Article(title: "9. Severability", items: [
            "If any provision of these terms, or any part of it, is held invalid or voidable under the Consumer Contract Act or any other law, the rest of these terms remains in effect.",
        ]),
        Article(title: "10. Governing law and courts", items: [
            "10.1 These terms are governed by the laws of Japan.",
            "10.2 Any dispute between you and the developer about the app shall be subject to the exclusive jurisdiction, in the first instance, of the district court or summary court that has jurisdiction over the developer's address.",
            "10.3 If you live outside Japan and the law of your country or region gives you rights that cannot be waived by agreement, nothing in these terms limits those rights.",
        ]),
        Article(title: "11. Contact", items: [
            "Questions about these terms or the app can be sent through the support contact shown on the app's App Store page.",
        ]),
    ]
}

/// 利用規約の全文。同意画面と設定から開く。
struct TermsView: View {
    @Environment(\.dismiss) private var dismiss
    /// 同意の画面から開いたとき：最後までスクロールしたら呼ぶ（読み終えるまで同意できない）
    var onReadToEnd: (() -> Void)? = nil
    @State private var reachedEnd = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(L("制定日 %@（第 %@ 版）", Terms.effective, Terms.version))
                        .font(.app(.footnote))
                        .foregroundStyle(.secondary)
                    ForEach(Terms.articles) { article in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(article.title)
                                .font(.app(.headline))
                            ForEach(article.items, id: \.self) { item in
                                Text(item)
                                    .font(.app(.subheadline))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .textSelection(.enabled)
            }
            // 最後まで見えたら「読んだ」とする（短い画面で全部見えているときも含む）
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.visibleRect.maxY >= geometry.contentSize.height - 24
            } action: { _, atEnd in
                guard atEnd, !reachedEnd else { return }
                reachedEnd = true
                onReadToEnd?()
            }
            .safeAreaInset(edge: .bottom) {
                if onReadToEnd != nil {
                    Group {
                        if reachedEnd {
                            Button {
                                dismiss()
                            } label: {
                                Text(L("読みました"))
                                    .font(.app(.headline))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            Label(L("最後までスクロールしてください"), systemImage: "arrow.down")
                                .font(.app(.subheadline, .semibold))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(.bar)
                }
            }
            .navigationTitle(L("利用規約"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("閉じる")) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
