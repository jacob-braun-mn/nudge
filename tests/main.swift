// Tests for the timing rules. Run with `make test`.
//
// This is a plain program rather than XCTest, because XCTest needs full Xcode
// and nudge should build with only the Command Line Tools.

import Foundation

var failures = 0
var checks = 0

func expect<T: Equatable>(_ actual: T, _ expected: T, _ what: String, line: Int = #line) {
    checks += 1
    if actual != expected {
        failures += 1
        print("  FAIL line \(line): \(what): got \(actual), expected \(expected)")
    }
}

func test(_ name: String, _ body: () -> Void) {
    let before = failures
    body()
    print("\(failures == before ? "ok  " : "FAIL") \(name)")
}

var newYork = Calendar(identifier: .gregorian)
newYork.timeZone = TimeZone(identifier: "America/New_York")!

func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
    newYork.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

/// A schedule plus a pretend clock.
struct Sim {
    var now = date(2026, 1, 5, 9)
    var s = Schedule(interval: 1500, breakSeconds: 25, resumeHour: 8, moveCount: 5,
                     calendar: newYork)

    init() { s.restart(now: now) }

    var showing: Bool { s.breakRemaining != nil }

    mutating func run(_ seconds: Int) {
        for _ in 0..<seconds {
            now += 1
            s.tick(now: now)
        }
    }
}

test("break starts after exactly 25 minutes") {
    var t = Sim()
    t.run(1499); expect(t.showing, false, "showing one second early")
    t.run(1); expect(t.s.breakRemaining, 25, "seconds left at start")
}

test("break ends after 25 seconds, then a full interval starts") {
    var t = Sim()
    t.run(1500)
    t.run(24); expect(t.s.breakRemaining, 1, "last second")
    t.run(1); expect(t.showing, false, "showing after 25 seconds")
    t.run(1499); expect(t.showing, false, "showing before next interval is up")
    t.run(1); expect(t.showing, true, "second break")
}

test("skip closes the break and starts a full interval") {
    var t = Sim()
    t.run(1505)
    t.s.endBreak(now: t.now); expect(t.showing, false, "showing after skip")
    t.run(1499); expect(t.showing, false, "showing early after skip")
    t.run(1); expect(t.showing, true, "next break")
}

test("starting a break during a break does nothing") {
    var t = Sim()
    t.s.startBreak()
    t.run(10)
    t.s.startBreak()
    expect(t.s.breakRemaining, 15, "countdown not reset")
    expect(t.s.moveIndex, 0, "movement not advanced")
}

test("movements rotate in order and wrap around") {
    var t = Sim()
    var seen: [Int] = []
    for _ in 0..<7 {
        t.s.startBreak()
        seen.append(t.s.moveIndex)
        t.s.endBreak(now: t.now)
    }
    expect(seen, [0, 1, 2, 3, 4, 0, 1], "order")
}

test("pause closes an open break, and a full interval follows it") {
    var t = Sim()
    t.run(1500)
    t.s.pause(minutes: 30, now: t.now); expect(t.showing, false, "showing after pause")
    t.run(1799); expect(t.s.pausedUntil != nil, true, "still paused")
    t.run(1); expect(t.s.pausedUntil, nil, "pause over")
    t.run(1499); expect(t.showing, false, "showing early after pause")
    t.run(1); expect(t.showing, true, "break after pause")
}

test("resume ends a pause early and restarts the countdown") {
    var t = Sim()
    t.s.pause(minutes: 60, now: t.now)
    t.run(600)
    t.s.resume(now: t.now)
    expect(t.s.pausedUntil, nil, "paused")
    t.run(1499); expect(t.showing, false, "showing early")
    t.run(1); expect(t.showing, true, "break")
}

test("a manual break while paused leaves the pause in place") {
    var t = Sim()
    t.s.pause(minutes: 60, now: t.now)
    let until = t.s.pausedUntil
    t.s.startBreak(); expect(t.showing, true, "showing")
    t.run(25); expect(t.showing, false, "showing after 25 seconds")
    expect(t.s.pausedUntil, until, "pause end")
}

test("display sleep closes the break, and nothing piles up") {
    var t = Sim()
    t.run(1500)
    t.s.displaySlept(); expect(t.showing, false, "showing when asleep")
    var shown = 0
    for _ in 0..<(4 * 3600) {
        t.run(1)
        if t.showing { shown += 1 }
    }
    expect(shown, 0, "seconds a break showed while asleep")
    t.s.displayWoke(now: t.now)
    t.run(1499); expect(t.showing, false, "showing early after wake")
    t.run(1); expect(t.showing, true, "break after wake")
}

test("a pause survives display sleep and keeps its end time") {
    var t = Sim()
    t.s.pause(minutes: 60, now: t.now)
    let until = t.s.pausedUntil
    t.s.displaySlept()
    t.now += 1200  // the Mac is asleep, so there are no ticks at all
    t.s.displayWoke(now: t.now)
    expect(t.s.pausedUntil, until, "pause end")
    t.run(2399); expect(t.s.pausedUntil, until, "still paused")
    t.run(1); expect(t.s.pausedUntil, nil, "pause over")
}

test("a pause that ran out during sleep ends on wake") {
    var t = Sim()
    t.s.pause(minutes: 30, now: t.now)
    t.s.displaySlept()
    t.now += 7200
    t.s.displayWoke(now: t.now)
    t.run(1)
    expect(t.s.pausedUntil, nil, "pause over")
    expect(t.showing, false, "no immediate break")
}

func tomorrow(from now: Date) -> Date? {
    var t = Sim()
    t.s.pauseUntilTomorrow(now: now)
    return t.s.pausedUntil
}

test("pause until tomorrow ends at 8 AM the next calendar day") {
    expect(tomorrow(from: date(2026, 1, 5, 17, 30)), date(2026, 1, 6, 8), "evening")
    expect(tomorrow(from: date(2026, 12, 31, 23, 59)), date(2027, 1, 1, 8), "new year")
    // Known quirk: after midnight, "tomorrow" skips the day that just began.
    expect(tomorrow(from: date(2026, 1, 6, 0, 30)), date(2026, 1, 7, 8), "after midnight")
}

test("pause until tomorrow is still 8 AM across clock changes") {
    let spring = date(2026, 3, 7, 18), fall = date(2026, 10, 31, 18)
    expect(tomorrow(from: spring), date(2026, 3, 8, 8), "spring forward")
    expect(tomorrow(from: spring)?.timeIntervalSince(spring), 13 * 3600, "spring hours")
    expect(tomorrow(from: fall), date(2026, 11, 1, 8), "fall back")
    expect(tomorrow(from: fall)?.timeIntervalSince(fall), 15 * 3600, "fall hours")
}

test("minutes left rounds up and never shows zero") {
    var t = Sim()
    expect(t.s.minutesLeft(now: t.now), 25, "at start")
    t.run(61); expect(t.s.minutesLeft(now: t.now), 24, "after 61 seconds")
    t.run(1438); expect(t.s.minutesLeft(now: t.now), 1, "one second left")
    expect(t.s.minutesLeft(now: t.now + 60), 1, "overdue")
}

print("\n\(checks) checks, \(failures) failed")
exit(failures == 0 ? 0 : 1)
