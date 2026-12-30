import Foundation

/// Tells a flicked screenshot from one that was left alone.
///
/// iOS writes a screenshot to Photos when its thumbnail goes away: at once after a flick, or after about five
/// seconds when nobody touches it. Photos keeps both moments, so their difference is how long the thumbnail stayed up.
public struct FlickRule: Equatable {
    public enum Verdict: Equatable {
        case flicked, leftAlone, tooOld
    }

    /// A thumbnail that was gone sooner than this was flicked.
    public var limit: TimeInterval
    /// A flick older than this is not sent, so coming home does not bring up a pile of old pictures.
    public var freshness: TimeInterval

    public static let defaultLimit: TimeInterval = 4

    public init(limit: TimeInterval = FlickRule.defaultLimit, freshness: TimeInterval = 120) {
        self.limit = limit
        self.freshness = freshness
    }

    public func verdict(taken: Date, saved: Date, now: Date) -> Verdict {
        guard saved.timeIntervalSince(taken) < limit else { return .leftAlone }
        return now.timeIntervalSince(saved) <= freshness ? .flicked : .tooOld
    }
}
