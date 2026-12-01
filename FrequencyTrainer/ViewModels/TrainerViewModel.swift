import Foundation
import SwiftUI
import Combine

@MainActor
final class TrainerViewModel: ObservableObject {
    // MARK: - Constants
    static let pitchesPerSession: Int = 25

    // MARK: - Dependencies
    let audioEngine: AudioEngineManager
    let outputDetector: AudioOutputDetector
    let tipJarManager: TipJarManager
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Navigation & Intro Screen State
    @Published var isShowingIntroScreen: Bool = true
    @Published var selectedIntroStartLevel: Int = 1

    // MARK: - Session State
    @Published var currentPitchIndex: Int = 1 // 1 ... 25
    @Published var targetFrequency: Double = 1000.0
    @Published var guessedFrequency: Double = 1000.0 {
        didSet {
            let clamped = max(20.0, min(20000.0, guessedFrequency))
            if abs(clamped - guessedFrequency) > 0.001 {
                guessedFrequency = clamped
                return
            }
            if !isEditingTextField {
                frequencyInputText = ISOFrequencies.formatHz(clamped, includeUnit: false)
            }
            audioEngine.updateGuessedFrequency(clamped)
        }
    }

    @Published var frequencyInputText: String = "1000"
    @Published var isEditingTextField: Bool = false

    @Published var currentSignalMode: SignalMode = .pureSine
    @Published var difficultyProfile: DifficultyProfile = DifficultyProfile(difficultyScore: 1.0)
    @Published var sessionStartingDifficulty: Double = 1.0
    @Published var lastDifficultyDelta: Double = 0.0

    @Published var trainingModeSelection: TrainingModeSelection = .adaptive {
        didSet {
            savePreferences()
            if !hasSubmittedCurrentPitch {
                refreshCurrentPitchSignalMode()
            }
        }
    }

    @Published var hasSubmittedCurrentPitch: Bool = false
    @Published var latestAttempt: PitchAttempt? = nil
    @Published var currentSessionAttempts: [PitchAttempt] = []
    @Published var completedSessionSummary: SessionSummary? = nil
    @Published var sessionHistory: [SessionSummary] = []

    // Custom frequency range constraints (default 20 Hz - 20,000 Hz)
    @Published var customMinFrequency: Double = 20.0
    @Published var customMaxFrequency: Double = 20000.0
    @Published var useCustomFrequencyLimits: Bool = false

    // UI Sheet / Navigation flags
    @Published var showingSessionSummary: Bool = false
    @Published var showingHistoryAndSettings: Bool = false

    private let historyStorageKey = "FrequencyTrainer.SessionHistory.v1"
    private let difficultyStorageKey = "FrequencyTrainer.DifficultyScore.v1"
    private let modeStorageKey = "FrequencyTrainer.TrainingMode.v1"

    init(
        audioEngine: AudioEngineManager? = nil,
        outputDetector: AudioOutputDetector? = nil,
        tipJarManager: TipJarManager? = nil
    ) {
        self.audioEngine = audioEngine ?? AudioEngineManager()
        self.outputDetector = outputDetector ?? AudioOutputDetector()
        self.tipJarManager = tipJarManager ?? TipJarManager()
        loadPersistedState()
        self.selectedIntroStartLevel = difficultyProfile.levelNumber

        // Forward outputDetector and tipJarManager updates so SwiftUI views redraw
        self.outputDetector.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        self.tipJarManager.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        prepareNewSession(keepDifficulty: true, autoPlay: false)
    }

    // MARK: - Intro Screen Actions

    func startChallengeFromIntro() {
        audioEngine.stopPlayback()
        outputDetector.refreshOutputRoute()
        setStartingDifficultyLevel(Double(selectedIntroStartLevel))
        isShowingIntroScreen = false
        prepareNewSession(keepDifficulty: true, autoPlay: true)
    }

    func returnToIntroScreen() {
        audioEngine.stopPlayback()
        outputDetector.refreshOutputRoute()
        selectedIntroStartLevel = difficultyProfile.levelNumber
        isShowingIntroScreen = true
    }

    func previewIntroLevelTone(level: Int) {
        let previewProfile = DifficultyProfile(difficultyScore: Double(level))
        let mode = previewProfile.selectSignalMode(preference: trainingModeSelection, pitchIndex: 0)
        if audioEngine.isPlaying {
            audioEngine.stopPlayback()
        } else {
            audioEngine.setAuditionSource(.target)
            audioEngine.configure(
                targetFrequency: 1000.0,
                guessedFrequency: 1000.0,
                signalMode: mode,
                eqBoostDB: previewProfile.eqBoostDB,
                filterQ: previewProfile.filterQ
            )
            audioEngine.startPlayback()
        }
    }

    // MARK: - Computed Rolling Telemetry

    /// Effective minimum frequency (Hz) taking into account internal speaker sub-bass guard
    var activeMinFrequencyHz: Double {
        let hwFloor = outputDetector.effectiveMinFrequencyFloor
        let levelFloor = difficultyProfile.frequencyRange.lowerBound
        if useCustomFrequencyLimits {
            return max(hwFloor, customMinFrequency)
        }
        return max(hwFloor, levelFloor)
    }

    /// Rolling average Hz delta in the current 25-pitch session
    var currentAverageHzDelta: Double {
        guard !currentSessionAttempts.isEmpty else { return 0 }
        let total = currentSessionAttempts.reduce(0.0) { $0 + $1.absHzDelta }
        return (total / Double(currentSessionAttempts.count) * 10).rounded() / 10.0
    }

    /// Rolling average octave error in the current 25-pitch session
    var currentAverageOctaveDelta: Double {
        guard !currentSessionAttempts.isEmpty else { return 0 }
        let total = currentSessionAttempts.reduce(0.0) { $0 + $1.absOctaveDelta }
        return (total / Double(currentSessionAttempts.count) * 1000).rounded() / 1000.0
    }

    /// Rolling average percentage error in the current 25-pitch session
    var currentAveragePercentError: Double {
        guard !currentSessionAttempts.isEmpty else { return 0 }
        let total = currentSessionAttempts.reduce(0.0) { $0 + $1.percentageError }
        return (total / Double(currentSessionAttempts.count) * 10).rounded() / 10.0
    }

    /// Current running average score (0 - 100) across attempts in this session
    var currentRunningScore: Double {
        guard !currentSessionAttempts.isEmpty else { return 100.0 }
        let total = currentSessionAttempts.reduce(0.0) { $0 + $1.score }
        return (total / Double(currentSessionAttempts.count) * 10).rounded() / 10.0
    }

    var currentRunningGrade: LetterGrade {
        LetterGrade.from(score: currentRunningScore)
    }

    /// Recent rolling window (last 5 pitches) octave delta driving the dynamic difficulty scaler
    var recentRollingOctaveDelta: Double {
        let window = currentSessionAttempts.suffix(5)
        guard !window.isEmpty else { return 0 }
        let sum = window.reduce(0.0) { $0 + $1.absOctaveDelta }
        return sum / Double(window.count)
    }

    // MARK: - Session Lifecycle

    func prepareNewSession(keepDifficulty: Bool = true, autoPlay: Bool = false) {
        audioEngine.stopPlayback()
        outputDetector.refreshOutputRoute()
        if !keepDifficulty {
            difficultyProfile = DifficultyProfile(difficultyScore: 1.0)
            selectedIntroStartLevel = 1
        }
        sessionStartingDifficulty = difficultyProfile.difficultyScore
        currentPitchIndex = 1
        currentSessionAttempts = []
        latestAttempt = nil
        completedSessionSummary = nil
        showingSessionSummary = false
        lastDifficultyDelta = 0.0
        generatePitch(autoPlay: autoPlay)
    }

    func generatePitch(autoPlay: Bool = true) {
        hasSubmittedCurrentPitch = false
        latestAttempt = nil
        outputDetector.refreshOutputRoute()

        let prevFreq = currentSessionAttempts.last?.targetFrequency
        let customRange: ClosedRange<Double>? = useCustomFrequencyLimits
            ? (min(customMinFrequency, customMaxFrequency - 100)...max(customMaxFrequency, customMinFrequency + 100))
            : nil

        targetFrequency = ISOFrequencies.generateTargetFrequency(
            for: difficultyProfile,
            customRange: customRange,
            hardwareMinFrequencyFloor: outputDetector.effectiveMinFrequencyFloor,
            previousFrequency: prevFreq
        )

        currentSignalMode = difficultyProfile.selectSignalMode(
            preference: trainingModeSelection,
            pitchIndex: currentPitchIndex
        )

        // Reset audition state to target
        audioEngine.setAuditionSource(.target)
        audioEngine.configure(
            targetFrequency: targetFrequency,
            guessedFrequency: guessedFrequency,
            signalMode: currentSignalMode,
            eqBoostDB: difficultyProfile.eqBoostDB,
            filterQ: difficultyProfile.filterQ
        )

        if autoPlay {
            audioEngine.startPlayback()
        }
    }

    private func refreshCurrentPitchSignalMode() {
        currentSignalMode = difficultyProfile.selectSignalMode(
            preference: trainingModeSelection,
            pitchIndex: currentPitchIndex
        )
        audioEngine.configure(
            targetFrequency: targetFrequency,
            guessedFrequency: guessedFrequency,
            signalMode: currentSignalMode,
            eqBoostDB: difficultyProfile.eqBoostDB,
            filterQ: difficultyProfile.filterQ
        )
    }

    // MARK: - Frequency Input Parsing & Nudging

    /// Parses user input string such as "1250", "1.25k", "1.25 kHz", "440 Hz"
    func applyTextFieldFrequency() {
        let cleaned = frequencyInputText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "hz", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespaces)

        var multiplier: Double = 1.0
        var numberPart = cleaned
        if cleaned.hasSuffix("k") {
            multiplier = 1000.0
            numberPart = String(cleaned.dropLast()).trimmingCharacters(in: .whitespaces)
        }

        if let value = Double(numberPart), value > 0 {
            let hz = max(20.0, min(20000.0, value * multiplier))
            isEditingTextField = false
            guessedFrequency = hz
            frequencyInputText = ISOFrequencies.formatHz(hz, includeUnit: false)
        } else {
            isEditingTextField = false
            frequencyInputText = ISOFrequencies.formatHz(guessedFrequency, includeUnit: false)
        }
    }

    func nudgeFrequencyByHz(_ deltaHz: Double) {
        isEditingTextField = false
        guessedFrequency = max(20.0, min(20000.0, (guessedFrequency + deltaHz).rounded()))
    }

    func nudgeFrequencyByOctaves(_ octaves: Double) {
        isEditingTextField = false
        let next = guessedFrequency * pow(2.0, octaves)
        guessedFrequency = max(20.0, min(20000.0, next.rounded()))
    }

    func selectPresetFrequency(_ hz: Double) {
        isEditingTextField = false
        guessedFrequency = max(20.0, min(20000.0, hz))
    }

    // MARK: - Submit Guess & Dynamic Difficulty Scaling

    func submitGuess() {
        guard !hasSubmittedCurrentPitch else { return }
        applyTextFieldFrequency()

        let attempt = PitchAttempt(
            id: UUID(),
            pitchNumber: currentPitchIndex,
            targetFrequency: targetFrequency,
            guessedFrequency: guessedFrequency,
            signalMode: currentSignalMode,
            eqBoostDB: difficultyProfile.eqBoostDB,
            filterQ: difficultyProfile.filterQ,
            difficultyLevel: difficultyProfile.levelNumber,
            timestamp: Date()
        )

        currentSessionAttempts.append(attempt)
        latestAttempt = attempt
        hasSubmittedCurrentPitch = true

        // Update dynamic difficulty based on current attempt and rolling average delta
        updateDynamicDifficulty(after: attempt)
        savePreferences()
    }

    /// Moves to the next pitch (up to 25), or finalizes the 25-pitch session report card
    func advanceToNextPitch() {
        guard hasSubmittedCurrentPitch else { return }

        if currentPitchIndex >= Self.pitchesPerSession {
            finalizeSession()
        } else {
            currentPitchIndex += 1
            generatePitch(autoPlay: true)
        }
    }

    private func updateDynamicDifficulty(after attempt: PitchAttempt) {
        let previousScore = difficultyProfile.difficultyScore
        let tolerance = difficultyProfile.targetOctaveTolerance

        // Combine latest pitch accuracy (60% weight) with recent 5-pitch rolling average delta (40% weight)
        let rollingOctave = recentRollingOctaveDelta
        let effectiveOctaveError = 0.60 * attempt.absOctaveDelta + 0.40 * rollingOctave

        var delta: Double = 0.0
        if effectiveOctaveError <= tolerance * 0.35 {
            delta = 0.65
        } else if effectiveOctaveError <= tolerance * 0.70 {
            delta = 0.40
        } else if effectiveOctaveError <= tolerance {
            delta = 0.20
        } else if effectiveOctaveError <= tolerance * 1.45 {
            delta = -0.15
        } else {
            delta = -0.45
        }

        let updatedScore = max(1.0, min(10.0, previousScore + delta))
        difficultyProfile.difficultyScore = (updatedScore * 100).rounded() / 100.0
        lastDifficultyDelta = difficultyProfile.difficultyScore - previousScore
    }

    private func finalizeSession() {
        audioEngine.stopPlayback()
        let summary = SessionSummary(
            id: UUID(),
            completedAt: Date(),
            attempts: currentSessionAttempts,
            startingDifficulty: sessionStartingDifficulty,
            endingDifficulty: difficultyProfile.difficultyScore,
            trainingMode: trainingModeSelection
        )
        completedSessionSummary = summary
        sessionHistory.insert(summary, at: 0)
        saveSessionHistory()
        showingSessionSummary = true
    }

    // MARK: - Manual Difficulty Adjustment & History Management

    func setStartingDifficultyLevel(_ level: Double) {
        let clamped = max(1.0, min(10.0, level))
        difficultyProfile.difficultyScore = clamped
        selectedIntroStartLevel = Int(clamped.rounded())
        lastDifficultyDelta = 0
        savePreferences()
        if !hasSubmittedCurrentPitch {
            refreshCurrentPitchSignalMode()
        }
    }

    func clearHistory() {
        sessionHistory.removeAll()
        UserDefaults.standard.removeObject(forKey: historyStorageKey)
    }

    // MARK: - Persistence

    private func loadPersistedState() {
        let savedDifficulty = UserDefaults.standard.double(forKey: difficultyStorageKey)
        if savedDifficulty >= 1.0 && savedDifficulty <= 10.0 {
            difficultyProfile = DifficultyProfile(difficultyScore: savedDifficulty)
        }

        if let savedModeRaw = UserDefaults.standard.string(forKey: modeStorageKey),
           let mode = TrainingModeSelection(rawValue: savedModeRaw) {
            trainingModeSelection = mode
        }

        if let data = UserDefaults.standard.data(forKey: historyStorageKey),
           let decoded = try? JSONDecoder().decode([SessionSummary].self, from: data) {
            sessionHistory = decoded
        }
    }

    private func savePreferences() {
        UserDefaults.standard.set(difficultyProfile.difficultyScore, forKey: difficultyStorageKey)
        UserDefaults.standard.set(trainingModeSelection.rawValue, forKey: modeStorageKey)
    }

    private func saveSessionHistory() {
        if let encoded = try? JSONEncoder().encode(sessionHistory) {
            UserDefaults.standard.set(encoded, forKey: historyStorageKey)
        }
    }
}
