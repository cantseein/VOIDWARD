import AVFoundation

final class Sound {
    private let engine = AVAudioEngine()
    private let nodes = (0..<5).map { _ in AVAudioPlayerNode() }
    private var buffers = [AVAudioPCMBuffer]()
    private var last: TimeInterval = 0
    init?() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate:44100,channels:1) else { return nil }
        for (i,node) in nodes.enumerated() {
            engine.attach(node); engine.connect(node,to:engine.mainMixerNode,format:format)
            let n = [9100,8000,24000,15000,44100*16][i]
            let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(n))!
            buffer.frameLength = buffer.frameCapacity
            var random = RNG(state:23)
            for j in 0..<n {
                let t = Float(j)/44100, x = Float(j)/Float(n)
                let frequency: Float = [630,170,220,90,55][i]
                var sample = sin(tau*t*frequency*(1+(i%2 == 0 ? x : -0.4*x)))
                if i == 4 {
                    sample = 0
                    for f: Float in [55,82.5,110.125,164.75,220,261.625] {
                        sample += sin(tau*t*f)*(0.09+0.07*sin(tau*(t/8+f)))
                    }
                    sample *= min(1,min(x,1-x)*16)
                } else {
                    if i == 1 || i == 3 { sample += random.next()*1.6-0.8 }
                    sample *= min(1,x*32)*exp(-x*6)*0.48
                }
                buffer.floatChannelData![0][j] = sample
            }
            buffers.append(buffer)
        }
        do { try engine.start() } catch { return nil }
        nodes[4].scheduleBuffer(buffers[4],at:nil,options:.loops)
    }
    func update(_ p: Preferences, active: Bool) {
        engine.mainMixerNode.outputVolume = active ? Float(p.volume) : 0
        for i in 0..<4 { nodes[i].volume = Float(p.effects) }
        nodes[4].volume = Float(p.music)
        if active && !nodes[4].isPlaying { nodes[4].play() }
    }
    func play(_ i: Int) {
        let t = ProcessInfo.processInfo.systemUptime
        if i == 1 && t-last < 0.08 { return }
        last = t
        guard engine.isRunning else { return }
        nodes[i].scheduleBuffer(buffers[i],at:nil,options:.interrupts)
        nodes[i].play()
    }
}
