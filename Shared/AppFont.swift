import CoreText
import SwiftUI
import UIKit

/// アプリ全体の書体。Futura 系の幾何学的なサンセリフ Jost（SIL OFL。ライセンスは App/Jost-OFL.txt）。
/// ホーム画面の鏡文字アイコンと同じ書体で、画面の名前や数字、ボタンまでそろえる。
/// Jost には日本語の字がないので、日本語はシステムの書体（ヒラギノ角ゴ）で出る。
/// 文字の大きさは Dynamic Type に合わせて伸び縮みする（relativeTo）。
enum AppFont {
    static let files = ["Jost-Regular", "Jost-Medium", "Jost-SemiBold", "Jost-Bold", "Jost-ExtraBold"]

    /// 書体を登録する。Info.plist の UIAppFonts でも登録しているが、読み込みに失敗すると
    /// 丸いシステム書体に黙って戻ってしまうので、起動時にここでも確実に登録しておく。
    /// すでに登録済みのときのエラーは無視してよい。
    static func register() {
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// 太さに合う書体の名前（PostScript 名）。
    static func name(for weight: Font.Weight) -> String {
        switch weight {
        case .medium: return "Jost-Medium"
        case .semibold: return "Jost-SemiBold"
        case .bold: return "Jost-Bold"
        case .heavy, .black: return "Jost-ExtraBold"
        default: return "Jost-Regular"
        }
    }

    /// 文字の種類ごとの標準の大きさ（Dynamic Type が標準のとき）。
    static func size(of style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        default: return 17
        }
    }

    /// UIKit の部品（ナビゲーションバーの題名、分段コントロール）にも同じ書体を当てる。
    static func applyToUIKit() {
        func scaled(_ name: String, _ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont? {
            guard let font = UIFont(name: name, size: size) else { return nil }
            return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
        }
        if let title = scaled("Jost-SemiBold", 17, .headline) {
            UINavigationBar.appearance().titleTextAttributes = [.font: title]
        }
        if let large = scaled("Jost-Bold", 34, .largeTitle) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: large]
        }
        if let segment = scaled("Jost-Medium", 13, .footnote) {
            UISegmentedControl.appearance().setTitleTextAttributes([.font: segment], for: .normal)
        }
        if let selected = scaled("Jost-SemiBold", 13, .footnote) {
            UISegmentedControl.appearance().setTitleTextAttributes([.font: selected], for: .selected)
        }
    }
}

extension Font {
    /// アプリの書体で、文字の種類（.headline など）に合わせた大きさ。headline は標準で SemiBold。
    static func app(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        let resolved = weight ?? (style == .headline ? .semibold : .regular)
        return .custom(AppFont.name(for: resolved), size: AppFont.size(of: style), relativeTo: style)
    }

    /// アプリの書体で、大きさを直接決める（数字のバッジなど）。Dynamic Type には relativeTo で追従する。
    static func app(size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(AppFont.name(for: weight), size: size, relativeTo: style)
    }
}
