import SwiftUI

/// 自動撮影のしくみを説明して、同意をもらう画面（App Store Review Guideline 2.5.14）。
/// 初回起動時は鏡より先に出す（答えるまでカメラは動かさない）。設定からもう一度開くこともできる。
/// 同意しなければ自動撮影はせず、ただの鏡として使える。
struct ConsentView: View {
    /// 同意したら true、使わないなら false で呼ぶ。
    let onAnswer: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("LifeSlice Mirror は自動で写真を撮ります"))
                            .font(.title2.bold())
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L("使いはじめる前に、しくみを確認してください。"))
                            .font(.subheadline)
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
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 24)
            }

            VStack(spacing: 10) {
                Button {
                    onAnswer(true)
                } label: {
                    Text(L("同意して自動撮影を使う"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    onAnswer(false)
                } label: {
                    Text(L("自動撮影は使わない（鏡としてだけ使う）"))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.bordered)

                Text(L("あとから設定でいつでも変えられます。"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 26)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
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
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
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
                .font(.caption.weight(.bold))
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
