import Foundation

@main struct HealthChecks {
    static func main() {
        let base = Date(timeIntervalSince1970: 119)
        func stamp(_ offset: Double, _ source: String, _ kind: String = "Strength", _ duration: Double = 1800) -> SessionStamp {
            SessionStamp(id: UUID(), end: base + offset, duration: duration, kind: kind, source: source)
        }
        let app = stamp(0, "local"), watch = stamp(10, "Watch"), mirrored = stamp(20, "Phone")
        let later = stamp(2000, "Watch"), walk = stamp(10, "Watch", "Cardio"), short = stamp(20, "Phone", "Strength", 120)
        let records = [watch, watch, mirrored, later, walk, short, stamp(0, "Watch", "Walking", 0)]
        precondition(SessionStamp.visible(local: [app], health: records) == [later.id, walk.id, short.id])
        precondition(SessionStamp.visible(local: [], health: records) == [watch.id, later.id, walk.id, short.id])
        precondition(SessionStamp.visible(local: [], health: []).isEmpty)
        precondition(SessionStamp.visible(local: [watch], health: [watch]).isEmpty)
        print("Passed: UUID replay, cross-source overlap, adjacent buckets, distinct activities, short sessions, invalid duration, empty store")
    }
}
