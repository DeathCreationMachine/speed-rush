import Foundation
import PostHog

/// Privacy-conscious analytics: anonymous ID, no IDFA, no personal data, opt-out in Settings.
/// DAU/MAU, D1/D7/D30 retention and ARPU are computed in PostHog from these events.
@MainActor
enum Analytics {
    private static var started = false
    static var enabled: Bool = true {
        didSet { guard started else { return }; enabled ? PostHogSDK.shared.optIn() : PostHogSDK.shared.optOut() }
    }

    static func start(enabled on: Bool) {
        enabled = on
        guard !started, let key = Bundle.main.object(forInfoDictionaryKey: "PostHogApiKey") as? String,
              key.hasPrefix("phc_") else { return }
        let config = PostHogConfig(apiKey: key, host: "https://us.i.posthog.com")
        config.captureApplicationLifecycleEvents = true
        config.captureScreenViews = false
        config.personProfiles = .identifiedOnly
        PostHogSDK.shared.setup(config)
        started = true
        if !on { PostHogSDK.shared.optOut() }
    }

    static func track(_ event: String, _ props: [String: Any] = [:]) {
        guard enabled else { return }
        #if DEBUG
        print("[analytics]", event, props)
        #endif
        guard started else { return }
        var p = props
        p["app"] = "speed_rush"
        PostHogSDK.shared.capture(event, properties: p)
    }
}
