import Foundation

public enum EnvironmentID: String, Codable, CaseIterable, Sendable {
    case coastal, downtown, desert, mountain, neon
    public var next: EnvironmentID {
        let all = EnvironmentID.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

public enum Weather: String, Codable, Sendable { case clear, haze, dust, mist, rain }

public struct EnvironmentProfile: Sendable {
    public let id: EnvironmentID
    public let nameKey: String
    public let fallbackName: String
    public let weather: Weather
    public let isNight: Bool
}

public enum Environments {
    /// Distance (m) after which the highway flows into the next region.
    public static let regionLength: Double = 2400
    public static let profiles: [EnvironmentID: EnvironmentProfile] = [
        .coastal: .init(id: .coastal, nameKey: "env.coastal", fallbackName: "Sunset Coast", weather: .clear, isNight: false),
        .downtown: .init(id: .downtown, nameKey: "env.downtown", fallbackName: "Downtown", weather: .haze, isNight: false),
        .desert: .init(id: .desert, nameKey: "env.desert", fallbackName: "Desert Run", weather: .dust, isNight: false),
        .mountain: .init(id: .mountain, nameKey: "env.mountain", fallbackName: "Alpine Pass", weather: .mist, isNight: false),
        .neon: .init(id: .neon, nameKey: "env.neon", fallbackName: "Neon Night", weather: .rain, isNight: true)
    ]
    public static func environment(start: EnvironmentID, distance: Double) -> EnvironmentID {
        var e = start
        let hops = Int(max(0, distance) / regionLength)
        for _ in 0..<(hops % EnvironmentID.allCases.count) { e = e.next }
        return e
    }
}
