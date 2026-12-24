#if canImport(ActivityKit)
import ActivityKit
import Foundation

struct TripActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let headline: String
        let detail: String
        let tickets: Bool
        let stopID: String?
        var meeting: String?
        var walking: String?
    }
    let albumID: String
    let title: String
}
#endif
