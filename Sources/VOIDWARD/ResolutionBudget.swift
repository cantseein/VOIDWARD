import Foundation

// Respond to sustained GPU pressure, never to one slow frame. Recovery takes
// longer to prevent alternating drawable sizes near the frame budget.
struct ResolutionBudget {
    private(set) var maximum = 100, percent = 100
    private var high = 0, low = 0
    private var lateWindows = 0, hold = 0
    mutating func presentation(p95MS:Double, presentedFPS:Int, targetFPS:Int) {
        // Several frames in two consecutive one-second windows must miss.
        // Don't trade away more than 20 scale points for compositor delays.
        if hold > 0 { hold -= 1 }
        // A 60 Hz stream can alternate 8.33 and 25 ms on a 120 Hz panel.
        // Avoid a drawable resize if the presentation rate is on target.
        // GPU pressure is handled separately by observe().
        let late = presentedFPS < targetFPS && p95MS * Double(targetFPS) > 1300
        lateWindows = late ? lateWindows+1 : 0
        if lateWindows >= 2 {
            let floor = max(65,maximum-20)
            if percent > floor { percent = max(floor,percent-10) }
            hold = 5; lateWindows = 0; low = 0
        }
    }
    mutating func reset(_ target:Int) {
        lateWindows = 0; hold = 0; maximum = target; percent = target; high = 0; low = 0
    }
    mutating func observe(_ ratio:Double) {
        guard ratio.isFinite && ratio > 0 else { return }
        high = ratio > 0.83 ? high+1 : 0
        low = ratio < 0.55 ? low+1 : 0
        if high >= 4 {
            percent = max(min(65,maximum),percent-10); high = 0
        } else if low >= 30 && hold == 0 {
            percent = min(maximum,percent+5); low = 0
        }
    }
}
