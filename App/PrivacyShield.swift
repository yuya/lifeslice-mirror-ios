import UIKit

/// アプリが前面でなくなった瞬間に画面を真っ黒で覆う。
/// アプリスイッチャー（最近使ったアプリの一覧）のサムネイルに顔が残らないようにするため。
/// ウインドウに直接かぶせるので、シートやフルスクリーン表示の上にも乗る。
enum PrivacyShield {
    private static let tag = 730_115
    private static let noteTag = 730_116
    private static var installed = false

    static func install() {
        guard !installed else { return }
        installed = true
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            PrivacyShield.set(covered: true)
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            PrivacyShield.set(covered: false)
        }
    }

    /// 幕の上にひとこと出す（立ち去りスライスを残したときの合図）。幕を外すと一緒に消える。
    /// 幕がまだ無ければ先にかける（このときアプリはもう前面ではない）。
    static func showNote(_ text: String) {
        set(covered: true)
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                guard let cover = window.viewWithTag(tag), cover.viewWithTag(noteTag) == nil else { continue }
                let label = UILabel()
                label.tag = noteTag
                label.text = "\u{25CF} " + text
                label.textColor = .white
                label.font = .systemFont(ofSize: 17, weight: .bold)
                label.textAlignment = .center
                label.numberOfLines = 0
                label.translatesAutoresizingMaskIntoConstraints = false
                cover.addSubview(label)
                NSLayoutConstraint.activate([
                    label.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
                    label.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
                    label.leadingAnchor.constraint(greaterThanOrEqualTo: cover.leadingAnchor, constant: 32),
                    label.trailingAnchor.constraint(lessThanOrEqualTo: cover.trailingAnchor, constant: -32),
                ])
            }
        }
    }

    static func set(covered: Bool) {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if covered {
                    guard window.viewWithTag(tag) == nil else { continue }
                    let cover = UIView(frame: window.bounds)
                    cover.tag = tag
                    cover.backgroundColor = .black
                    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                    window.addSubview(cover)
                } else {
                    window.viewWithTag(tag)?.removeFromSuperview()
                }
            }
        }
    }
}
