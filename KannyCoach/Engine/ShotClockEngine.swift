import Foundation

struct ShotClockTick: Equatable, Sendable {
    let elapsed: TimeInterval
    let remaining: TimeInterval
    let didExpire: Bool
}

/// Keeps logical basketball time separate from animation frames and UI timers.
struct ShotClockEngine: Sendable {
    private(set) var remaining: TimeInterval
    private(set) var isRunning: Bool
    private var lastTimestamp: TimeInterval?

    init(startingClock: TimeInterval) {
        remaining = max(0, startingClock)
        isRunning = false
        lastTimestamp = nil
    }

    mutating func start(at timestamp: TimeInterval) {
        guard remaining > 0 else {
            isRunning = false
            lastTimestamp = nil
            return
        }
        isRunning = true
        lastTimestamp = timestamp
    }

    @discardableResult
    mutating func advance(to timestamp: TimeInterval) -> ShotClockTick {
        guard isRunning, let lastTimestamp else {
            return ShotClockTick(elapsed: 0, remaining: remaining, didExpire: remaining == 0)
        }
        guard timestamp > lastTimestamp else {
            return ShotClockTick(elapsed: 0, remaining: remaining, didExpire: remaining == 0)
        }

        let elapsed = timestamp - lastTimestamp
        remaining = max(0, remaining - elapsed)
        self.lastTimestamp = timestamp
        if remaining == 0 {
            isRunning = false
            self.lastTimestamp = nil
        }
        return ShotClockTick(elapsed: elapsed, remaining: remaining, didExpire: remaining == 0)
    }

    @discardableResult
    mutating func pause(at timestamp: TimeInterval) -> ShotClockTick {
        let tick = advance(to: timestamp)
        isRunning = false
        lastTimestamp = nil
        return tick
    }

    mutating func reset(to startingClock: TimeInterval) {
        remaining = max(0, startingClock)
        isRunning = false
        lastTimestamp = nil
    }

    mutating func stop() {
        isRunning = false
        lastTimestamp = nil
    }
}
