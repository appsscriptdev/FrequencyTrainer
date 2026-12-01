import Foundation
import AVFoundation
import Combine

// MARK: - Biquad Filter Coefficients & State

struct BiquadCoefficients: Equatable, Sendable {
    var b0: Double = 1.0
    var b1: Double = 0.0
    var b2: Double = 0.0
    var a1: Double = 0.0
    var a2: Double = 0.0

    /// Robert Bristow-Johnson (RBJ) Peaking Parametric EQ Filter
    nonisolated static func peakingEQ(frequency: Double, sampleRate: Double, q: Double, dbGain: Double) -> BiquadCoefficients {
        let clampedF = max(20.0, min(sampleRate * 0.45, frequency))
        let clampedQ = max(0.25, min(20.0, q))
        let A = pow(10.0, dbGain / 40.0)
        let w0 = 2.0 * Double.pi * clampedF / sampleRate
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * clampedQ)

        let a0 = 1.0 + alpha / A
        return BiquadCoefficients(
            b0: (1.0 + alpha * A) / a0,
            b1: (-2.0 * cosW0) / a0,
            b2: (1.0 - alpha * A) / a0,
            a1: (-2.0 * cosW0) / a0,
            a2: (1.0 - alpha / A) / a0
        )
    }

    /// Robert Bristow-Johnson (RBJ) Band-Pass Filter (constant 0 dB peak gain)
    nonisolated static func bandPass(frequency: Double, sampleRate: Double, q: Double) -> BiquadCoefficients {
        let clampedF = max(20.0, min(sampleRate * 0.45, frequency))
        let clampedQ = max(0.5, min(25.0, q))
        let w0 = 2.0 * Double.pi * clampedF / sampleRate
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * clampedQ)

        let a0 = 1.0 + alpha
        return BiquadCoefficients(
            b0: alpha / a0,
            b1: 0.0,
            b2: -alpha / a0,
            a1: (-2.0 * cosW0) / a0,
            a2: (1.0 - alpha) / a0
        )
    }

    /// Analytical magnitude response in dB at a given query frequency
    nonisolated func magnitudeDB(at queryFrequency: Double, sampleRate: Double = 48000.0) -> Double {
        let w = 2.0 * Double.pi * queryFrequency / sampleRate
        let cosW = cos(w)
        let cos2W = cos(2.0 * w)
        let sinW = sin(w)
        let sin2W = sin(2.0 * w)

        let numReal = b0 + b1 * cosW + b2 * cos2W
        let numImag = -(b1 * sinW + b2 * sin2W)
        let denReal = 1.0 + a1 * cosW + a2 * cos2W
        let denImag = -(a1 * sinW + a2 * sin2W)

        let numMagSq = numReal * numReal + numImag * numImag
        let denMagSq = max(1e-12, denReal * denReal + denImag * denImag)
        let mag = sqrt(numMagSq / denMagSq)
        return 20.0 * log10(max(1e-6, mag))
    }
}

struct BiquadState: Sendable {
    var x1: Double = 0.0
    var x2: Double = 0.0
    var y1: Double = 0.0
    var y2: Double = 0.0

    nonisolated mutating func process(_ x: Double, coeffs: BiquadCoefficients) -> Double {
        let y = coeffs.b0 * x + coeffs.b1 * x1 + coeffs.b2 * x2 - coeffs.a1 * y1 - coeffs.a2 * y2
        x2 = x1
        x1 = x
        y2 = y1
        y1 = y
        return y
    }

    nonisolated mutating func reset() {
        x1 = 0; x2 = 0; y1 = 0; y2 = 0
    }
}

// MARK: - Paul Kellet Pink Noise Filter State

struct PinkNoiseState: Sendable {
    var b0: Double = 0.0
    var b1: Double = 0.0
    var b2: Double = 0.0
    var b3: Double = 0.0
    var b4: Double = 0.0
    var b5: Double = 0.0
    var b6: Double = 0.0
    var rngState: UInt64 = 0x853C49E6748FEA9B

    /// Fast xorshift64* PRNG for real-time audio thread (no allocation or lock)
    nonisolated mutating func nextWhiteNoise() -> Double {
        var x = rngState
        x ^= x >> 12
        x ^= x << 25
        x ^= x >> 27
        rngState = x
        let multiplied = x &* 0x2545F4914F6CDD1D
        let normalized = Double(multiplied >> 11) * (1.0 / 9007199254740992.0)
        return normalized * 2.0 - 1.0
    }

    nonisolated mutating func nextPinkSample() -> Double {
        let white = nextWhiteNoise()
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        let pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362
        b6 = white * 0.115926
        return pink * 0.045
    }
}

// MARK: - Audition Source (Target vs. User Guess vs. Flat Reference)

enum AuditionSource: String, CaseIterable, Identifiable, Sendable {
    case target = "Target Frequency"
    case userGuess = "Your Guess"
    case flatPinkReference = "Flat Pink (Bypass)"

    var id: String { rawValue }
}

// MARK: - Real-Time Render Parameters & Non-Isolated Thread-Safe Box

struct DSPRenderParameters: Sendable {
    var isPlaying: Bool = false
    var activeFrequency: Double = 1000.0
    var signalMode: SignalMode = .pureSine
    var eqBoostDB: Double = 8.0
    var filterQ: Double = 3.0
    var isEQBypassed: Bool = false
    var masterVolume: Double = 0.70
}

/// Non-isolated thread-safe container shared between @MainActor UI and CoreAudio real-time IOThread.
/// Prevents @MainActor isolation assertions on the real-time audio render thread.
final class DSPParameterBox: @unchecked Sendable {
    private let lock = NSLock()
    private var params = DSPRenderParameters()

    nonisolated init() {}

    nonisolated func update(_ newParams: DSPRenderParameters) {
        lock.lock()
        params = newParams
        lock.unlock()
    }

    nonisolated func snapshot() -> DSPRenderParameters {
        lock.lock()
        let copy = params
        lock.unlock()
        return copy
    }
}

// MARK: - AudioEngineManager

@MainActor
final class AudioEngineManager: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var isEQBypassed: Bool = false
    @Published var masterVolume: Double = 0.70 {
        didSet { syncParameters() }
    }
    @Published var currentAuditionSource: AuditionSource = .target
    @Published var currentOutputLevel: Double = 0.0

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private let paramBox = DSPParameterBox()

    private var targetFrequency: Double = 1000.0
    private var guessedFrequency: Double = 1000.0
    private var signalMode: SignalMode = .pureSine
    private var eqBoostDB: Double = 8.0
    private var filterQ: Double = 3.0
    private var sampleRate: Double = 48000.0

    init() {
        setupAudioSessionIfNeeded()
        observeAudioEngineNotifications()
    }

    private func setupAudioSessionIfNeeded() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            // Use .playback with .default mode so audio plays even if the iPhone Silent switch is on,
            // avoiding OSStatus -50 caused by combining .playback with .measurement mode.
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Non-fatal in simulator or restricted environment
        }
        #endif
    }

    private func observeAudioEngineNotifications() {
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                let wasPlaying = self.isPlaying
                self.teardownEngine()
                if wasPlaying {
                    self.startPlayback()
                }
            }
        }
    }

    private func teardownEngine() {
        if let engine = engine {
            engine.stop()
            if let node = sourceNode {
                engine.detach(node)
            }
        }
        sourceNode = nil
        engine = nil
    }

    func configure(
        targetFrequency: Double,
        guessedFrequency: Double,
        signalMode: SignalMode,
        eqBoostDB: Double,
        filterQ: Double
    ) {
        self.targetFrequency = targetFrequency
        self.guessedFrequency = guessedFrequency
        self.signalMode = signalMode
        self.eqBoostDB = eqBoostDB
        self.filterQ = filterQ
        syncParameters()
    }

    func updateGuessedFrequency(_ hz: Double) {
        self.guessedFrequency = hz
        if currentAuditionSource == .userGuess {
            syncParameters()
        }
    }

    func setAuditionSource(_ source: AuditionSource) {
        currentAuditionSource = source
        isEQBypassed = (source == .flatPinkReference)
        syncParameters()
    }

    func toggleEQBypass() {
        isEQBypassed.toggle()
        if isEQBypassed {
            currentAuditionSource = .flatPinkReference
        } else if currentAuditionSource == .flatPinkReference {
            currentAuditionSource = .target
        }
        syncParameters()
    }

    func startPlayback() {
        setupAudioSessionIfNeeded()
        ensureEngineRunning()
        isPlaying = true
        syncParameters()
    }

    func stopPlayback() {
        isPlaying = false
        syncParameters()
    }

    func togglePlayback() {
        if isPlaying {
            stopPlayback()
        } else {
            startPlayback()
        }
    }

    private func syncParameters() {
        let freq: Double
        switch currentAuditionSource {
        case .target, .flatPinkReference:
            freq = targetFrequency
        case .userGuess:
            freq = guessedFrequency
        }

        let snapshot = DSPRenderParameters(
            isPlaying: isPlaying,
            activeFrequency: max(20.0, min(20000.0, freq)),
            signalMode: signalMode,
            eqBoostDB: eqBoostDB,
            filterQ: filterQ,
            isEQBypassed: isEQBypassed,
            masterVolume: masterVolume
        )

        paramBox.update(snapshot)
    }

    private func ensureEngineRunning() {
        if let engine = engine, engine.isRunning {
            return
        }

        teardownEngine()

        let newEngine = AVAudioEngine()
        let outputFormat = newEngine.outputNode.inputFormat(forBus: 0)
        let hwSampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 48000.0
        self.sampleRate = hwSampleRate

        guard let format = AVAudioFormat(standardFormatWithSampleRate: hwSampleRate, channels: 2) else {
            return
        }

        let node = Self.makeSourceNode(
            format: format,
            hwSampleRate: hwSampleRate,
            initialFrequency: targetFrequency,
            paramBox: paramBox
        )

        newEngine.attach(node)
        newEngine.connect(node, to: newEngine.mainMixerNode, format: format)

        do {
            try newEngine.start()
            self.engine = newEngine
            self.sourceNode = node
        } catch {
            // Engine failed to start
        }
    }

    /// Non-isolated factory so the real-time render block never inherits @MainActor isolation
    /// and never captures @MainActor `self`.
    nonisolated private static func makeSourceNode(
        format: AVAudioFormat,
        hwSampleRate: Double,
        initialFrequency: Double,
        paramBox: DSPParameterBox
    ) -> AVAudioSourceNode {
        var phase: Double = 0.0
        var smoothedFreq: Double = initialFrequency
        var smoothedGain: Double = 0.0
        var smoothedBypassMix: Double = 0.0
        var pinkL = PinkNoiseState(rngState: 0x853C49E6748FEA9B)
        var pinkR = PinkNoiseState(rngState: 0xDA3E39CB94B95BDB)
        var biquad1L = BiquadState()
        var biquad2L = BiquadState()
        var biquad1R = BiquadState()
        var biquad2R = BiquadState()

        var cachedFreq: Double = -1
        var cachedQ: Double = -1
        var cachedBoost: Double = -1
        var cachedMode: SignalMode = .pureSine
        var coeffs = BiquadCoefficients()

        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let params = paramBox.snapshot()

            let targetAmp = params.isPlaying ? params.masterVolume : 0.0
            let freqSmoothFactor = 0.003
            let ampSmoothFactor = 0.004
            let bypassTarget = params.isEQBypassed ? 1.0 : 0.0

            for frame in 0..<Int(frameCount) {
                smoothedFreq += (params.activeFrequency - smoothedFreq) * freqSmoothFactor
                smoothedGain += (targetAmp - smoothedGain) * ampSmoothFactor
                smoothedBypassMix += (bypassTarget - smoothedBypassMix) * ampSmoothFactor

                if smoothedGain < 0.00001 && !params.isPlaying {
                    if ablPointer.count >= 2 {
                        for buffer in ablPointer {
                            let samples = buffer.mData?.assumingMemoryBound(to: Float.self)
                            samples?[frame] = 0.0
                        }
                    } else if let buffer = ablPointer.first,
                              let samples = buffer.mData?.assumingMemoryBound(to: Float.self) {
                        let channels = max(1, Int(buffer.mNumberChannels))
                        for ch in 0..<channels {
                            samples[frame * channels + ch] = 0.0
                        }
                    }
                    continue
                }

                if abs(smoothedFreq - cachedFreq) > 0.25 ||
                    abs(params.filterQ - cachedQ) > 0.01 ||
                    abs(params.eqBoostDB - cachedBoost) > 0.05 ||
                    params.signalMode != cachedMode {
                    cachedFreq = smoothedFreq
                    cachedQ = params.filterQ
                    cachedBoost = params.eqBoostDB
                    cachedMode = params.signalMode

                    switch params.signalMode {
                    case .parametricEQPinkNoise:
                        coeffs = BiquadCoefficients.peakingEQ(
                            frequency: smoothedFreq,
                            sampleRate: hwSampleRate,
                            q: params.filterQ,
                            dbGain: params.eqBoostDB
                        )
                    case .bandpassPinkNoise:
                        coeffs = BiquadCoefficients.bandPass(
                            frequency: smoothedFreq,
                            sampleRate: hwSampleRate,
                            q: params.filterQ
                        )
                    case .pureSine, .sineInPinkNoise:
                        break
                    }
                }

                let phaseIncrement = 2.0 * Double.pi * smoothedFreq / hwSampleRate
                phase += phaseIncrement
                if phase >= 2.0 * Double.pi {
                    phase -= 2.0 * Double.pi
                }
                let sineSample = sin(phase)

                var outL: Double = 0.0
                var outR: Double = 0.0

                switch params.signalMode {
                case .pureSine:
                    let loudnessTrim: Double
                    if smoothedFreq < 80 {
                        loudnessTrim = 0.55
                    } else if smoothedFreq > 3000 {
                        loudnessTrim = 0.28
                    } else {
                        loudnessTrim = 0.38
                    }
                    outL = sineSample * loudnessTrim
                    outR = outL

                case .bandpassPinkNoise:
                    let rawL = pinkL.nextPinkSample()
                    let rawR = pinkR.nextPinkSample()
                    let stage1L = biquad1L.process(rawL, coeffs: coeffs)
                    let stage2L = biquad2L.process(stage1L, coeffs: coeffs)
                    let stage1R = biquad1R.process(rawR, coeffs: coeffs)
                    let stage2R = biquad2R.process(stage1R, coeffs: coeffs)

                    let makeupGain = min(14.0, max(3.5, sqrt(params.filterQ) * 3.8))
                    outL = stage2L * makeupGain
                    outR = stage2R * makeupGain

                case .parametricEQPinkNoise:
                    let rawL = pinkL.nextPinkSample() * 0.85
                    let rawR = pinkR.nextPinkSample() * 0.85
                    let eqL = biquad1L.process(rawL, coeffs: coeffs)
                    let eqR = biquad1R.process(rawR, coeffs: coeffs)

                    let trim = pow(10.0, -params.eqBoostDB / 55.0)
                    outL = (eqL * trim) * (1.0 - smoothedBypassMix) + rawL * smoothedBypassMix
                    outR = (eqR * trim) * (1.0 - smoothedBypassMix) + rawR * smoothedBypassMix

                case .sineInPinkNoise:
                    let rawL = pinkL.nextPinkSample() * 0.80
                    let rawR = pinkR.nextPinkSample() * 0.80
                    let sineLinear = 0.045 * pow(10.0, (params.eqBoostDB - 2.0) / 14.0)
                    let activeSine = sineSample * sineLinear * (1.0 - smoothedBypassMix)
                    outL = rawL + activeSine
                    outR = rawR + activeSine
                }

                let finalL = Float(tanh(outL * smoothedGain))
                let finalR = Float(tanh(outR * smoothedGain))

                if ablPointer.count >= 2 {
                    let bufL = ablPointer[0].mData?.assumingMemoryBound(to: Float.self)
                    let bufR = ablPointer[1].mData?.assumingMemoryBound(to: Float.self)
                    bufL?[frame] = finalL
                    bufR?[frame] = finalR
                } else if let buffer = ablPointer.first,
                          let samples = buffer.mData?.assumingMemoryBound(to: Float.self) {
                    let channels = max(1, Int(buffer.mNumberChannels))
                    if channels >= 2 {
                        samples[frame * channels] = finalL
                        samples[frame * channels + 1] = finalR
                    } else {
                        samples[frame] = (finalL + finalR) * 0.5
                    }
                }
            }

            return noErr
        }
    }
}
