import Foundation

@main struct SessionChecks {
    static func main() throws {
        let t = Date(timeIntervalSince1970: 1000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        let growth = Growth(dates: [t, t, t - 1, t + 1, t - 86400, t - 604800], now: t, calendar: calendar)
        precondition(growth.total == 3 && growth.weekly == 2 && growth.stage == "Taking root")
        precondition(Growth(dates: [], now: t).total == 0)
        precondition(Growth(dates: [t], now: t).stage == "First sprout")
        precondition(Growth(dates: (0..<30).map { t - Double($0) * 86400 }, now: t, calendar: calendar).stage == "In bloom")
        var easy = TrainingSession(title: "Practice", category: "Strength", moves: ["Calf raises"], excluded: [], minutes: 5, now: t)
        easy.complete(t)
        precondition(!easy.canSuggestRep(t + 31))
        easy.effort = "Easy"
        precondition(!easy.canSuggestRep(t + 2) && easy.canSuggestRep(t + 31) && !easy.canSuggestRep(t + 301))
        easy.kilograms = 2
        precondition(!easy.canSuggestRep(t + 32))
        easy.kilograms = 0; easy.rescue("Easier", now: t + 33)
        precondition(!easy.canSuggestRep(t + 34))
        var s = TrainingSession(title: "Strength", category: "Strength", moves: ["Calf raises", "Wall push-ups", "Comfortable squats"], excluded: ["Wall push-ups"], minutes: 15, now: t)
        precondition(s.moves.count == 2)
        s.kilograms = 10; s.reps = 12; s.note = "first"
        s.complete(t + 12); s.complete(t + 13)
        precondition(s.sets.count == 1 && s.sets[0].note == "first" && s.rest(t + 13) == 29)
        precondition(s.sets[0].summary(pounds: true).contains("lb"))
        s.pause(t + 20); s.complete(t + 300)
        precondition(s.time(t + 300) == 20 && s.rest(t + 300) == 22 && s.sets.count == 1)
        let restored = try JSONDecoder().decode(TrainingSession.self, from: JSONEncoder().encode(s))
        precondition(restored == s)
        s.resume(t + 300); s.resume(t + 310)
        precondition(s.rest(t + 322) == 0)
        s.swap("Wall push-ups"); precondition(s.current != "Wall push-ups")
        for option in ["Home", "No equipment", "Quiet", "Easier", "10", "15", "20"] {
            s.rescue(option, now: t + 322)
            precondition(s.sets == restored.sets && !s.moves.contains("Wall push-ups"))
        }
        precondition(s.targetSeconds == 1242)
        s.complete(t + 323); precondition(s.sets.count == 2 && s.sets.last?.seconds == 20)
        print("Session checks passed: exclusion, duration, pause, recovery, sets, units, rest, rescue, timed sets")
    }
}
