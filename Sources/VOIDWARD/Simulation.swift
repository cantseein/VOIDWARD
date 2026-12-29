import Foundation

struct SimulationFrame {
    let steps: Int
    let blend: Float
}

// The display thread advances the authoritative game. The main thread uses
// a HUD copy and submits short transactions through the same lock.
final class Simulation {
    private let lock = NSLock()
    private var game: Game?
    private var lag = 0.0
    private var steps = 0
    private var paused = false
    private var speed: Float = 1
    private var autoLaunch = false

    func replace(with source:Game?) {
        let copy = source?.snapshot()
        lock.withLock { game = copy; lag = 0 }
    }

    func controls(paused:Bool,speed:Float,autoLaunch:Bool) {
        lock.withLock {
            self.paused = paused
            self.speed = speed
            self.autoLaunch = autoLaunch
        }
    }

    func snapshot() -> Game? {
        lock.withLock { game?.snapshot() }
    }

    func mutate(_ action:(Game)->Void) -> Game? {
        lock.withLock {
            guard let game else { return nil }
            action(game)
            return game.snapshot()
        }
    }

    func advance(_ delta: Double, compose: (Game?, SimulationFrame) -> Void) {
        lock.withLock {
            let step = 1.0/120
            if let game, !paused && speed > 0 && !game.finished && game.choices.isEmpty {
                let phase = game.phase
                let elapsed = min(max(0,delta),0.1)*Double(speed)
                lag += elapsed
                var ticks = max(0,Int((lag/step+0.5).rounded(.down)))
                // Near one tick per frame, allow a little extra phase error
                // so small timestamp jitter cannot alternate between zero and
                // two ticks. Keep the residual to correct genuine clock drift.
                let jitter = step/8
                if abs(elapsed-step) <= jitter && abs(lag-step) <= step/2+jitter { ticks = 1 }
                for _ in 0..<ticks {
                    game.step(Float(step))
                    steps += 1
                    lag -= step
                    if game.phase != phase { lag = 0; break }
                    if autoLaunch && game.phase == .prep && game.prep == 0 { game.start() }
                }
            }
            let blend = speed == 0 ? 1 : Float(min(1,max(0,lag/step + 0.5)))
            compose(game,SimulationFrame(steps:steps,blend:blend))
        }
    }
}
