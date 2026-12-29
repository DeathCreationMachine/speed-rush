import UIKit

@MainActor
enum Haptics {
    static var enabled = true
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static func prepare() { light.prepare(); medium.prepare(); heavy.prepare(); rigid.prepare(); notify.prepare() }
    static func tap() { guard enabled else { return }; light.impactOccurred(intensity: 0.6) }
    static func lane() { guard enabled else { return }; light.impactOccurred(intensity: 0.8) }
    static func coin() { guard enabled else { return }; rigid.impactOccurred(intensity: 0.35) }
    static func nearMiss(_ combo: Int) { guard enabled else { return }; medium.impactOccurred(intensity: min(1, 0.55 + CGFloat(combo) * 0.08)) }
    static func nitro() { guard enabled else { return }; heavy.impactOccurred(intensity: 0.9) }
    static func shield() { guard enabled else { return }; medium.impactOccurred(intensity: 1) }
    static func crash() { guard enabled else { return }; notify.notificationOccurred(.error); heavy.impactOccurred(intensity: 1) }
    static func success() { guard enabled else { return }; notify.notificationOccurred(.success) }
    static func warning() { guard enabled else { return }; notify.notificationOccurred(.warning) }
}
