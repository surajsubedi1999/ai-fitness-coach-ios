import Foundation

/// Derived from account-local history, never a separate points balance.
struct Growth {
    static let stages = [(1, "First sprout"), (3, "Taking root"), (7, "New leaves"), (14, "Growing strong"), (30, "In bloom")]
    let total: Int
    let weekly: Int
    var stage: String { Self.stages.last { total >= $0.0 }?.1 ?? "Plant your first seed" }
    var next: String {
        guard let goal = Self.stages.first(where: { total < $0.0 }) else { return "All milestones earned. Keep your own pace." }
        let left = goal.0 - total
        return "\(goal.1) in \(left) more training \(left == 1 ? "day" : "days")"
    }
    init(dates: [Date], now: Date = .now, calendar: Calendar = .current) {
        let days = Set(dates.filter { $0 <= now }.map { calendar.startOfDay(for: $0) })
        total = days.count
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? calendar.startOfDay(for: now)
        weekly = days.filter { $0 >= start }.count
    }
}

struct TrainingSet: Codable, Identifiable, Equatable {
    var id = UUID()
    let exercise: String
    let reps: Int
    let kilograms: Double
    let note: String
    let seconds: Int?

    func summary(pounds: Bool) -> String {
        if let seconds { return "\(seconds) sec" }
        let weight = kilograms * (pounds ? 2.20462262 : 1)
        return kilograms == 0 ? "\(reps) reps" : "\(reps) × \(weight.formatted(.number.precision(.fractionLength(0...1)))) \(pounds ? "lb" : "kg")"
    }
}

struct TrainingSession: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let category: String
    var moves: [String]
    var excluded: Set<String>
    var targetSeconds: Int
    // Optional so existing Codable drafts and completed workouts remain readable.
    var finishBy: Date?

    enum FinishPhase: Equatable { case training, wrapUp, reached }

    /// A pause stops active time, never the user's real-world deadline.
    func remaining(_ now: Date) -> TimeInterval {
        let planned = Double(targetSeconds) - time(now)
        return max(0, min(planned, finishBy?.timeIntervalSince(now) ?? planned))
    }

    func finishPhase(_ now: Date) -> FinishPhase {
        let left = remaining(now)
        guard left > 0 else { return .reached }
        // Reserve the plan's one-minute cool-down. Never ask someone to cut rest short.
        let nextInterval = timed ? interval : 0
        return left <= Double(60 + rest(now) + nextInterval) ? .wrapUp : .training
    }
    var elapsed = 0.0
    var runningSince: Date?
    var restUntil = 0.0
    var sets: [TrainingSet] = []
    var index = 0
    var reps = 8
    var kilograms = 0.0
    var pounds = false
    var note = ""
    var effort = "Not rated"
    var change = ""
    var interval = 30

    init(title: String, category: String, moves: [String], excluded: Set<String>, minutes: Int, now: Date = .now) {
        id = UUID()
        self.title = title
        self.category = category
        self.excluded = excluded
        self.moves = moves.filter { !excluded.contains($0) }
        targetSeconds = max(1, minutes) * 60
        runningSince = now
    }

    var current: String { moves.indices.contains(index) ? moves[index] : "" }
    var timed: Bool { category != "Strength" || Self.gentle.contains(current) }
    static let gentle = ["Slow shoulder circles", "Standing arm reaches", "Ankle circles with support"]
    static let bodyweight = ["Comfortable squats", "Standing shoulder blade squeezes", "Calf raises", "Standing arm reaches"]
    var alternatives: [String] {
        (Self.bodyweight + Self.gentle).filter { $0 != current && !excluded.contains($0) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
    var instructions: String {
        switch current {
        case "Comfortable squats": return "Feet comfortably apart. Sit back to a comfortable depth, then stand slowly."
        case "Light band pull-aparts": return "Hold a light band at chest height. Open your arms slowly, then ease back."
        case "Light dumbbell curls": return "Keep your elbows close. Curl a light weight up and lower it slowly."
        case "Wall push-ups": return "Place hands on a stable wall at shoulder height. Bend elbows, then press away."
        case "Calf raises": return "Use stable support. Lift your heels and lower slowly."
        case "Standing shoulder blade squeezes": return "Keep shoulders low and gently draw the shoulder blades together."
        case "Standing arm reaches": return "Stand tall and reach forward one arm at a time within a comfortable range."
        case "Slow shoulder circles": return "Relax your neck and roll your shoulders slowly in small circles."
        case "Gentle standing side bends": return "With feet apart, slide one hand down your thigh, return and switch sides."
        case "Ankle circles with support": return "Hold stable support or sit down. Circle one ankle gently, then switch."
        case "March in place": return "Stand tall and alternate lifting each foot a little off the floor."
        case "Side steps": return "Step sideways, bring your feet together, then reverse direction."
        case "Alternating heel taps": return "Tap one heel forward at a time, keeping your other knee soft."
        default: return "Walk on level ground at a pace that lets you speak comfortably."
        }
    }
    func canSuggestRep(_ now: Date) -> Bool {
        guard runningSince != nil, !timed, rest(now) == 0, finishPhase(now) == .training, finishBy == nil,
              ["Comfortable squats", "Calf raises", "Wall push-ups"].contains(current),
              change.isEmpty, effort == "Easy", reps < 100, kilograms == 0,
              let prior = sets.last(where: { $0.exercise == current }) else { return false }
        return prior.kilograms == 0 && prior.reps == reps
    }
    func time(_ now: Date) -> Double { elapsed + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0) }
    func canFinish(_ now: Date) -> Bool { !sets.isEmpty || time(now) >= 60 }
    mutating func nextExercise() {
        guard moves.count > 1, note.isEmpty, kilograms == 0 else { return }
        index = (index + 1) % moves.count
    }
    func rest(_ now: Date) -> Int { max(0, Int(ceil(restUntil - time(now)))) }
    mutating func pause(_ now: Date) { elapsed = time(now); runningSince = nil }
    mutating func resume(_ now: Date) { if runningSince == nil { runningSince = now } }
    mutating func complete(_ now: Date) {
        guard runningSince != nil, !current.isEmpty, rest(now) == 0 else { return }
        sets.append(TrainingSet(exercise: current, reps: timed ? 0 : reps, kilograms: timed ? 0 : kilograms, note: note, seconds: timed ? interval : nil))
        note = ""
        kilograms = 0
        index = (index + 1) % moves.count
        restUntil = time(now) + 30
    }
    mutating func rescue(_ option: String, now: Date) {
        if let minutes = Int(option) {
            targetSeconds = Int(time(now)) + minutes * 60
            change = finishBy == nil ? "\(minutes) minutes left, including your cool-down." : "Plan adjusted to \(minutes) more minutes. Your finish time still applies."
            return
        }
        let easier = option == "Easier" || option == "Quiet"
        let allowed = (easier ? Self.gentle : Self.bodyweight).filter { !excluded.contains($0) }
        guard !allowed.isEmpty else { change = "No suitable swap. Keep your plan or finish early."; return }
        moves = allowed
        index = 0
        note = ""
        kilograms = 0
        if easier { reps = min(5, reps); interval = 20 }
        change = easier ? "Gentle, low-impact moves from here. Completed sets are unchanged." : "No equipment needed from here. Completed sets are unchanged."
    }
    mutating func swap(_ move: String) {
        guard alternatives.contains(move), moves.indices.contains(index) else { return }
        moves[index] = move
        kilograms = 0
        note = ""
        change = "Switched to \(move). Earlier sets are unchanged."
    }
}
