import Foundation

// Only the window benchmark collects this trace. Keep a row for every display
// callback, including drawables that never reach the screen.
final class WindowFrameTrace {
    struct Submission {
        let started, stepped, composed, requested: Double
    }
    private struct Presentation {
        let time: Double
        let steps, ships: Int
    }
    private struct Frame {
        let callback, deadline, target: Double
        var submission: Submission?
        var gpu: (start: Double, end: Double)?
        var presentation: Presentation?
    }
    private let lock = NSLock()
    private var frames = [Frame]()

    init() { frames.reserveCapacity(16_000) }

    func begin(callback: Double, deadline: Double, target: Double) -> Int {
        lock.withLock {
            let index = frames.count
            frames.append(Frame(callback:callback,deadline:deadline,target:target))
            return index
        }
    }

    func submitted(_ index: Int, _ submission: Submission) {
        lock.withLock { frames[index].submission = submission }
    }

    func completed(_ index: Int, start: Double, end: Double) {
        lock.withLock { frames[index].gpu = (start,end) }
    }

    func presented(_ index: Int, time: Double, steps: Int, ships: Int) {
        lock.withLock { frames[index].presentation = Presentation(time:time,steps:steps,ships:ships) }
    }

    func printSummary(in measurement: ClosedRange<Double>, startedAt wallStart: Date, fps: Int) -> Double {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        let wallEnd = wallStart + (measurement.upperBound-measurement.lowerBound)
        print("Measurement UTC \(formatter.string(from:wallStart)) through \(formatter.string(from:wallEnd))")
        let frames = lock.withLock { self.frames }
        // Presentation handlers can run on different threads. Use actual
        // presentation order, and keep zero timestamps out of the FPS counts.
        let presented = frames.enumerated().compactMap { index, frame -> (index: Int, sample: Presentation)? in
            guard let sample = frame.presentation, sample.time > 0, measurement.contains(sample.time) else { return nil }
            return (index,sample)
        }.sorted { $0.sample.time < $1.sample.time }
        guard let first = presented.first?.sample, let last = presented.last?.sample, last.time > first.time else {
            print("No presentation intervals captured.")
            return 0
        }
        let intervals = zip(presented,presented.dropFirst()).map { previous, current in
            (seconds:current.sample.time-previous.sample.time, steps:max(0,current.sample.steps-previous.sample.steps),
             from:previous.index, to:current.index, time:current.sample.time)
        }
        let times = intervals.map(\.seconds).sorted()
        let duration = last.time-first.time
        let refresh = 1.0/Double(fps)
        // Three display refreshes at 120 Hz are exactly 1.5 frames at
        // 60 fps. Allow a microsecond for timestamp rounding on either side.
        let late = intervals.filter { $0.seconds >= 1.5*refresh - 0.000001 }
        // Classify the entire run, including gaps beyond the detailed trace.
        // A delayed presentation can be followed by a short interval that
        // restores the average FPS without restoring even pacing.
        var irregularTargets = 0, ready = 0, recovered = 0
        for (i,gap) in intervals.enumerated() where gap.seconds >= 1.5*refresh - 0.000001 {
            let before = frames[gap.from], after = frames[gap.to]
            if abs(after.target-before.target-refresh) > 0.001 {
                irregularTargets += 1
            } else if let submit = after.submission, let gpu = after.gpu,
                      submit.requested <= after.deadline, gpu.end > 0, gpu.end <= after.target {
                ready += 1
            }
            if i+1 < intervals.count && intervals[i+1].seconds < refresh*0.75 {
                recovered += 1
            }
        }
        print("Gap profile | irregular target spacing (±1 ms tolerance) \(irregularTargets) | regular targets with on-time CPU and GPU \(ready) | followed by short interval \(recovered)")
        // Compare regular, consecutive targets starting on time. Use the
        // same expected refresh for successful and delayed presentations.
        let offsets = presented.map { $0.sample.time - frames[$0.index].target }
        let histogram = Dictionary(grouping:offsets) { Int(($0*1000).rounded()) }
        print("Presentation offset (nearest ms) " + histogram.keys.sorted().map {
            "\($0):\(histogram[$0]!.count)"
        }.joined(separator:" "))
        let bins = ["overlap","0–1 ms","1–2 ms","2–4 ms","4+ ms or absent"]
        var counts = Array(repeating:0,count:bins.count), misses = counts
        var returns = 0, delayed = 0, irregularCallbacks = 0
        for gap in intervals {
            let before = frames[gap.from], after = frames[gap.to]
            guard gap.to == gap.from+1, abs(after.target-before.target-refresh) <= 0.001 else { continue }
            let from = gap.time-gap.seconds-before.target, to = gap.time-after.target
            if from > 0.001 && abs(to) <= 0.001 { returns += 1 }
            guard abs(from) <= 0.001 else { continue }
            let missed = gap.seconds >= 1.5*refresh - 0.000001
            if missed {
                delayed += 1
                if abs(after.callback-before.callback-refresh) > 0.001 { irregularCallbacks += 1 }
            }
            let expected = gap.time-gap.seconds+refresh
            var slack = Double.infinity
            // A later drawable cannot begin rendering before its callback.
            // Look past the measured presentations into the drain period.
            for index in (gap.to+1)..<frames.count {
                let frame = frames[index]
                if frame.callback >= expected { break }
                guard let gpu = frame.gpu, gpu.start > 0, gpu.start < expected, gpu.end >= gpu.start else { continue }
                slack = min(slack,(expected-gpu.end)*1000)
            }
            let bin = slack < 0 ? 0 : slack < 1 ? 1 : slack < 2 ? 2 : slack < 4 ? 3 : 4
            counts[bin] += 1
            if missed { misses[bin] += 1 }
        }
        print("Regular consecutive targets | on time (±1 ms) to gap \(delayed) | callback delta outside ±1 ms among these \(irregularCallbacks) | late to on time \(returns)")
        print("Later GPU end before expected refresh (gaps/eligible) " + bins.enumerated().map {
            "\($1) \(misses[$0])/\(counts[$0])"
        }.joined(separator:" | "))
        let repeated = intervals.filter { $0.steps == 0 }
        let steps = intervals.reduce(0) { $0+$1.steps }
        print(String(format:"Measured %.2f s across %d presentation intervals",duration,intervals.count))
        print(String(format:"%.2f presented FPS | %.2f fresh simulation FPS | %.2f fixed steps/s",
                     Double(intervals.count)/duration,Double(intervals.count-repeated.count)/duration,Double(steps)/duration))
        print(String(format:"Presentation p95 %.2f ms | p99 %.2f ms | max %.2f ms | %d at or above %.1f ms",
                     1000*times[times.count*95/100],1000*times[times.count*99/100],1000*times.last!,late.count,1500*refresh))
        print("Peak active hostiles: \(presented.map { $0.sample.ships }.max() ?? 0)")
        print("Presented frames without a new simulation step: \(repeated.count)")
        for interval in repeated.prefix(4) {
            let before = frames[interval.from], after = frames[interval.to]
            print(String(format:"Repeated simulation state at +%.3f s | callback delta %.2f ms | CPU deadline delta %.2f ms | target delta %.2f ms",
                         interval.time-measurement.lowerBound,1000*(after.callback-before.callback),
                         1000*(after.deadline-before.deadline),1000*(after.target-before.target)))
        }

        let updates = frames.filter { measurement.contains($0.target) }
        let minimum = presented.map { $0.sample.ships }.min() ?? 0
        print("Minimum active hostiles: \(minimum)")
        if fleetBenchmark && minimum <= 1400 {
            print("Invalid fleet benchmark. Measurement requires over 1400 active ships.")
            return 0
        }
        func profile(_ name: String, _ values: [Double]) {
            let samples = values.sorted()
            guard let maximum = samples.last else { return }
            let ms = [50,95,99].map { samples[samples.count*$0/100]*1000 }
            print(String(format:"%@ ms p50/p95/p99/max %.3f/%.3f/%.3f/%.3f",name,ms[0],ms[1],ms[2],maximum*1000))
        }
        let cpu = updates.compactMap(\.submission)
        profile("Step + lock",cpu.map { $0.stepped-$0.started })
        profile("Scene",cpu.map { $0.composed-$0.stepped })
        profile("Encode + commit",cpu.map { $0.requested-$0.composed })
        profile("Render CPU",cpu.map { $0.requested-$0.started })
        profile("GPU",updates.compactMap(\.gpu).map { $0.end-$0.start })
        let lateSubmissions = updates.filter { ($0.submission?.requested ?? 0) > $0.deadline }.count
        let lateGPU = updates.filter { ($0.gpu?.end ?? 0) > $0.target }.count
        let noPresentation = updates.filter { ($0.presentation?.time ?? 0) == 0 }.count
        print("Display-link frames: \(updates.count) | CPU past submit deadline: \(lateSubmissions) | GPU past target: \(lateGPU) | no presentation recorded: \(noPresentation)")
        for gap in late.prefix(8) {
            let before = frames[gap.from], after = frames[gap.to]
            let offset = gap.time-measurement.lowerBound
            let wallTime = formatter.string(from:wallStart+offset)
            print(String(format:"Presentation gap %.2f ms at +%.3f s (%@) | display-link target delta %.2f ms",
                         gap.seconds*1000,offset,wallTime,(after.target-before.target)*1000))
            // A drawable scheduled after the gap can be skipped when an
            // earlier one arrives late. Include both sides of the interval.
            let lower = max(0,min(gap.from,gap.to)-1), upper = min(frames.count-1,max(gap.from,gap.to)+1)
            let end = min(upper,lower+5)
            for index in lower...end {
                print("  Frame \(index) \(describe(frames[index], relativeTo:measurement.lowerBound))")
            }
            if upper > end { print("  … \(upper-end) more callbacks") }

            // Drawables with later targets can still be rendering when the
            // missed refresh occurs. Report GPU work on the scanout timeline.
            let miss = gap.time-gap.seconds+refresh
            for (index,frame) in frames.enumerated() {
                guard let gpu = frame.gpu, gpu.start > 0,
                      gpu.start < miss+refresh, gpu.end > miss-refresh else { continue }
                print(String(format:"  App GPU near expected refresh | frame %d | start %+.2f ms | end %+.2f ms",
                             index,1000*(gpu.start-miss),1000*(gpu.end-miss)))
            }
        }
        if late.count > 8 { print("Showing the first 8 presentation gaps.") }
        return duration
    }

    private func describe(_ frame: Frame, relativeTo start: Double) -> String {
        var detail = String(format:"target +%.3f s | callback to deadline %.2f ms",
                            frame.target-start,1000*(frame.deadline-frame.callback))
        if let cpu = frame.submission {
            detail += String(format:" | submit slack %.2f ms | step + lock %.2f ms | scene %.2f ms | encode + commit %.2f ms",
                             1000*(frame.deadline-cpu.requested),1000*(cpu.stepped-cpu.started),
                             1000*(cpu.composed-cpu.stepped),1000*(cpu.requested-cpu.composed))
        } else { detail += " | no render submission recorded" }
        if let gpu = frame.gpu, gpu.start > 0, gpu.end >= gpu.start {
            detail += String(format:" | GPU %.2f ms, end vs target %+.2f ms",1000*(gpu.end-gpu.start),1000*(gpu.end-frame.target))
        } else { detail += " | no GPU timestamps" }
        if let presentation = frame.presentation, presentation.time > 0 {
            detail += String(format:" | presented vs target %+.2f ms | step %d | %d ships",
                             1000*(presentation.time-frame.target),presentation.steps,presentation.ships)
        } else { detail += frame.presentation == nil ? " | no presentation callback" : " | zero presentation timestamp" }
        return detail
    }
}
