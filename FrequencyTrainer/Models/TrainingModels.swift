import Foundation

// MARK: - Signal Mode

enum SignalMode: String, Codable, CaseIterable, Identifiable {
    case pureSine = "Pure Sine Wave"
    case bandpassPinkNoise = "Band-Pass Pink Noise"
    case parametricEQPinkNoise = "Pink Noise (Parametric EQ Boost)"
    case sineInPinkNoise = "Sine Embedded in Pink Noise"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .pureSine: return "Sine Wave"
        case .bandpassPinkNoise: return "Band-Pass Pink"
        case .parametricEQPinkNoise: return "Pink Noise + EQ"
        case .sineInPinkNoise: return "Sine + Pink Noise"
        }
    }

    var iconName: String {
        switch self {
        case .pureSine: return "waveform.path"
        case .bandpassPinkNoise: return "waveform.badge.magnifyingglass"
        case .parametricEQPinkNoise: return "slider.vertical.3"
        case .sineInPinkNoise: return "waveform"
        }
    }

    var supportsABComparison: Bool {
        switch self {
        case .parametricEQPinkNoise, .sineInPinkNoise:
            return true
        case .pureSine, .bandpassPinkNoise:
            return false
        }
    }

    var descriptionText: String {
        switch self {
        case .pureSine:
            return "Fundamental pure sine wave tone at the target frequency."
        case .bandpassPinkNoise:
            return "Isolated frequency band of pink noise centered at the target Hz."
        case .parametricEQPinkNoise:
            return "Full-spectrum pink noise with a bell EQ boost at the target frequency. Use A/B to compare with flat pink noise."
        case .sineInPinkNoise:
            return "Subtle sine wave tone blended into a full-spectrum pink noise bed at a controlled dB boost."
        }
    }
}

// MARK: - Training Mode Selection

enum TrainingModeSelection: String, Codable, CaseIterable, Identifiable {
    case adaptive = "Dynamic Adaptive (Sine → Pink Noise → Subtle 2-3 dB Boost)"
    case pureSineOnly = "Practice: Pure Sine Only"
    case pinkNoiseEQOnly = "Practice: Pink Noise EQ Only"
    case bandpassPinkOnly = "Practice: Band-Pass Pink Noise Only"

    var id: String { rawValue }
}

// MARK: - Frequency Band Classification

enum AudioFrequencyBand: String, Codable, CaseIterable, Identifiable {
    case subBass = "Sub-Bass"
    case bass = "Bass"
    case lowMids = "Low Mids"
    case mids = "Mids"
    case upperMids = "Upper Mids"
    case presence = "Presence"
    case brilliance = "Brilliance / Air"

    var id: String { rawValue }

    var rangeDescription: String {
        switch self {
        case .subBass: return "20 – 60 Hz"
        case .bass: return "60 – 250 Hz"
        case .lowMids: return "250 – 500 Hz"
        case .mids: return "500 Hz – 2 kHz"
        case .upperMids: return "2 – 4 kHz"
        case .presence: return "4 – 6 kHz"
        case .brilliance: return "6 – 20 kHz"
        }
    }

    var frequencyRange: ClosedRange<Double> {
        switch self {
        case .subBass: return 20...60
        case .bass: return 60...250
        case .lowMids: return 250...500
        case .mids: return 500...2000
        case .upperMids: return 2000...4000
        case .presence: return 4000...6000
        case .brilliance: return 6000...20000
        }
    }

    static func band(for frequency: Double) -> AudioFrequencyBand {
        switch frequency {
        case ..<60: return .subBass
        case 60..<250: return .bass
        case 250..<500: return .lowMids
        case 500..<2000: return .mids
        case 2000..<4000: return .upperMids
        case 4000..<6000: return .presence
        default: return .brilliance
        }
    }
}

// MARK: - Frequency Granularity

enum FrequencyResolution: String, Codable {
    case isoOctave = "ISO 1/1 Octave Centers"
    case isoHalfOctave = "ISO 1/2 Octave Centers"
    case isoThirdOctave = "ISO 1/3 Octave Centers"
    case stepped10Hz = "Fine Stepped (10 Hz)"
    case continuous1Hz = "Continuous (1 Hz Resolution)"
}

// MARK: - Dynamic Difficulty Configuration

struct DifficultyProfile: Codable, Equatable {
    /// Continuous difficulty score from 1.0 (easiest) to 10.0 (hardest)
    var difficultyScore: Double

    var levelNumber: Int {
        max(1, min(10, Int( difficultyScore.rounded() )))
    }

    var levelTitle: String {
        switch levelNumber {
        case 1: return "Level 1 • Studio Intern (Pure Sine Octave)"
        case 2: return "Level 2 • Assistant Engineer (Pure Sine 1/2 Oct)"
        case 3: return "Level 3 • Live Sound Tech (Sine & Band-Pass Pink)"
        case 4: return "Level 4 • FOH Engineer (Pink Noise +10 dB EQ)"
        case 5: return "Level 5 • Mix Assistant (Pink Noise +8 dB EQ)"
        case 6: return "Level 6 • Mix Engineer (Pink Noise +6 dB EQ)"
        case 7: return "Level 7 • Senior Mix Engineer (+4.5 dB Subtle EQ)"
        case 8: return "Level 8 • Mastering Assistant (+3.5 dB Narrow EQ)"
        case 9: return "Level 9 • Mastering Engineer (+2.5 dB Micro Boost)"
        case 10: return "Level 10 • Golden Ears (+2.0 dB Ultra-Subtle)"
        default: return "Level \(levelNumber)"
        }
    }

    var shortRankName: String {
        switch levelNumber {
        case 1: return "Studio Intern"
        case 2: return "Assistant Tech"
        case 3: return "Live Sound Tech"
        case 4: return "FOH Engineer"
        case 5: return "Mix Assistant"
        case 6: return "Mix Engineer"
        case 7: return "Senior Mixer"
        case 8: return "Mastering Tech"
        case 9: return "Mastering Pro"
        case 10: return "Golden Ears"
        default: return "Engineer"
        }
    }

    var signalMixSummary: String {
        switch levelNumber {
        case 1, 2:
            return "100% Pure Sine Waves"
        case 3:
            return "50% Sine • 50% Band-Pass Pink Noise"
        case 4:
            return "Band-Pass & Pink Noise EQ (+\(String(format: "%.1f", eqBoostDB)) dB)"
        case 5, 6:
            return "Pink Noise EQ & Sine-in-Noise (+\(String(format: "%.1f", eqBoostDB)) dB)"
        case 7, 8:
            return "Narrow Pink Noise EQ & Sine-in-Noise (+\(String(format: "%.1f", eqBoostDB)) dB)"
        default:
            return "Micro Boost Pink Noise & Masked Sine (+\(String(format: "%.1f", eqBoostDB)) dB)"
        }
    }

    /// EQ Boost in dB for Parametric EQ Pink Noise or Sine-in-Pink-Noise modes.
    /// Scales dynamically from +10.0 dB at easier levels down to +2.0 dB at Level 10.
    var eqBoostDB: Double {
        let clamped = max(1.0, min(10.0, difficultyScore))
        // At difficulty 1..3: 10 dB -> 9 dB
        // At difficulty 4..10: smoothly interpolates from 9.5 dB down to 2.0 dB
        let normalized = (clamped - 1.0) / 9.0 // 0.0 to 1.0
        let boost = 10.0 - (normalized * 8.0)  // 10.0 dB down to 2.0 dB
        return (boost * 10).rounded() / 10.0
    }

    /// Filter Q factor (bandwidth sharpness)
    var filterQ: Double {
        let clamped = max(1.0, min(10.0, difficultyScore))
        switch clamped {
        case ..<3.0: return 2.5
        case 3.0..<6.0: return 3.0
        case 6.0..<8.5: return 4.0
        default: return 5.0
        }
    }

    /// Frequency resolution for target generation
    var resolution: FrequencyResolution {
        switch levelNumber {
        case 1: return .isoOctave
        case 2: return .isoHalfOctave
        case 3, 4, 5: return .isoThirdOctave
        case 6, 7: return .stepped10Hz
        default: return .continuous1Hz
        }
    }

    /// Active frequency span (expands toward full 20 Hz - 20 kHz as difficulty rises)
    var frequencyRange: ClosedRange<Double> {
        switch levelNumber {
        case 1: return 63...8000
        case 2: return 50...10000
        case 3, 4: return 40...12500
        case 5, 6: return 31.5...15000
        case 7, 8: return 25...16500
        default: return 20...18500
        }
    }

    /// Octave error threshold considered "on-target" for this difficulty level
    var targetOctaveTolerance: Double {
        let clamped = max(1.0, min(10.0, difficultyScore))
        // Starts around 0.45 octaves (~1/2 octave) at Level 1, tightens to 0.12 octaves at Level 10
        return max(0.10, 0.48 - (clamped - 1.0) * 0.04)
    }

    /// Dynamically selects the next SignalMode based on current difficulty and user's mode preference
    func selectSignalMode(preference: TrainingModeSelection, pitchIndex: Int) -> SignalMode {
        switch preference {
        case .pureSineOnly:
            return .pureSine
        case .pinkNoiseEQOnly:
            return .parametricEQPinkNoise
        case .bandpassPinkOnly:
            return .bandpassPinkNoise
        case .adaptive:
            // Easiest levels (1-2): Pure Sine waves
            // Mid-early levels (3-4): Transition into Band-Pass Pink Noise & high-boost (+8..10 dB) Parametric EQ Pink Noise
            // Mid-high levels (5-7): Mostly Parametric EQ Pink Noise (+4.5..8 dB) with occasional Sine-in-Pink-Noise
            // Hardest levels (8-10): Subtle 2-3 dB EQ boosts on Pink Noise and subtle 2-3 dB Sine-in-Pink-Noise
            switch levelNumber {
            case 1, 2:
                return .pureSine
            case 3:
                return (pitchIndex % 2 == 0) ? .pureSine : .bandpassPinkNoise
            case 4:
                let cycle: [SignalMode] = [.bandpassPinkNoise, .parametricEQPinkNoise, .pureSine, .parametricEQPinkNoise]
                return cycle[pitchIndex % cycle.count]
            case 5, 6:
                let cycle: [SignalMode] = [.parametricEQPinkNoise, .parametricEQPinkNoise, .bandpassPinkNoise, .sineInPinkNoise]
                return cycle[pitchIndex % cycle.count]
            case 7, 8:
                let cycle: [SignalMode] = [.parametricEQPinkNoise, .sineInPinkNoise, .parametricEQPinkNoise]
                return cycle[pitchIndex % cycle.count]
            default: // Levels 9 - 10: Subtle 2-3 dB boosts
                return (pitchIndex % 2 == 0) ? .parametricEQPinkNoise : .sineInPinkNoise
            }
        }
    }
}

// MARK: - Pitch Attempt & Grading

struct PitchAttempt: Identifiable, Codable, Equatable {
    let id: UUID
    let pitchNumber: Int // 1 through 25
    let targetFrequency: Double
    let guessedFrequency: Double
    let signalMode: SignalMode
    let eqBoostDB: Double
    let filterQ: Double
    let difficultyLevel: Int
    let timestamp: Date

    /// Signed difference in Hz (guessed - target)
    var signedHzDelta: Double {
        guessedFrequency - targetFrequency
    }

    /// Absolute difference in Hz (|guessed - target|)
    var absHzDelta: Double {
        abs(guessedFrequency - targetFrequency)
    }

    /// Signed octave error: log2(guessed / target)
    var signedOctaveDelta: Double {
        guard targetFrequency > 0, guessedFrequency > 0 else { return 0 }
        return log2(guessedFrequency / targetFrequency)
    }

    /// Absolute octave error: |log2(guessed / target)|
    var absOctaveDelta: Double {
        abs(signedOctaveDelta)
    }

    /// Error in musical cents (1200 cents = 1 octave)
    var absCentsDelta: Double {
        absOctaveDelta * 1200.0
    }

    /// Percentage error relative to the target frequency: |guessed - target| / target * 100
    var percentageError: Double {
        guard targetFrequency > 0 else { return 0 }
        return (absHzDelta / targetFrequency) * 100.0
    }

    /// Frequency band of the target pitch
    var frequencyBand: AudioFrequencyBand {
        AudioFrequencyBand.band(for: targetFrequency)
    }

    /// Score from 0 to 100 based on logarithmic octave accuracy
    /// - 0.00 octaves error = 100 pts
    /// - 1/6 octave (~12% Hz error) = ~92 pts (A/A+)
    /// - 1/3 octave (~26% Hz error) = ~82 pts (B+)
    /// - 1/2 octave (~41% Hz error) = ~72 pts (C)
    /// - 1.0 octave (100% Hz error) = ~45 pts (D/F)
    var score: Double {
        let oct = absOctaveDelta
        let rawScore = 100.0 * exp(-0.80 * pow(oct, 1.35))
        return max(0.0, min(100.0, (rawScore * 10).rounded() / 10.0))
    }

    var letterGrade: LetterGrade {
        LetterGrade.from(score: score)
    }

    var accuracyVerdict: String {
        switch absOctaveDelta {
        case ..<0.05: return "Spot On (Within 1/20 Octave)"
        case 0.05..<0.17: return "Excellent (Within 1/6 Octave)"
        case 0.17..<0.34: return "Good (Within 1/3 Octave)"
        case 0.34..<0.55: return "Fair (Within 1/2 Octave)"
        case 0.55..<1.0: return "Wide (Within 1 Octave)"
        default: return "Off Target (> 1 Octave)"
        }
    }
}

// MARK: - Letter Grade

enum LetterGrade: String, Codable, CaseIterable {
    case s = "S"
    case aPlus = "A+"
    case a = "A"
    case bPlus = "B+"
    case b = "B"
    case c = "C"
    case d = "D"
    case f = "F"

    static func from(score: Double) -> LetterGrade {
        switch score {
        case 96...100: return .s
        case 92..<96: return .aPlus
        case 86..<92: return .a
        case 80..<86: return .bPlus
        case 73..<80: return .b
        case 63..<73: return .c
        case 50..<63: return .d
        default: return .f
        }
    }

    var title: String {
        switch self {
        case .s: return "Golden Ears (Master)"
        case .aPlus: return "Mastering Grade"
        case .a: return "Lead Mix Engineer"
        case .bPlus: return "Pro Sound Engineer"
        case .b: return "Solid Studio Ear"
        case .c: return "Developing Ear"
        case .d: return "Needs Calibration"
        case .f: return "Keep Practicing"
        }
    }
}

// MARK: - 25-Pitch Session Summary

struct SessionSummary: Identifiable, Codable, Equatable {
    let id: UUID
    let completedAt: Date
    let attempts: [PitchAttempt]
    let startingDifficulty: Double
    let endingDifficulty: Double
    let trainingMode: TrainingModeSelection

    var totalPitches: Int { attempts.count }

    var averageScore: Double {
        guard !attempts.isEmpty else { return 0 }
        let sum = attempts.reduce(0.0) { $0 + $1.score }
        return (sum / Double(attempts.count) * 10).rounded() / 10.0
    }

    var averageHzDelta: Double {
        guard !attempts.isEmpty else { return 0 }
        let sum = attempts.reduce(0.0) { $0 + $1.absHzDelta }
        return (sum / Double(attempts.count) * 10).rounded() / 10.0
    }

    var averageOctaveDelta: Double {
        guard !attempts.isEmpty else { return 0 }
        let sum = attempts.reduce(0.0) { $0 + $1.absOctaveDelta }
        return (sum / Double(attempts.count) * 1000).rounded() / 1000.0
    }

    var averagePercentageError: Double {
        guard !attempts.isEmpty else { return 0 }
        let sum = attempts.reduce(0.0) { $0 + $1.percentageError }
        return (sum / Double(attempts.count) * 10).rounded() / 10.0
    }

    var overallGrade: LetterGrade {
        LetterGrade.from(score: averageScore)
    }

    var bestAttempt: PitchAttempt? {
        attempts.min(by: { $0.absOctaveDelta < $1.absOctaveDelta })
    }

    /// Breakdown of accuracy per frequency band
    func bandPerformance() -> [(band: AudioFrequencyBand, count: Int, avgOctaveDelta: Double, avgHzDelta: Double, avgScore: Double)] {
        AudioFrequencyBand.allCases.compactMap { band in
            let matches = attempts.filter { $0.frequencyBand == band }
            guard !matches.isEmpty else { return nil }
            let count = matches.count
            let oct = matches.reduce(0.0) { $0 + $1.absOctaveDelta } / Double(count)
            let hz = matches.reduce(0.0) { $0 + $1.absHzDelta } / Double(count)
            let sc = matches.reduce(0.0) { $0 + $1.score } / Double(count)
            return (band, count, oct, hz, sc)
        }
    }
}

// MARK: - Standard ISO Frequency Helpers

enum ISOFrequencies {
    /// Standard 1/1 Octave ISO center frequencies
    static let fullOctave: [Double] = [
        31.5, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000
    ]

    /// Standard 1/2 Octave center frequencies
    static let halfOctave: [Double] = [
        31.5, 45, 63, 90, 125, 180, 250, 355, 500, 710,
        1000, 1400, 2000, 2800, 4000, 5600, 8000, 11200, 16000
    ]

    /// Standard 1/3 Octave ISO center frequencies (20 Hz to 20 kHz)
    static let thirdOctave: [Double] = [
        20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160,
        200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600,
        2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000, 20000
    ]

    /// Generate a target frequency appropriate for the given DifficultyProfile, avoiding immediate repeats
    /// and respecting the hardware minimum frequency floor (e.g., 85-100 Hz when using internal speakers).
    static func generateTargetFrequency(
        for profile: DifficultyProfile,
        customRange: ClosedRange<Double>? = nil,
        hardwareMinFrequencyFloor: Double = 20.0,
        previousFrequency: Double? = nil
    ) -> Double {
        let activeRange = customRange ?? profile.frequencyRange
        let minF = max(20.0, max(hardwareMinFrequencyFloor, activeRange.lowerBound))
        let maxF = max(minF + 100.0, min(20000.0, activeRange.upperBound))

        func pickCandidate() -> Double {
            switch profile.resolution {
            case .isoOctave:
                let pool = fullOctave.filter { $0 >= minF && $0 <= maxF }
                return pool.randomElement() ?? 1000.0
            case .isoHalfOctave:
                let pool = halfOctave.filter { $0 >= minF && $0 <= maxF }
                return pool.randomElement() ?? 1000.0
            case .isoThirdOctave:
                let pool = thirdOctave.filter { $0 >= minF && $0 <= maxF }
                return pool.randomElement() ?? 1000.0
            case .stepped10Hz:
                // Logarithmic distribution across [minF, maxF], rounded to sensible Hz steps
                let logMin = log2(minF)
                let logMax = log2(maxF)
                let randomLog = Double.random(in: logMin...logMax)
                let raw = pow(2.0, randomLog)
                if raw < 200 {
                    return (raw / 5.0).rounded() * 5.0
                } else if raw < 2000 {
                    return (raw / 10.0).rounded() * 10.0
                } else {
                    return (raw / 50.0).rounded() * 50.0
                }
            case .continuous1Hz:
                let logMin = log2(minF)
                let logMax = log2(maxF)
                let randomLog = Double.random(in: logMin...logMax)
                return pow(2.0, randomLog).rounded()
            }
        }

        var candidate = pickCandidate()
        if let prev = previousFrequency {
            // Try up to 8 times to ensure at least 1/6 octave separation from the immediately previous pitch
            for _ in 0..<8 {
                if abs(log2(candidate / prev)) >= 0.16 {
                    break
                }
                candidate = pickCandidate()
            }
        }
        return max(20.0, min(20000.0, candidate))
    }

    /// Formats a frequency in Hz or kHz for clean UI display
    static func formatHz(_ hz: Double, includeUnit: Bool = true) -> String {
        let unit = includeUnit ? " Hz" : ""
        if hz < 100 {
            if hz.truncatingRemainder(dividingBy: 1) != 0 {
                return String(format: "%.1f%@", hz, unit)
            }
            return String(format: "%.0f%@", hz, unit)
        } else {
            return String(format: "%.0f%@", hz.rounded(), unit)
        }
    }

    /// Formats a frequency in compact kHz form (e.g., "1.25 kHz" or "250 Hz")
    static func formatCompact(_ hz: Double) -> String {
        if hz >= 1000 {
            let khz = hz / 1000.0
            if khz.truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.0f kHz", khz)
            } else if (khz * 10).truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.1f kHz", khz)
            } else {
                return String(format: "%.2f kHz", khz)
            }
        } else {
            return formatHz(hz)
        }
    }
}
