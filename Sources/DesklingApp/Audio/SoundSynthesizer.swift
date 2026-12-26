import AVFoundation
import DesklingCore
import Foundation

/// Zero-dependency procedural sound synthesizer using AVAudioEngine.
/// Generates soft, charming, non-intrusive sounds (boing jumps, tiny footsteps, munches, chirps, splash).
@MainActor
final class SoundSynthesizer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var isStarted = false
    private var lastPlayedTime: TimeInterval = 0

    var isEnabled: Bool = true
    var volume: Float = 0.45 {
        didSet {
            player.volume = max(0, min(1, volume))
        }
    }

    init() {
        let sampleRate: Double = 44100
        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        player.volume = volume
    }

    func play(_ cue: SoundCue) {
        guard isEnabled, volume > 0.01 else { return }

        // Prevent sound spam when multiple buddies act simultaneously
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastPlayedTime < 0.06 { return }
        lastPlayedTime = now

        ensureEngineRunning()
        guard isStarted else { return }

        guard let buffer = synthesizeBuffer(for: cue) else { return }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    private func ensureEngineRunning() {
        guard !isStarted else { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            isStarted = false
        }
    }

    private func synthesizeBuffer(for cue: SoundCue) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate

        switch cue {
        case .step(let species):
            return makeTone(duration: 0.032, startFreq: species.basePitchHz * 0.45, endFreq: species.basePitchHz * 0.30, amp: 0.09, noiseMix: 0.25, sampleRate: sr)

        case .jump(let species):
            return makeTone(duration: 0.14, startFreq: species.basePitchHz * 0.65, endFreq: species.basePitchHz * 1.45, amp: 0.24, noiseMix: 0.0, sampleRate: sr)

        case .land(let species):
            return makeTone(duration: 0.075, startFreq: species.basePitchHz * 0.55, endFreq: species.basePitchHz * 0.22, amp: 0.16, noiseMix: 0.15, sampleRate: sr)

        case .parachuteOpen:
            return makeTone(duration: 0.18, startFreq: 320, endFreq: 760, amp: 0.18, noiseMix: 0.40, sampleRate: sr)

        case .munch(let species):
            return makeTone(duration: 0.065, startFreq: species.basePitchHz * 0.85, endFreq: species.basePitchHz * 0.45, amp: 0.16, noiseMix: 0.55, sampleRate: sr)

        case .bathroomSplash:
            return makeTone(duration: 0.22, startFreq: 640, endFreq: 340, amp: 0.14, noiseMix: 0.65, sampleRate: sr)

        case .happyChirp(let species):
            return makeDoubleChirp(baseFreq: species.basePitchHz, sampleRate: sr)

        case .wave(let species):
            return makeDoubleChirp(baseFreq: species.basePitchHz * 1.12, sampleRate: sr)

        case .sleepyYawn:
            return makeTone(duration: 0.32, startFreq: 480, endFreq: 260, amp: 0.12, noiseMix: 0.05, sampleRate: sr)

        case .grab:
            return makeTone(duration: 0.09, startFreq: 420, endFreq: 690, amp: 0.20, noiseMix: 0.0, sampleRate: sr)

        case .chaiSip:
            return makeTone(duration: 0.16, startFreq: 380, endFreq: 540, amp: 0.14, noiseMix: 0.35, sampleRate: sr)

        case .discoBeat:
            return makeDoubleChirp(baseFreq: 660, sampleRate: sr)

        case .paintPop:
            return makeTone(duration: 0.055, startFreq: 540, endFreq: 860, amp: 0.14, noiseMix: 0.10, sampleRate: sr)

        case .fishCatch:
            return makeDoubleChirp(baseFreq: 780, sampleRate: sr)

        case .tripBoing:
            return makeTone(duration: 0.19, startFreq: 520, endFreq: 210, amp: 0.22, noiseMix: 0.05, sampleRate: sr)

        case .pushupPop:
            return makeTone(duration: 0.06, startFreq: 290, endFreq: 390, amp: 0.11, noiseMix: 0.10, sampleRate: sr)

        case .popShot:
            return makeTone(duration: 0.08, startFreq: 720, endFreq: 1180, amp: 0.18, noiseMix: 0.20, sampleRate: sr)

        case .parachutePop:
            return makeTone(duration: 0.14, startFreq: 480, endFreq: 120, amp: 0.26, noiseMix: 0.72, sampleRate: sr)

        case .wrestlePow:
            return makeTone(duration: 0.12, startFreq: 310, endFreq: 140, amp: 0.24, noiseMix: 0.55, sampleRate: sr)

        case .splashSwim:
            return makeTone(duration: 0.24, startFreq: 520, endFreq: 840, amp: 0.16, noiseMix: 0.58, sampleRate: sr)

        case .portalWhoosh:
            return makeTone(duration: 0.26, startFreq: 260, endFreq: 980, amp: 0.20, noiseMix: 0.25, sampleRate: sr)

        case .chatBlip(let species):
            return makeDoubleChirp(baseFreq: species.basePitchHz * 1.05, sampleRate: sr)
        }
    }

    private func makeTone(
        duration: Double,
        startFreq: Double,
        endFreq: Double,
        amp: Float,
        noiseMix: Float,
        sampleRate: Double
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let data = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount

        var phase: Double = 0
        for i in 0..<Int(frameCount) {
            let t = Double(i) / Double(frameCount)
            let freq = startFreq + (endFreq - startFreq) * t
            phase += (2.0 * .pi * freq) / sampleRate
            let envelope = Float(sin(.pi * pow(t, 0.7)))
            let sine = Float(sin(phase))
            let noise = Float.random(in: -1...1)
            let mixed = sine * (1.0 - noiseMix) + noise * noiseMix
            data[i] = mixed * amp * envelope
        }
        return buffer
    }

    private func makeDoubleChirp(baseFreq: Double, sampleRate: Double) -> AVAudioPCMBuffer? {
        let duration = 0.20
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let data = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount

        var phase: Double = 0
        for i in 0..<Int(frameCount) {
            let t = Double(i) / Double(frameCount)
            let noteFreq = t < 0.45 ? baseFreq : (t > 0.55 ? baseFreq * 1.26 : 0)
            let localT = t < 0.45 ? (t / 0.45) : (t > 0.55 ? (t - 0.55) / 0.45 : 0)
            if noteFreq > 0 {
                phase += (2.0 * .pi * noteFreq) / sampleRate
                let env = Float(sin(.pi * localT))
                data[i] = Float(sin(phase)) * 0.20 * env
            } else {
                data[i] = 0
            }
        }
        return buffer
    }
}
