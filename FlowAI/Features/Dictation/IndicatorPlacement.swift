import Foundation

/// Where the indicator goes: the user's chosen spot, kept on a screen that exists.
enum IndicatorPlacement {
    static let key = "dictationIndicatorOrigin"

    /// `screens` are visible frames, the main one first. The origin is the bottom-left corner.
    static func frame(anchor: CGPoint?, size: CGSize, screens: [CGRect]) -> CGRect {
        guard let main = screens.first else { return CGRect(origin: anchor ?? .zero, size: size) }
        let wanted = CGRect(
            origin: anchor ?? CGPoint(x: main.midX - size.width / 2, y: main.minY + 24),
            size: size
        )
        func overlap(_ screen: CGRect) -> CGFloat {
            let shared = screen.intersection(wanted)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        let best = screens.max { overlap($0) < overlap($1) }!
        // The saved display is gone: start again at the default spot.
        if overlap(best) == 0, anchor != nil {
            return frame(anchor: nil, size: size, screens: screens)
        }
        return CGRect(
            x: min(max(wanted.minX, best.minX), best.maxX - size.width),
            y: min(max(wanted.minY, best.minY), best.maxY - size.height),
            width: size.width,
            height: size.height
        )
    }

    static func load(from defaults: UserDefaults) -> CGPoint? {
        guard let values = defaults.array(forKey: key) as? [Double], values.count == 2 else { return nil }
        return CGPoint(x: values[0], y: values[1])
    }

    static func save(_ point: CGPoint, to defaults: UserDefaults) {
        defaults.set([Double(point.x), Double(point.y)], forKey: key)
    }
}
