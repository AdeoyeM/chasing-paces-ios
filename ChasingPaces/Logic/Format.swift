import Foundation

enum Format {
    /// Pace as m:ss, truncating fractional seconds.
    static func pace(_ totalSeconds: Double) -> String {
        guard totalSeconds.isFinite, totalSeconds >= 0 else { return "--:--" }
        let whole = Int(totalSeconds)
        return "\(whole / 60):" + twoDigits(whole % 60)
    }

    static func duration(_ totalSeconds: Double) -> String {
        guard totalSeconds.isFinite else { return "--:--" }
        let whole = Int(abs(totalSeconds).rounded())
        let h = whole / 3600, m = (whole % 3600) / 60, s = whole % 60
        return h > 0 ? "\(h):\(twoDigits(m)):\(twoDigits(s))" : "\(m):\(twoDigits(s))"
    }

    static func distance(_ value: Double) -> String {
        var text = String(format: "%.2f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
