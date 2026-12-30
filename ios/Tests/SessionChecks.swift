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
        var timer = s
        timer.nextExercise()
        precondition(timer.index == 1 && timer.sets.isEmpty)
        timer.note = "Pending"
        timer.nextExercise()
        precondition(timer.index == 1 && timer.note == "Pending")
        timer.pause(t + 45)
        precondition(!timer.canFinish(t + 200))
        timer.resume(t + 300)
        precondition(!timer.canFinish(t + 314) && timer.canFinish(t + 315))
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
        // Old drafts have no finishBy key. A real-world deadline runs through pauses.
        precondition(restored.finishBy == nil)
        var deadline = restored
        deadline.finishBy = t + 180
        let decoded = try JSONDecoder().decode(TrainingSession.self, from: JSONEncoder().encode(deadline))
        precondition(decoded == deadline && decoded.remaining(t + 90) == 90)
        precondition(decoded.finishPhase(t + 98) == .wrapUp && decoded.rest(t + 98) == 22)
        precondition(decoded.finishPhase(t + 180) == .reached && decoded.remaining(t + 200) == 0)
        deadline.resume(t + 100)
        deadline.rescue("20", now: t + 101)
        deadline.rescue("No equipment", now: t + 101)
        precondition(deadline.remaining(t + 101) == 79 && deadline.sets == restored.sets)
        deadline.finishBy = nil
        precondition(deadline.remaining(t + 101) == 1200)
        deadline.finishBy = t + 2000
        precondition(deadline.remaining(t + 101) == 1200)
        var timed = TrainingSession(title: "Mobility", category: "Mobility", moves: TrainingSession.gentle, excluded: [], minutes: 10, now: t)
        timed.finishBy = t + 100
        precondition(timed.finishPhase(t + 9) == .training && timed.finishPhase(t + 10) == .wrapUp)
        precondition(timed.finishPhase(t + 101) == .reached && timed.sets.isEmpty)
        print("Finish by checks passed: legacy drafts, persistence, pause, rest, rescue, plan cap, removal, timed moves, expiry")
        print("Session checks passed: exclusion, duration, pause, recovery, sets, units, rest, rescue, timed sets")
    }
}
