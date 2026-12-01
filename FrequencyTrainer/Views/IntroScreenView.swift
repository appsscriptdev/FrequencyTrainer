import SwiftUI

struct IntroScreenView: View {
    @ObservedObject var viewModel: TrainerViewModel
    @ObservedObject var outputDetector: AudioOutputDetector
    @ObservedObject var audioEngine: AudioEngineManager

    private let emblemBarHeights: [CGFloat] = [0.35, 0.65, 0.95, 0.55, 0.80, 1.0, 0.70, 0.45, 0.85, 0.50, 0.30]

    private var selectedProfile: DifficultyProfile {
        DifficultyProfile(difficultyScore: Double(viewModel.selectedIntroStartLevel))
    }

    private var effectiveRangeText: String {
        let rawRange = selectedProfile.frequencyRange
        let minHz = max(rawRange.lowerBound, outputDetector.effectiveMinFrequencyFloor)
        let maxHz = rawRange.upperBound
        return "\(ISOFrequencies.formatCompact(minHz)) – \(ISOFrequencies.formatCompact(maxHz))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 1. Arcade Title & Hero Emblem
                heroBanner

                // 2. Hardware Audio Output & Internal Speaker Protection Banner
                speakerDetectionCard

                // 3. 10-Level Start Level Selector Grid
                levelSelectorSection

                // 4. Selected Level Mission Briefing & Tone Preview
                selectedLevelBriefingCard

                // 5. Launch 25-Pitch Challenge CTA
                launchChallengeButton

                // 6. Venmo & Cash App Tip Jar Footer
                tipJarSection
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
            .frame(maxWidth: 880)
            .frame(maxWidth: .infinity)
        }
        .background(
            ZStack {
                LinearGradient(
                    colors: [GameTheme.bgTop, GameTheme.bgBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [
                        GameTheme.tierColor(for: viewModel.selectedIntroStartLevel).opacity(0.16),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 10,
                    endRadius: 520
                )
            }
            .ignoresSafeArea()
        )
    }

    // MARK: - Hero Banner

    private var heroBanner: some View {
        VStack(spacing: 12) {
            // Glowing EQ Bars Emblem
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(emblemBarHeights.enumerated()), id: \.offset) { _, heightFrac in
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    GameTheme.tierColor(for: viewModel.selectedIntroStartLevel),
                                    GameTheme.neonCyan
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 7, height: 40 * heightFrac)
                        .shadow(color: GameTheme.tierColor(for: viewModel.selectedIntroStartLevel).opacity(0.6), radius: 6)
                }
            }
            .padding(.top, 4)

            VStack(spacing: 4) {
                Text("FREQUENCY TRAINER")
                    .font(GameTheme.heroTitle(size: 30))
                    .tracking(2.0)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, GameTheme.neonCyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .multilineTextAlignment(.center)

                Text("SOUND ENGINEER EAR CALIBRATION • 25-PITCH ARCADE CHALLENGE")
                    .font(GameTheme.badge(size: 11))
                    .tracking(1.2)
                    .foregroundStyle(GameTheme.neonOrange)
                    .multilineTextAlignment(.center)
            }

            // Career High Score / Sessions Pill (if available)
            if !viewModel.sessionHistory.isEmpty {
                let bestScore = viewModel.sessionHistory.map(\.averageScore).max() ?? 0
                let bestGrade = LetterGrade.from(score: bestScore)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) {
                        careerStatsContent(bestGrade: bestGrade, bestScore: bestScore)
                    }
                    VStack(spacing: 6) {
                        careerStatsContent(bestGrade: bestGrade, bestScore: bestScore)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func careerStatsContent(bestGrade: LetterGrade, bestScore: Double) -> some View {
        Label("BEST GRADE: \(bestGrade.rawValue) (\(String(format: "%.1f", bestScore)))", systemImage: "trophy.fill")
            .font(GameTheme.caption(size: 12))
            .foregroundStyle(GameTheme.neonGreen)

        Label("\(viewModel.sessionHistory.count) SESSIONS COMPLETED", systemImage: "flame.fill")
            .font(GameTheme.caption(size: 12))
            .foregroundStyle(GameTheme.neonCyan)

        Button {
            viewModel.showingHistoryAndSettings = true
        } label: {
            Text("VIEW STATS")
                .font(GameTheme.badge(size: 10))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.12), in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Speaker & Headphone Detection Card

    private var speakerDetectionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            outputDetector.isInternalSpeakerProtectionActive
                                ? GameTheme.neonOrange.opacity(0.20)
                                : GameTheme.neonGreen.opacity(0.20)
                        )
                        .frame(width: 40, height: 40)

                    Image(systemName: outputDetector.routeKind.iconName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(
                            outputDetector.isInternalSpeakerProtectionActive
                                ? GameTheme.neonOrange
                                : GameTheme.neonGreen
                        )
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("OUTPUT: \(outputDetector.deviceName.uppercased())")
                            .font(GameTheme.badge(size: 11))
                            .tracking(0.6)
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(outputDetector.routeKind == .internalSpeaker ? "INTERNAL SPEAKER" : "FULL-RANGE")
                            .font(GameTheme.badge(size: 9))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                (outputDetector.routeKind == .internalSpeaker ? GameTheme.neonOrange : GameTheme.neonGreen).opacity(0.22),
                                in: Capsule()
                            )
                            .foregroundStyle(outputDetector.routeKind == .internalSpeaker ? GameTheme.neonOrange : GameTheme.neonGreen)
                    }

                    if outputDetector.routeKind == .internalSpeaker {
                        Text(outputDetector.autoProtectInternalSpeakerLowEnd
                             ? "Sub-Bass Guard Active: Pitches below \(Int(outputDetector.effectiveMinFrequencyFloor)) Hz are skipped so every tone is audible on built-in speakers."
                             : "Sub-Bass Guard Disabled: Full 20 Hz sub-bass enabled (connect headphones for accurate low-end).")
                            .font(GameTheme.body(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Headphones / External Audio detected — Full 20 Hz to 20 kHz sub-bass spectrum unlocked!")
                            .font(GameTheme.body(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                if outputDetector.routeKind == .internalSpeaker {
                    Toggle("Low-End Guard", isOn: $outputDetector.autoProtectInternalSpeakerLowEnd)
                        .labelsHidden()
                        .tint(GameTheme.neonOrange)
                }

                Button {
                    outputDetector.refreshOutputRoute()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .padding(8)
                        .background(Color.white.opacity(0.08), in: Circle())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(GameTheme.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    (outputDetector.isInternalSpeakerProtectionActive ? GameTheme.neonOrange : GameTheme.neonGreen).opacity(0.45),
                    lineWidth: 1.2
                )
        )
    }

    // MARK: - 10-Level Start Level Selector

    private var levelSelectorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("SELECT YOUR STARTING LEVEL")
                        .font(GameTheme.badge(size: 12))
                        .tracking(1.1)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Difficulty scales dynamically as your average delta improves")
                        .font(GameTheme.body(size: 12))
                        .foregroundStyle(GameTheme.neonCyan)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("SELECT YOUR STARTING LEVEL")
                        .font(GameTheme.badge(size: 12))
                        .tracking(1.1)
                        .foregroundStyle(.secondary)
                    Text("Difficulty scales dynamically as your average delta improves")
                        .font(GameTheme.body(size: 12))
                        .foregroundStyle(GameTheme.neonCyan)
                }
            }

            // Adaptive grid: 5 columns on Mac/iPad, 2-3 columns on iPhone portrait
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 115, maximum: 200), spacing: 10)],
                spacing: 10
            ) {
                ForEach(1...10, id: \.self) { level in
                    levelTile(level: level)
                }
            }
        }
    }

    private func levelTile(level: Int) -> some View {
        let profile = DifficultyProfile(difficultyScore: Double(level))
        let isSelected = viewModel.selectedIntroStartLevel == level
        let accent = GameTheme.tierColor(for: level)

        return Button {
            if audioEngine.isPlaying {
                audioEngine.stopPlayback()
            }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                viewModel.selectedIntroStartLevel = level
            }
        } label: {
            VStack(spacing: 5) {
                Text("LVL \(level)")
                    .font(GameTheme.hudMedium(size: 13))
                    .foregroundStyle(isSelected ? .black : accent)

                Text(profile.shortRankName)
                    .font(GameTheme.subheadline(size: 12))
                    .foregroundStyle(isSelected ? .black : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(level <= 2
                     ? "Pure Sine"
                     : String(format: "+%.1f dB EQ", profile.eqBoostDB))
                    .font(GameTheme.hudSmall(size: 10))
                    .foregroundStyle(isSelected ? .black.opacity(0.8) : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .background(
                isSelected ? accent : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? Color.white : accent.opacity(0.35), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: isSelected ? accent.opacity(0.45) : .clear, radius: 8, y: 2)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Selected Level Briefing Card

    private var selectedLevelBriefingCard: some View {
        let accent = GameTheme.tierColor(for: viewModel.selectedIntroStartLevel)

        return VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) {
                    briefingHeaderTitles(accent: accent)
                    Spacer()
                    previewSampleButton(accent: accent)
                }
                VStack(alignment: .leading, spacing: 10) {
                    briefingHeaderTitles(accent: accent)
                    previewSampleButton(accent: accent)
                }
            }

            Divider().overlay(Color.white.opacity(0.12))

            // Responsive Specs Grid (2 columns on iPhone, 4 columns on Mac/iPad)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 155, maximum: 260), spacing: 12)],
                alignment: .leading,
                spacing: 12
            ) {
                specItem(
                    label: "SIGNAL MIX",
                    value: selectedProfile.signalMixSummary,
                    color: .white
                )
                specItem(
                    label: "EQ BOOST & Q",
                    value: viewModel.selectedIntroStartLevel <= 2
                        ? "Pure Tone"
                        : String(format: "+%.1f dB • Q %.1f", selectedProfile.eqBoostDB, selectedProfile.filterQ),
                    color: accent
                )
                specItem(
                    label: "RESOLUTION",
                    value: selectedProfile.resolution.rawValue,
                    color: GameTheme.neonCyan
                )
                specItem(
                    label: "ACTIVE SPECTRUM",
                    value: effectiveRangeText,
                    color: outputDetector.isInternalSpeakerProtectionActive ? GameTheme.neonOrange : GameTheme.neonGreen
                )
            }

            // Mode Selection Row
            HStack {
                Text("GAMEPLAY MODE:")
                    .font(GameTheme.badge(size: 11))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                Picker("Gameplay Mode", selection: $viewModel.trainingModeSelection) {
                    ForEach(TrainingModeSelection.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .tint(GameTheme.neonCyan)

                Spacer()
            }
        }
        .padding(16)
        .background(GameTheme.cardFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(accent.opacity(0.45), lineWidth: 1.5)
        )
    }

    private func briefingHeaderTitles(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("MISSION BRIEFING • STARTING AT LEVEL \(viewModel.selectedIntroStartLevel)")
                .font(GameTheme.badge(size: 11))
                .tracking(1.0)
                .foregroundStyle(accent)

            Text(selectedProfile.levelTitle)
                .font(GameTheme.title(size: 18))
                .foregroundStyle(.white)
        }
    }

    private func previewSampleButton(accent: Color) -> some View {
        Button {
            viewModel.previewIntroLevelTone(level: viewModel.selectedIntroStartLevel)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: audioEngine.isPlaying ? "stop.fill" : "speaker.wave.3.fill")
                Text(audioEngine.isPlaying ? "Stop Sample" : "Preview 1 kHz Sample")
                    .font(GameTheme.subheadline(size: 13))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                audioEngine.isPlaying ? Color.red.opacity(0.85) : accent.opacity(0.22),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(audioEngine.isPlaying ? Color.red : accent, lineWidth: 1)
            )
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    private func specItem(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(GameTheme.badge(size: 10))
                .tracking(0.8)
                .foregroundStyle(.secondary)
            Text(value)
                .font(GameTheme.subheadline(size: 13))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Launch Challenge Button

    private var launchChallengeButton: some View {
        let accent = GameTheme.tierColor(for: viewModel.selectedIntroStartLevel)

        return Button {
            viewModel.startChallengeFromIntro()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "play.fill")
                    .font(.title3.weight(.black))
                Text("START 25-PITCH CHALLENGE • LEVEL \(viewModel.selectedIntroStartLevel)")
                    .font(GameTheme.title(size: 18))
                    .tracking(1.0)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [accent, GameTheme.neonCyan],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .foregroundStyle(.black)
            .shadow(color: accent.opacity(0.45), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tip Jar (StoreKit 2 In-App Purchases & Direct Build Venmo/Cash App)

    private var tipJarSection: some View {
        let tipManager = viewModel.tipJarManager

        return VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    tipJarTitleHeader
                    Spacer()
                    tipJarModeMenu
                }
                VStack(spacing: 6) {
                    tipJarTitleHeader
                    tipJarModeMenu
                }
            }

            // StoreKit 2 In-App Purchase Tip Buttons (App Store Guideline 3.1.1 Compliant)
            if tipManager.distributionMode.showsStoreKitTips {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 170, maximum: 260), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(TipTierDescriptor.allTiers) { tier in
                        storeKitTipButton(for: tier)
                    }
                }
            }

            // External Venmo & Cash App Links (Automatically hidden in APP_STORE_BUILD Release Archives)
            if tipManager.distributionMode.showsExternalVenmoCashApp {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        venmoTipButton
                        cashAppTipButton
                    }
                    VStack(spacing: 10) {
                        venmoTipButton
                        cashAppTipButton
                    }
                }
            }

            if let thanks = tipManager.thankYouMessage {
                Text(thanks)
                    .font(GameTheme.subheadline(size: 12.5))
                    .foregroundStyle(GameTheme.neonGreen)
                    .multilineTextAlignment(.center)
            }

            if let err = tipManager.errorMessage {
                Text(err)
                    .font(GameTheme.body(size: 11.5))
                    .foregroundStyle(GameTheme.neonOrange)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var tipJarTitleHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "heart.fill")
                .font(.caption)
                .foregroundStyle(GameTheme.neonPink)
            Text("ENJOYING FREQUENCY TRAINER? SUPPORT THE DEVELOPER")
                .font(GameTheme.badge(size: 10.5))
                .tracking(1.0)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var tipJarModeMenu: some View {
        #if !APP_STORE_BUILD
        Menu {
            Picker("Tip Jar Mode", selection: Binding(
                get: { viewModel.tipJarManager.distributionMode },
                set: { viewModel.tipJarManager.distributionMode = $0 }
            )) {
                ForEach(TipJarDistributionMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 9))
                Text(viewModel.tipJarManager.distributionMode == .appStoreIAP
                     ? "App Store IAP Mode"
                     : (viewModel.tipJarManager.distributionMode == .directExternal ? "Direct Build Mode" : "IAP + Direct Mode"))
                    .font(GameTheme.badge(size: 9.5))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.08), in: Capsule())
            .foregroundStyle(GameTheme.neonCyan)
        }
        .buttonStyle(.plain)
        #endif
    }

    private func storeKitTipButton(for tier: TipTierDescriptor) -> some View {
        let storeProduct = viewModel.tipJarManager.products.first(where: { $0.id == tier.id })
        let priceString = storeProduct?.displayPrice ?? tier.fallbackPrice
        let isPurchasing = viewModel.tipJarManager.purchaseInProgressID == tier.id

        return Button {
            Task {
                await viewModel.tipJarManager.purchaseTip(productID: tier.id)
            }
        } label: {
            HStack(spacing: 8) {
                Text(tier.emoji)
                    .font(.system(size: 18))
                VStack(alignment: .leading, spacing: 1) {
                    Text(tier.title.uppercased())
                        .font(GameTheme.badge(size: 10))
                        .tracking(0.5)
                        .foregroundStyle(.white)
                    Text("In-App Tip")
                        .font(GameTheme.body(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if isPurchasing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(priceString)
                        .font(GameTheme.hudMedium(size: 12.5))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(GameTheme.neonPink.opacity(0.22), in: Capsule())
                        .foregroundStyle(GameTheme.neonPink)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(GameTheme.neonPink.opacity(0.45), lineWidth: 1.1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isPurchasing)
    }

    private var venmoTipButton: some View {
        Link(destination: URL(string: "https://venmo.com/u/tylerneedsdollars")!) {
            HStack(spacing: 8) {
                Image(systemName: "v.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("TIP ON VENMO")
                        .font(GameTheme.badge(size: 10))
                        .tracking(0.7)
                    Text("@tylerneedsdollars")
                        .font(GameTheme.hudSmall(size: 11.5))
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: 260)
            .background(
                Color(red: 0.0, green: 0.55, blue: 1.0).opacity(0.22),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color(red: 0.15, green: 0.68, blue: 1.0).opacity(0.75), lineWidth: 1.2)
            )
            .foregroundStyle(Color(red: 0.35, green: 0.82, blue: 1.0))
        }
        .buttonStyle(.plain)
    }

    private var cashAppTipButton: some View {
        Link(destination: URL(string: "https://cash.app/$tylerneedsdollars")!) {
            HStack(spacing: 8) {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("TIP ON CASH APP")
                        .font(GameTheme.badge(size: 10))
                        .tracking(0.7)
                    Text("$tylerneedsdollars")
                        .font(GameTheme.hudSmall(size: 11.5))
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: 260)
            .background(
                Color(red: 0.0, green: 0.84, blue: 0.20).opacity(0.20),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(GameTheme.neonGreen.opacity(0.75), lineWidth: 1.2)
            )
            .foregroundStyle(GameTheme.neonGreen)
        }
        .buttonStyle(.plain)
    }
}
