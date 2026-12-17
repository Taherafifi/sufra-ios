import Foundation
import UIKit

/// The receipt image of a transfer: what goes to the server with a payment request, and what comes
/// back when the manager looks at it. The web app shrinks it in a canvas to 1280 and sends a data
/// URL; this does the same so both clients send something the same size.
enum PaymentProof {

    /// 1280 on the long side at 0.72, the web app's own numbers.
    static func dataURL(_ image: UIImage, maxSide: CGFloat = 1280, quality: CGFloat = 0.72) -> String? {
        let w = image.size.width, h = image.size.height
        guard w > 0, h > 0 else { return nil }
        let scale = min(1, maxSide / Swift.max(w, h))
        var target = image
        if scale < 1 {
            let size = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
            let renderer = UIGraphicsImageRenderer(size: size)
            target = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        }
        guard let data = target.jpegData(compressionQuality: quality) else { return nil }
        return "data:image/jpeg;base64," + data.base64EncodedString()
    }

    /// The image inside a data URL, or nil when it is not one.
    static func image(_ dataURL: String) -> UIImage? {
        guard dataURL.hasPrefix("data:image/"),
              let comma = dataURL.firstIndex(of: ","),
              let data = Data(base64Encoded: String(dataURL[dataURL.index(after: comma)...]))
        else { return nil }
        return UIImage(data: data)
    }
}
