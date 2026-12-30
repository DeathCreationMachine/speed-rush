import SwiftUI

/// In-app language: follows the iPhone by default, with a System / English / Arabic override in Settings.
enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case system, english, arabic
    var id: String { rawValue }
}

enum Lang {
    nonisolated(unsafe) static var current: AppLanguage = .system
    nonisolated(unsafe) private static var table: [String: String] = {
        guard let p = Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "ar"),
              let d = NSDictionary(contentsOfFile: p) as? [String: String] else { return [:] }
        return d
    }()
    static var isArabic: Bool {
        switch current {
        case .arabic: return true
        case .english: return false
        case .system: return (Locale.preferredLanguages.first ?? "en").hasPrefix("ar")
        }
    }
    static var locale: Locale { Locale(identifier: isArabic ? "ar" : "en") }
    static var direction: LayoutDirection { isArabic ? .rightToLeft : .leftToRight }
    static func t(_ key: String, _ english: String) -> String { isArabic ? (table[key] ?? english) : english }
}

/// L("key", "English text", args...) - Arabic comes from ar.lproj/Localizable.strings.
func L(_ key: String, _ english: String, _ args: CVarArg...) -> String {
    let s = Lang.t(key, english)
    return args.isEmpty ? s : String(format: s, locale: Lang.locale, arguments: args)
}

enum Fmt {
    static func int(_ n: Int) -> String {
        let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = Lang.locale
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }
    static func metres(_ m: Double) -> String {
        m >= 1000 ? String(format: "%.2f km", locale: Lang.locale, m / 1000) : "\(int(Int(m))) m"
    }
    static func compact(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.1fM", locale: Locale(identifier: "en_US_POSIX"), Double(n) / 1_000_000) }
        if n >= 10_000 { return String(format: "%.1fK", locale: Locale(identifier: "en_US_POSIX"), Double(n) / 1000) }
        return int(n)
    }
}
