import XCTest
@testable import FrequencyTrainer

final class FrequencyTrainerTests: XCTestCase {

    func testLogarithmicAndHzDeltaCalculations() {
        let attempt = PitchAttempt(
            id: UUID(),
            pitchNumber: 1,
            targetFrequency: 1000.0,
            guessedFrequency: 2000.0,
            signalMode: .pureSine,
            eqBoostDB: 10.0,
            filterQ: 2.5,
            difficultyLevel: 1,
            timestamp: Date()
        )

        XCTAssertEqual(attempt.absHzDelta, 1000.0, accuracy: 0.01)
        XCTAssertEqual(attempt.signedHzDelta, 1000.0, accuracy: 0.01)
        XCTAssertEqual(attempt.absOctaveDelta, 1.0, accuracy: 0.001)
        XCTAssertEqual(attempt.absCentsDelta, 1200.0, accuracy: 0.1)
        XCTAssertEqual(attempt.percentageError, 100.0, accuracy: 0.01)

        // Exact match should yield 100 score and Grade S
        let perfect = PitchAttempt(
            id: UUID(),
            pitchNumber: 2,
            targetFrequency: 440.0,
            guessedFrequency: 440.0,
            signalMode: .pureSine,
            eqBoostDB: 10.0,
            filterQ: 2.5,
            difficultyLevel: 1,
            timestamp: Date()
        )
        XCTAssertEqual(perfect.score, 100.0, accuracy: 0.01)
        XCTAssertEqual(perfect.letterGrade, .s)
    }

    func testDifficultyProgressionAndSignalModes() {
        let easyProfile = DifficultyProfile(difficultyScore: 1.0)
        XCTAssertEqual(easyProfile.levelNumber, 1)
        XCTAssertEqual(easyProfile.selectSignalMode(preference: .adaptive, pitchIndex: 1), .pureSine)
        XCTAssertEqual(easyProfile.eqBoostDB, 10.0, accuracy: 0.1)

        let midProfile = DifficultyProfile(difficultyScore: 5.0)
        XCTAssertEqual(midProfile.levelNumber, 5)
        XCTAssertEqual(midProfile.selectSignalMode(preference: .adaptive, pitchIndex: 0), .parametricEQPinkNoise)
        XCTAssertTrue(midProfile.eqBoostDB >= 5.5 && midProfile.eqBoostDB <= 7.5)

        let hardProfile = DifficultyProfile(difficultyScore: 9.5)
        XCTAssertEqual(hardProfile.levelNumber, 10)
        // Hardest levels use subtle 2.0 - 3.0 dB boosts
        XCTAssertTrue(hardProfile.eqBoostDB >= 2.0 && hardProfile.eqBoostDB <= 3.0)
        let hardMode0 = hardProfile.selectSignalMode(preference: .adaptive, pitchIndex: 0)
        let hardMode1 = hardProfile.selectSignalMode(preference: .adaptive, pitchIndex: 1)
        XCTAssertEqual(hardMode0, .parametricEQPinkNoise)
        XCTAssertEqual(hardMode1, .sineInPinkNoise)
    }

    func testPeakingEQBiquadMagnitudeResponse() {
        let coeffs = BiquadCoefficients.peakingEQ(
            frequency: 1000.0,
            sampleRate: 48000.0,
            q: 3.0,
            dbGain: 6.0
        )

        let centerGain = coeffs.magnitudeDB(at: 1000.0, sampleRate: 48000.0)
        let lowGain = coeffs.magnitudeDB(at: 50.0, sampleRate: 48000.0)
        let highGain = coeffs.magnitudeDB(at: 15000.0, sampleRate: 48000.0)

        XCTAssertEqual(centerGain, 6.0, accuracy: 0.05)
        XCTAssertEqual(lowGain, 0.0, accuracy: 0.1)
        XCTAssertEqual(highGain, 0.0, accuracy: 0.15)
    }

    @MainActor
    func testFull25PitchSessionAndDynamicDifficultyEscalation() {
        let vm = TrainerViewModel()
        vm.prepareNewSession(keepDifficulty: false, autoPlay: false)
        XCTAssertEqual(vm.difficultyProfile.difficultyScore, 1.0, accuracy: 0.01)

        // Simulate 25 high-accuracy guesses (within 2% of target frequency)
        for pitch in 1...TrainerViewModel.pitchesPerSession {
            XCTAssertEqual(vm.currentPitchIndex, pitch)
            let target = vm.targetFrequency
            vm.guessedFrequency = (target * 1.02).rounded()
            vm.submitGuess()
            XCTAssertTrue(vm.hasSubmittedCurrentPitch)
            vm.advanceToNextPitch()
        }

        // Verify session completed and graded over all 25 pitches
        XCTAssertNotNil(vm.completedSessionSummary)
        if let summary = vm.completedSessionSummary {
            XCTAssertEqual(summary.totalPitches, 25)
            XCTAssertGreaterThan(summary.endingDifficulty, summary.startingDifficulty)
            XCTAssertGreaterThan(summary.averageScore, 90.0)
            XCTAssertTrue(summary.overallGrade == .s || summary.overallGrade == .aPlus)
        }
    }

    func testInternalSpeakerLowFrequencyProtection() {
        let profile = DifficultyProfile(difficultyScore: 9.0) // Normally spans 20 Hz .. 18.5 kHz
        for _ in 0..<50 {
            let hz = ISOFrequencies.generateTargetFrequency(
                for: profile,
                hardwareMinFrequencyFloor: 100.0
            )
            XCTAssertGreaterThanOrEqual(hz, 100.0, "Internal speaker floor must prevent < 100 Hz frequencies")
        }
    }

    @MainActor
    func testIntroScreenStartLevelSelection() {
        let vm = TrainerViewModel()
        XCTAssertTrue(vm.isShowingIntroScreen)
        vm.selectedIntroStartLevel = 6
        vm.startChallengeFromIntro()
        XCTAssertFalse(vm.isShowingIntroScreen)
        XCTAssertEqual(vm.difficultyProfile.levelNumber, 6)
        vm.audioEngine.stopPlayback()
    }
}
