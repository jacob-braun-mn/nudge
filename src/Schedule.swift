// Timing rules for nudge. No windows, no menus, and no reading of the clock:
// every method is told the current time, so tests never have to wait.

import Foundation

struct Schedule {
    let interval: TimeInterval
    let breakSeconds: Int
    let resumeHour: Int
    let moveCount: Int
    let calendar: Calendar

    private(set) var nextBreak = Date.distantFuture
    private(set) var pausedUntil: Date?
    private(set) var breakRemaining: Int?  // seconds left, or nil when no break is showing
    private(set) var moveIndex = 0         // which movement the current break shows
    private var nextMove = 0
    private var displayAsleep = false

    init(interval: TimeInterval, breakSeconds: Int, resumeHour: Int, moveCount: Int,
         calendar: Calendar = .current) {
        self.interval = interval
        self.breakSeconds = breakSeconds
        self.resumeHour = resumeHour
        self.moveCount = moveCount
        self.calendar = calendar
    }

    /// Starts a full countdown.
    mutating func restart(now: Date) {
        nextBreak = now.addingTimeInterval(interval)
    }

    /// Call once per second.
    mutating func tick(now: Date) {
        if displayAsleep { return }

        if let remaining = breakRemaining {
            if remaining > 1 {
                breakRemaining = remaining - 1
            } else {
                endBreak(now: now)
            }
        } else if let until = pausedUntil {
            if now >= until { resume(now: now) }
        } else if now >= nextBreak {
            startBreak()
        }
    }

    mutating func startBreak() {
        if breakRemaining != nil { return }
        breakRemaining = breakSeconds
        moveIndex = nextMove
        nextMove = (nextMove + 1) % moveCount
    }

    mutating func endBreak(now: Date) {
        breakRemaining = nil
        restart(now: now)
    }

    mutating func pause(minutes: Int, now: Date) {
        pause(until: now.addingTimeInterval(Double(minutes) * 60))
    }

    /// Pauses until `resumeHour` on the next calendar day.
    mutating func pauseUntilTomorrow(now: Date) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        let date = calendar.date(bySettingHour: resumeHour, minute: 0, second: 0, of: tomorrow)
        pause(until: date ?? tomorrow)
    }

    private mutating func pause(until date: Date) {
        breakRemaining = nil
        pausedUntil = date
    }

    mutating func resume(now: Date) {
        pausedUntil = nil
        restart(now: now)
    }

    mutating func displaySlept() {
        displayAsleep = true
        breakRemaining = nil
    }

    /// You were away, so start a full countdown. A pause keeps its end time.
    mutating func displayWoke(now: Date) {
        displayAsleep = false
        restart(now: now)
    }

    func minutesLeft(now: Date) -> Int {
        max(1, Int((nextBreak.timeIntervalSince(now) / 60).rounded(.up)))
    }
}
