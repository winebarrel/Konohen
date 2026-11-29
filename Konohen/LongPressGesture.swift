import SwiftUI
import UIKit

/// 長押しした位置を返すジェスチャー。
/// SwiftUI の長押しは位置が取れないので UIKit の UILongPressGestureRecognizer を使う。
/// 押し続けて minimumDuration が経った時点で (指を離す前に) action を呼ぶ。
struct LongPressLocationGesture: UIGestureRecognizerRepresentable {
    var minimumDuration: TimeInterval = 0.5
    let action: (CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = minimumDuration
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        guard recognizer.state == .began else { return }
        action(context.converter.localLocation)
    }
}
