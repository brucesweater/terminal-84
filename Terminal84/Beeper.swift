import AVFoundation
import os

/// A one-voice square-wave chip: every typed character is a short "beep".
final class Beeper: @unchecked Sendable {
    static let shared = Beeper()

    private struct Voice {
        var frequency = 0.0
        var amplitude = 0.0
        var phase = 0.0
        var remaining = 0
        var total = 0
    }

    private let engine = AVAudioEngine()
    private let voice = OSAllocatedUnfairLock(initialState: Voice())
    private var sampleRate = 44_100.0
    private var started = false

    var enabled = true

    func beep(_ frequency: Double, ms: Double = 22, volume: Double = 0.07) {
        guard enabled else { return }
        if !started { start() }
        if !engine.isRunning { try? engine.start() }
        let samples = Int(sampleRate * ms / 1000)
        voice.withLock {
            $0.frequency = frequency
            $0.amplitude = volume
            $0.remaining = samples
            $0.total = samples
        }
    }

    private func start() {
        started = true
        // Ambient: plays alongside music and respects the silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        try? AVAudioSession.sharedInstance().setActive(true)

        sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        if sampleRate <= 0 { sampleRate = 44_100 }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let rate = sampleRate
        let voice = voice

        let source = AVAudioSourceNode(format: format) { _, _, frameCount, bufferList in
            let out = UnsafeMutableAudioBufferListPointer(bufferList)[0]
                .mData!.assumingMemoryBound(to: Float.self)
            voice.withLockUnchecked { v in
                for i in 0..<Int(frameCount) {
                    guard v.remaining > 0 else { out[i] = 0; continue }
                    let elapsed = v.total - v.remaining
                    let attack = min(1, Double(elapsed) / 30)
                    let release = min(1, Double(v.remaining) / 240)
                    let square: Double = v.phase < 0.5 ? 1 : -1
                    out[i] = Float(square * v.amplitude * attack * release)
                    v.phase += v.frequency / rate
                    if v.phase >= 1 { v.phase -= 1 }
                    v.remaining -= 1
                }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        try? engine.start()
    }
}
