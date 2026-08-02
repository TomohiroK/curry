import SwiftUI

struct KannyMainGameView: View {
    let store: GameStore
    let onShowLearningMenu: () -> Void
    let onGoHome: () -> Void

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @State private var showsOverlayControls = false
    @State private var showsReview = false
    @State private var showsTutorial = false
    @State private var showsPreGameSpotlight = false
    @State private var hasStartedPreGame = false
    @State private var startsNewSituationAfterReview = false

    var body: some View {
        GeometryReader { geometry in
            ArenaGameSurface(
                store: store,
                reducedMotion: accessibilityReduceMotion,
                size: geometry.size,
                onShowLearningMenu: onShowLearningMenu,
                onGoHome: {
                    store.cancelPresentationFlow()
                    onGoHome()
                },
                onShowTutorial: { showsTutorial = true },
                onShowOverlayControls: { showsOverlayControls = true }
            )
        }
        .overlay {
            if store.isSituationBriefVisible {
                KannySituationBriefView(
                    brief: store.situationBrief,
                    courtState: store.situationBriefCourtState,
                    remainingClock: store.remainingClock,
                    onContinue: store.continueFromSituationBriefing,
                    onGoHome: {
                        store.cancelPresentationFlow()
                        onGoHome()
                    }
                )
                .zIndex(1)
            }
        }
        .onChange(of: store.presentationStage) { _, stage in
            guard stage == .readyForReview, !showsReview else { return }
            store.enterReview()
            showsReview = true
        }
        .onAppear {
            presentPreGameSpotlightIfNeeded()
        }
        .fullScreenCover(isPresented: $showsTutorial) {
            KannyTutorialView {
                showsTutorial = false
            }
        }
        .fullScreenCover(isPresented: $showsPreGameSpotlight) {
            KannyPreGameSpotlightView(
                courtState: store.courtState,
                finalActionTitle: "ゲーム開始",
                finalActionSymbol: "play.fill",
                onStartGame: {
                    beginGame()
                },
                onGoHome: {
                    store.cancelPresentationFlow()
                    showsPreGameSpotlight = false
                    onGoHome()
                }
            )
        }
        .fullScreenCover(isPresented: $showsReview, onDismiss: beginNextSituationAfterReviewDismissal) {
            PossessionReviewView(
                decisions: store.reviewDecisions,
                outcomeClock: store.reviewOutcomeClock,
                onContinue: {
                    closeReviewAndBeginNextSituation()
                }
            )
        }
        .sheet(isPresented: $showsOverlayControls) {
            TacticalOverlayControls(store: store)
                .presentationDetents([.height(290)])
        }
        .alert(
            L10n.string("error.title", fallback: "エラー"),
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { isPresented in
                    if !isPresented { store.dismissError() }
                }
            )
        ) {
            Button(L10n.string("common.ok", fallback: "OK"), role: .cancel) {
                store.dismissError()
            }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private func presentPreGameSpotlightIfNeeded() {
        guard !hasStartedPreGame,
              !showsTutorial,
              !showsPreGameSpotlight,
              store.phase == .situationPreview,
              store.recentActionNames.isEmpty,
              !store.isClockRunning else {
            return
        }
        showsPreGameSpotlight = true
    }

    private func beginGame() {
        guard store.canBeginSituationBriefing else { return }
        hasStartedPreGame = true
        showsPreGameSpotlight = false
        store.beginSituationBriefing()
    }

    private func closeReviewAndBeginNextSituation() {
        startsNewSituationAfterReview = true
        showsReview = false
    }

    private func beginNextSituationAfterReviewDismissal() {
        guard startsNewSituationAfterReview else { return }
        startsNewSituationAfterReview = false
        store.advanceToNextDefenseStage()
        store.beginSituationBriefing()
    }
}

private enum ArenaPalette {
    static let black = Color(red: 0.015, green: 0.020, blue: 0.028)
    static let surface = Color(red: 0.040, green: 0.052, blue: 0.067)
    static let raised = Color(red: 0.070, green: 0.085, blue: 0.108)
    static let navy = Color(red: 0.035, green: 0.110, blue: 0.195)
    static let navyBright = Color(red: 0.055, green: 0.185, blue: 0.330)
    static let white = Color(red: 0.955, green: 0.965, blue: 0.975)
    static let muted = Color(red: 0.640, green: 0.675, blue: 0.735)
    static let yellow = Color(red: 1.000, green: 0.770, blue: 0.080)
    static let success = Color(red: 0.220, green: 0.860, blue: 0.470)
    static let electricBlue = Color(red: 0.070, green: 0.555, blue: 1.000)
    static let alert = Color(red: 1.000, green: 0.280, blue: 0.245)
    static let chromeLine = Color.white.opacity(0.17)
    static let innerLine = Color.white.opacity(0.09)
}

private struct ArenaGameSurface: View {
    let store: GameStore
    let reducedMotion: Bool
    let size: CGSize
    let onShowLearningMenu: () -> Void
    let onGoHome: () -> Void
    let onShowTutorial: () -> Void
    let onShowOverlayControls: () -> Void

    private var layout: ArenaLayout { ArenaLayout(size: size) }

    var body: some View {
        ZStack {
            ArenaCourtBoard(
                store: store,
                reducedMotion: reducedMotion,
                compact: layout.isCompact
            )
            .padding(layout.padding)

            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: layout.gap) {
                    ArenaSituationContext(store: store, compact: layout.isCompact)
                    Spacer(minLength: 0)
                    ArenaGameMenu(
                        store: store,
                        compact: layout.isCompact,
                        onShowLearningMenu: onShowLearningMenu,
                        onGoHome: exitToHome,
                        onShowTutorial: onShowTutorial,
                        onShowOverlayControls: onShowOverlayControls
                    )
                }
                .padding(layout.padding * 2)
                Spacer(minLength: 0)
            }

            if store.presentationStage == .revealingOptions || store.presentationStage == .choosingOption {
                ArenaTacticalSelectionPopup(
                    store: store,
                    compact: layout.isCompact,
                    onShowLearningMenu: onShowLearningMenu,
                    onGoHome: exitToHome,
                    onShowTutorial: onShowTutorial,
                    onShowOverlayControls: onShowOverlayControls
                )
                .allowsHitTesting(store.presentationStage == .revealingOptions || store.presentationStage == .choosingOption)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .frame(width: size.width, height: size.height)
        .background(ArenaPalette.black)
        .overlay {
            Rectangle()
                .stroke(ArenaPalette.navyBright.opacity(0.24), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func exitToHome() {
        store.cancelPresentationFlow()
        store.reset()
        onGoHome()
    }
}

private struct ArenaLayout {
    let size: CGSize

    var isCompact: Bool { size.width < 900 || size.height < 530 }
    var padding: CGFloat { isCompact ? 8 : 14 }
    var gap: CGFloat { isCompact ? 7 : 12 }
    var headerHeight: CGFloat { min(max(size.height * 0.14, isCompact ? 58 : 72), 96) }
    var deckHeight: CGFloat { min(max(size.height * 0.25, isCompact ? 122 : 150), isCompact ? 154 : 202) }
    var courtHeight: CGFloat {
        max(
            isCompact ? 185 : 250,
            size.height - (padding * 2) - headerHeight - deckHeight - (gap * 2)
        )
    }
    var leftRailWidth: CGFloat { min(max(size.width * 0.16, isCompact ? 120 : 148), isCompact ? 150 : 184) }
    var rightRailWidth: CGFloat { min(max(size.width * 0.15, isCompact ? 115 : 142), isCompact ? 145 : 174) }
}

private struct ArenaSituationContext: View {
    let store: GameStore
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 4) {
            Text("現在の局面")
                .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                .tracking(compact ? 0.7 : 1)
                .foregroundStyle(ArenaPalette.yellow)

            Text(store.displayedSituationTitle)
                .font(.system(size: compact ? 16 : 23, weight: .black, design: .rounded))
                .foregroundStyle(ArenaPalette.white)
                .lineLimit(1)
                .minimumScaleFactor(0.66)

            Text("VS  \(store.displayedDefenseTitle)")
                .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                .foregroundStyle(ArenaPalette.alert)
                .lineLimit(1)
                .minimumScaleFactor(0.66)
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 8 : 11)
        .background(ArenaPalette.black.opacity(0.80), in: RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("現在の局面は\(store.displayedSituationTitle)。守備は\(store.displayedDefenseTitle)。")
    }
}

private struct ArenaHUDHeader: View {
    let store: GameStore
    let compact: Bool
    let onShowLearningMenu: () -> Void
    let onGoHome: () -> Void
    let onShowTutorial: () -> Void

    var body: some View {
        HStack(spacing: compact ? 7 : 13) {
            ArenaTeamScore(
                title: "KANNY TEAM",
                score: store.score.kannyTeam,
                accent: ArenaPalette.yellow,
                showPortrait: true,
                compact: compact
            )
            .frame(maxWidth: compact ? 196 : 286, alignment: .leading)

            ArenaChromeDivider()

            VStack(spacing: 3) {
                Text("Q2  |  01:34")
                    .font(.system(size: compact ? 11 : 16, weight: .heavy))
                    .foregroundStyle(ArenaPalette.white)
                    .monospacedDigit()
                Text("POSSESSION  \(store.possessionNumber) / 5")
                    .font(.system(size: compact ? 8 : 10, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(ArenaPalette.muted)
            }
            .frame(minWidth: compact ? 80 : 116)

            ArenaChromeDivider()

            VStack(spacing: 0) {
                Text("SHOT CLOCK")
                    .font(.system(size: compact ? 8 : 11, weight: .black))
                    .tracking(0.7)
                    .foregroundStyle(ArenaPalette.yellow)
                Text(clockText)
                    .font(.system(size: compact ? 32 : 47, weight: .black, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ArenaPalette.yellow)
                    .minimumScaleFactor(0.72)
            }
            .frame(minWidth: compact ? 86 : 130)

            ArenaChromeDivider()

            ArenaTeamScore(
                title: "CPU TEAM",
                score: store.score.opponent,
                accent: ArenaPalette.electricBlue,
                showPortrait: false,
                compact: compact
            )
            .frame(maxWidth: compact ? 134 : 194, alignment: .trailing)

            if !compact {
                ArenaChromeDivider()
                VStack(spacing: 2) {
                    Text("DIFFICULTY")
                        .font(.system(size: 9, weight: .black))
                        .tracking(0.7)
                        .foregroundStyle(ArenaPalette.muted)
                    Text(difficultyName)
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(ArenaPalette.alert)
                }
                .frame(minWidth: 90)
            }

            ArenaGameMenu(
                store: store,
                compact: compact,
                onShowLearningMenu: onShowLearningMenu,
                onGoHome: onGoHome,
                onShowTutorial: onShowTutorial,
                onShowOverlayControls: {}
            )
        }
        .padding(.horizontal, compact ? 9 : 14)
        .padding(.vertical, compact ? 6 : 10)
        .background(ArenaPalette.surface, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
    }

    private var clockText: String {
        let precision = store.remainingClock < 5 ? "%.1f" : "%.0f"
        return String(format: precision, store.remainingClock)
    }

    private var difficultyName: String {
        switch store.difficulty {
        case .easy: "EASY"
        case .normal: "NORMAL"
        case .hard: "HARD"
        }
    }
}

private struct ArenaTeamScore: View {
    let title: String
    let score: Int
    let accent: Color
    let showPortrait: Bool
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 7 : 11) {
            if showPortrait {
                ArenaArtworkImage(candidates: ["kanny-portrait-arena-v2", "kanny-court-player-v1"])
                    .frame(width: compact ? 34 : 48, height: compact ? 34 : 48)
                    .background(ArenaPalette.black, in: Circle())
                    .clipShape(Circle())
                    .overlay { Circle().stroke(accent.opacity(0.70), lineWidth: 1) }
            }

            VStack(alignment: showPortrait ? .leading : .trailing, spacing: 3) {
                Text(title)
                    .font(.system(size: compact ? 11 : 17, weight: .black))
                    .tracking(compact ? 0.6 : 1.0)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                HStack(spacing: compact ? 3 : 5) {
                    ForEach(0..<5, id: \.self) { index in
                        Circle()
                            .fill(index < min(max(score, 0), 5) ? accent : ArenaPalette.muted.opacity(0.38))
                            .frame(width: compact ? 6 : 9, height: compact ? 6 : 9)
                    }
                }
            }

            Text("\(score)")
                .font(.system(size: compact ? 31 : 49, weight: .black, design: .monospaced))
                .foregroundStyle(ArenaPalette.white)
                .minimumScaleFactor(0.72)
        }
    }
}

private struct ArenaChromeDivider: View {
    var body: some View {
        Rectangle()
            .fill(ArenaPalette.chromeLine)
            .frame(width: 1)
            .padding(.vertical, 3)
    }
}

private struct ArenaGameMenu: View {
    let store: GameStore
    let compact: Bool
    let onShowLearningMenu: () -> Void
    let onGoHome: () -> Void
    let onShowTutorial: () -> Void
    let onShowOverlayControls: () -> Void

    private var isNavigationLocked: Bool {
        store.isClockRunning || store.isPresentationTransitionLocked || store.phase == .revealingCards
    }

    var body: some View {
        Menu {
            Section(L10n.string("settings.difficulty", fallback: "難易度")) {
                ForEach(Difficulty.allCases, id: \.rawValue) { difficulty in
                    Button {
                        store.restart(with: difficulty)
                        store.beginSituationBriefing()
                    } label: {
                        Label(
                            difficultyDisplayName(difficulty),
                            systemImage: difficulty == store.difficulty ? "checkmark.circle.fill" : "circle"
                        )
                    }
                }
            }
            .disabled(isNavigationLocked)
            Button(action: onShowTutorial) {
                Label("チュートリアル", systemImage: "questionmark.circle.fill")
            }
            .disabled(isNavigationLocked)
            Button(action: onShowOverlayControls) {
                Label("配置を確認", systemImage: "magnifyingglass")
            }
            .disabled(isNavigationLocked)
            Button(action: onShowLearningMenu) {
                Label(KannyStrings.menu, systemImage: "rectangle.grid.2x2.fill")
            }
            .disabled(isNavigationLocked)
            Button(action: onGoHome) {
                Label("ホームへ戻る", systemImage: "house.fill")
            }
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: compact ? 17 : 23, weight: .black))
                .foregroundStyle(ArenaPalette.white)
                .frame(width: compact ? 35 : 48, height: compact ? 35 : 48)
                .background(ArenaPalette.raised, in: RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous)
                        .stroke(ArenaPalette.chromeLine, lineWidth: 1)
                }
        }
        .accessibilityLabel(KannyStrings.menu)
    }

    private func difficultyDisplayName(_ difficulty: Difficulty) -> String {
        switch difficulty {
        case .easy: L10n.string("difficulty.easy", fallback: "イージー")
        case .normal: L10n.string("difficulty.normal", fallback: "ノーマル")
        case .hard: L10n.string("difficulty.hard", fallback: "ハード")
        }
    }
}

private enum ArenaTacticalPopupLayout {
    static let compactWidthRatio: CGFloat = 0.96
    static let regularWidthRatio: CGFloat = 0.90
    static let compactHeightRatio: CGFloat = 0.86
    static let regularHeightRatio: CGFloat = 0.80
}

private struct ArenaTacticalSelectionPopup: View {
    let store: GameStore
    let compact: Bool
    let onShowLearningMenu: () -> Void
    let onGoHome: () -> Void
    let onShowTutorial: () -> Void
    let onShowOverlayControls: () -> Void

    private var showsNextActionPrompt: Bool { store.isNextActionPromptVisible }
    private var isHandReady: Bool { store.phase == .decisionActive }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.64)
                    .ignoresSafeArea()

                VStack(spacing: compact ? 11 : 17) {
                    HStack(alignment: .top, spacing: compact ? 8 : 12) {
                        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
                            Text(
                                showsNextActionPrompt
                                    ? "NEXT ACTION"
                                    : isHandReady ? "TACTICAL CHOICE" : "PREPARING HAND"
                            )
                                .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                                .tracking(compact ? 1 : 1.4)
                                .foregroundStyle(ArenaPalette.yellow)

                            Text(
                                showsNextActionPrompt
                                    ? "次のアクションを\n選択してください。"
                                    : isHandReady ? "戦術を選択" : "戦術を準備中…"
                            )
                                .font(
                                    .system(
                                        size: showsNextActionPrompt
                                            ? (compact ? 40 : 64)
                                            : (compact ? 29 : 43),
                                        weight: .black,
                                        design: .rounded
                                    )
                                )
                                .foregroundStyle(ArenaPalette.white)
                                .multilineTextAlignment(.leading)
                                .lineSpacing(compact ? 1 : 3)
                                .lineLimit(2)
                                .minimumScaleFactor(0.58)
                                .accessibilityIdentifier(showsNextActionPrompt ? "game.next-action.prompt" : "game.tactical.heading")
                        }

                        Spacer(minLength: 0)

                        HStack(alignment: .top, spacing: compact ? 7 : 12) {
                            ArenaTacticalShotClock(
                                remainingClock: store.remainingClock,
                                isRunning: store.isClockRunning,
                                compact: compact
                            )

                            ArenaGameMenu(
                                store: store,
                                compact: compact,
                                onShowLearningMenu: onShowLearningMenu,
                                onGoHome: onGoHome,
                                onShowTutorial: onShowTutorial,
                                onShowOverlayControls: onShowOverlayControls
                            )
                        }
                    }

                    HStack(spacing: compact ? 5 : 8) {
                        Image(systemName: "eye.fill")
                            .font(.system(size: compact ? 11 : 15, weight: .black))
                            .foregroundStyle(ArenaPalette.electricBlue)
                        Text("現在の局面: \(store.situationTitle)  /  VS \(store.defenseTitle)")
                            .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                            .foregroundStyle(ArenaPalette.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.66)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, compact ? 10 : 14)
                    .padding(.vertical, compact ? 7 : 10)
                    .background(ArenaPalette.black.opacity(0.52), in: RoundedRectangle(cornerRadius: compact ? 9 : 12, style: .continuous))

                    Group {
                        if isHandReady {
                            let spacing = compact ? 6.0 : 11.0
                            HStack(spacing: spacing) {
                                ForEach(store.visibleCards) { card in
                                    Button {
                                        store.selectCard(card.cardID)
                                    } label: {
                                        ArenaTacticalChoiceCard(
                                            card: card,
                                            remainingClock: store.remainingClock,
                                            compact: compact
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!store.canSelectCards)
                                    .opacity(store.canSelectCards ? 1 : 0.55)
                                    .accessibilityHint(
                                        card.revealedRank == nil
                                            ? L10n.string("game.cardHiddenRating", fallback: "選択後に評価が表示されます。")
                                            : ""
                                    )
                                    .accessibilityIdentifier("game.tactical.card.\(card.cardID.rawValue)")
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        } else {
                            VStack(spacing: compact ? 10 : 15) {
                                ProgressView()
                                    .controlSize(compact ? .regular : .large)
                                    .tint(ArenaPalette.yellow)
                                Text("手札を展開しています")
                                    .font(.system(size: compact ? 16 : 23, weight: .black, design: .rounded))
                                    .foregroundStyle(ArenaPalette.white)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(ArenaPalette.black.opacity(0.36), in: RoundedRectangle(cornerRadius: compact ? 12 : 17, style: .continuous))
                        }
                    }

                    if !showsNextActionPrompt {
                        Text(isHandReady ? "カードを1枚タップすると、コート上の状況が変わります" : "戦術の候補を読み込んでいます")
                            .font(.system(size: compact ? 10 : 14, weight: .bold, design: .rounded))
                            .foregroundStyle(ArenaPalette.muted)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(compact ? 16 : 26)
                .frame(
                    width: geometry.size.width * (compact ? ArenaTacticalPopupLayout.compactWidthRatio : ArenaTacticalPopupLayout.regularWidthRatio),
                    height: geometry.size.height * (compact ? ArenaTacticalPopupLayout.compactHeightRatio : ArenaTacticalPopupLayout.regularHeightRatio)
                )
                .background {
                    RoundedRectangle(cornerRadius: compact ? 19 : 28, style: .continuous)
                        .fill(ArenaPalette.surface)
                        .overlay {
                            RoundedRectangle(cornerRadius: compact ? 19 : 28, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            ArenaPalette.navyBright.opacity(0.52),
                                            ArenaPalette.black.opacity(0.72)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 19 : 28, style: .continuous)
                        .stroke(ArenaPalette.electricBlue.opacity(0.82), lineWidth: compact ? 2 : 3)
                        .shadow(color: ArenaPalette.electricBlue.opacity(0.34), radius: compact ? 12 : 20)
                }
                .shadow(color: ArenaPalette.black.opacity(0.86), radius: compact ? 18 : 30, y: 10)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("戦術を選択")
        .accessibilityIdentifier("game.tactical.popup")
    }
}

private struct ArenaTacticalShotClock: View {
    let remainingClock: TimeInterval
    let isRunning: Bool
    let compact: Bool

    private var isUrgent: Bool { isRunning && remainingClock <= 5 }
    private var color: Color { isUrgent ? ArenaPalette.alert : ArenaPalette.yellow }
    private var clockText: String {
        String(format: remainingClock < 10 ? "%.1f" : "%.0f", remainingClock)
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: compact ? 1 : 2) {
            Text("SHOT CLOCK")
                .font(.system(size: compact ? 8 : 11, weight: .black, design: .rounded))
                .tracking(compact ? 0.7 : 1)
                .foregroundStyle(color)
                .accessibilityIdentifier("game.tactical.shot-clock")
            Text(clockText)
                .font(.system(size: compact ? 26 : 40, weight: .black, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(isRunning ? "残り時間" : "戦術選択で開始")
                .font(.system(size: compact ? 7 : 9, weight: .bold, design: .rounded))
                .foregroundStyle(ArenaPalette.muted)
        }
        .frame(minWidth: compact ? 89 : 132, alignment: .trailing)
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 6 : 8)
        .background(ArenaPalette.black.opacity(0.78), in: RoundedRectangle(cornerRadius: compact ? 9 : 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 9 : 13, style: .continuous)
                .stroke(color.opacity(isUrgent ? 0.92 : 0.58), lineWidth: compact ? 1.5 : 2)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct ArenaTacticalChoiceCard: View {
    let card: TacticalCardPresentation
    let remainingClock: TimeInterval
    let compact: Bool

    private var accent: Color { cardAccent(for: card.category) }
    private var hasEnoughTime: Bool { remainingClock >= card.executionDuration }

    var body: some View {
        VStack(spacing: compact ? 5 : 8) {
            Rectangle()
                .fill(accent)
                .frame(height: compact ? 5 : 8)

            ArenaArtworkImage(candidates: cardArtworkCandidates(for: card.category), contentMode: .fill)
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 62 : 98)
                .clipped()
                .padding(.horizontal, compact ? 7 : 10)

            Text(card.displayNameEN.uppercased())
                .font(.system(size: compact ? 11 : 17, weight: .black, design: .rounded))
                .foregroundStyle(ArenaPalette.white)
                .lineLimit(1)
                .minimumScaleFactor(0.54)

            Text(card.displayNameJP)
                .font(.system(size: compact ? 9 : 13, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.60)

            Spacer(minLength: 0)

            Text("実行 " + String(format: "%.1f秒", card.executionDuration))
                .font(.system(size: compact ? 10 : 14, weight: .black, design: .monospaced))
                .foregroundStyle(ArenaPalette.muted)

            if !hasEnoughTime {
                Text("残り時間不足")
                    .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                    .foregroundStyle(ArenaPalette.alert)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Text("この戦術を選ぶ")
                .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                .foregroundStyle(ArenaPalette.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, compact ? 7 : 10)
                .background(accent, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        }
        .padding(.bottom, compact ? 8 : 11)
        .background(ArenaPalette.black.opacity(0.86), in: RoundedRectangle(cornerRadius: compact ? 12 : 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 12 : 17, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: compact ? 12 : 17, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(card.displayNameJP)。実行\(String(format: "%.1f秒", card.executionDuration))。\(hasEnoughTime ? "残り時間内に実行できます" : "残り時間が不足しています")。この戦術を選ぶ")
    }
}

private struct ArenaSituationRail: View {
    let store: GameStore
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            ArenaRailTitle("現在の局面")
            Text(store.situationTitle.uppercased())
                .font(.system(size: compact ? 13 : 18, weight: .black))
                .foregroundStyle(ArenaPalette.white)
                .lineLimit(2)
                .minimumScaleFactor(0.66)
            Text("VS  \(store.defenseTitle.uppercased())")
                .font(.system(size: compact ? 10 : 14, weight: .black))
                .foregroundStyle(ArenaPalette.alert)
                .lineLimit(2)
                .minimumScaleFactor(0.62)

            ArenaRailDivider()

            ArenaRailTitle("アクション履歴")
            if store.recentActionNames.isEmpty {
                Text("まだ選択はありません")
                    .font(.system(size: compact ? 9 : 11, weight: .bold))
                    .foregroundStyle(ArenaPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(store.recentActionNames.enumerated()), id: \.offset) { index, action in
                    HStack(spacing: 6) {
                        Text("\(index + 1)")
                            .font(.system(size: compact ? 11 : 14, weight: .black, design: .monospaced))
                            .foregroundStyle(index == store.recentActionNames.count - 1 ? ArenaPalette.yellow : ArenaPalette.muted)
                        Text(action.uppercased())
                            .font(.system(size: compact ? 9 : 12, weight: .black))
                            .foregroundStyle(index == store.recentActionNames.count - 1 ? ArenaPalette.yellow : ArenaPalette.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                }
            }

            Spacer(minLength: 0)

            ArenaRailButton(
                title: "配置を確認",
                icon: "magnifyingglass",
                enabled: true,
                action: onShowOverlayControls
            )
            ArenaRailButton(
                title: "直前を再生",
                icon: "play.fill",
                enabled: !store.recentActionNames.isEmpty,
                action: store.replayLastAction
            )
        }
        .padding(compact ? 9 : 13)
        .background(ArenaPalette.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
    }
}

private struct ArenaRailTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .black))
            .tracking(0.6)
            .foregroundStyle(ArenaPalette.muted)
    }
}

private struct ArenaRailDivider: View {
    var body: some View {
        Rectangle()
            .fill(ArenaPalette.innerLine)
            .frame(height: 1)
    }
}

private struct ArenaRailButton: View {
    let title: String
    let icon: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .black))
                .foregroundStyle(enabled ? ArenaPalette.white : ArenaPalette.muted.opacity(0.42))
                .frame(maxWidth: .infinity, minHeight: 37)
                .background(ArenaPalette.raised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(ArenaPalette.innerLine, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct ArenaCourtBoard: View {
    let store: GameStore
    let reducedMotion: Bool
    let compact: Bool

    var body: some View {
        ZStack {
            CourtSceneView(state: store.presentedCourtState, reducedMotion: reducedMotion)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
                .accessibilityIdentifier("game.court")

            if store.isMadeThreeCelebrationVisible {
                MadeThreeCelebrationAccessibilityStatus()
            }
        }
        .background(ArenaPalette.black, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            GeometryReader { geometry in
                if let feedback = store.outcomeHeroFeedback {
                    ArenaOutcomeHero(
                        feedback: feedback,
                        remainingClock: store.remainingClock,
                        compact: compact,
                        showsNextSituationAction: store.isNextSituationConfirmationVisible,
                        onContinueToNextSituation: store.continueToNextSituation
                    )
                        .accessibilityValue(store.lastEvaluation?.cardID.rawValue ?? "")
                        .frame(
                            width: geometry.size.width * (compact ? ArenaMomentLayout.compactWidthRatio : ArenaMomentLayout.regularWidthRatio),
                            height: geometry.size.height * (compact ? ArenaMomentLayout.compactHeightRatio : ArenaMomentLayout.regularHeightRatio)
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .allowsHitTesting(store.isNextSituationConfirmationVisible)
        }
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
    }
}

/// Announces the live SpriteKit sequence without placing a second visual on top of it.
/// The visible release, ball flight, and goal effect remain owned by `CourtScene`.
private struct MadeThreeCelebrationAccessibilityStatus: View {
    var body: some View {
        Text("カニーの3P成功演出中")
            .font(.system(size: 1))
            .foregroundStyle(ArenaPalette.white.opacity(0.01))
            .accessibilityIdentifier("game.made-three.celebration")
            .accessibilityLabel("カニーの3P成功演出中")
            .allowsHitTesting(false)
    }
}

private struct ArenaKannyRail: View {
    let store: GameStore
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 7 : 11) {
            Text("KANNY")
                .font(.system(size: compact ? 13 : 20, weight: .black))
                .foregroundStyle(ArenaPalette.yellow)

            ArenaArtworkImage(candidates: ["kanny-portrait-arena-v2", "kanny-court-player-v1"])
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 86 : 132)
                .clipped()

            ArenaRailDivider()

            Text(statusTitle)
                .font(.system(size: compact ? 10 : 12, weight: .black))
                .multilineTextAlignment(.center)
                .foregroundStyle(ArenaPalette.yellow)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .minimumScaleFactor(0.62)

            Circle()
                .stroke(ArenaPalette.yellow, lineWidth: compact ? 3 : 4)
                .frame(width: compact ? 42 : 58, height: compact ? 18 : 24)
                .shadow(color: ArenaPalette.yellow.opacity(0.45), radius: 5)

            Spacer(minLength: 0)
        }
        .padding(compact ? 9 : 13)
        .background(ArenaPalette.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(ArenaPalette.chromeLine, lineWidth: 1)
        }
    }

    private var statusTitle: String {
        switch store.phase {
        case .situationPreview: "3P WINDOW\nREADING"
        case .revealingCards, .decisionActive: "3P WINDOW\nFORMING"
        case .actionResolving: "ACTION\nRUNNING"
        case .situationSettling: "NEXT\nSETUP"
        case .possessionEnded, .review: "REVIEW\nREADY"
        }
    }
}

private struct ArenaActionDeck: View {
    let store: GameStore
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        Group {
            switch store.phase {
            case .situationPreview:
                if store.presentationStage == .showingOutcome || store.presentationStage == .awaitingNextSituation {
                    ArenaDeckMessage(message: "次の局面を確認中…", compact: compact)
                } else {
                    ArenaPreviewDeck(
                        store: store,
                        compact: compact,
                        onShowOverlayControls: onShowOverlayControls
                    )
                }
            case .revealingCards, .situationSettling, .possessionEnded, .review:
                ArenaDeckMessage(message: store.phasePrompt, compact: compact)
            case .decisionActive, .actionResolving:
                ArenaDecisionDeck(
                    store: store,
                    compact: compact,
                    onShowOverlayControls: onShowOverlayControls
                )
            }
        }
    }
}

private struct ArenaPreviewDeck: View {
    let store: GameStore
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        HStack(spacing: compact ? 7 : 11) {
            ArenaDeckUtilityRail(
                replayEnabled: !store.recentActionNames.isEmpty,
                onShowOverlayControls: onShowOverlayControls,
                onReplay: store.replayLastAction,
                compact: compact
            )
            .frame(width: compact ? 78 : 112)

            ArenaCardRow(compact: compact) {
                ForEach(PreviewCardSlot.coreHand) { slot in
                    ArenaCardFace(
                        title: slot.title,
                        detail: "READY",
                        duration: slot.duration,
                        accent: slot.accent,
                        artworkCandidates: slot.artworkCandidates,
                        isSelected: false,
                        compact: compact
                    )
                }
            }

            ArenaDeckCTA(
                title: "カードを開く",
                detail: "状況を確認して\n手札を選ぼう",
                enabled: store.canBeginSituationBriefing,
                action: store.beginSituationBriefing,
                compact: compact
            )
            .frame(width: compact ? 112 : 164)
        }
        .arenaDeckSurface(compact: compact)
    }
}

private struct ArenaDecisionDeck: View {
    let store: GameStore
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        HStack(spacing: compact ? 7 : 11) {
            ArenaDeckUtilityRail(
                replayEnabled: !store.recentActionNames.isEmpty,
                onShowOverlayControls: onShowOverlayControls,
                onReplay: store.replayLastAction,
                compact: compact
            )
            .frame(width: compact ? 78 : 112)

            ArenaCardRow(compact: compact) {
                ForEach(store.visibleCards) { card in
                    Button {
                        store.selectCard(card.cardID)
                    } label: {
                        ArenaCardFace(
                            title: card.displayNameEN.uppercased(),
                            detail: card.revealedRank.map { "RANK #\($0)" } ?? card.displayNameJP,
                            duration: String(format: "%.1f秒", card.executionDuration),
                            accent: cardAccent(for: card.category),
                            artworkCandidates: cardArtworkCandidates(for: card.category),
                            isSelected: card.isSelected,
                            compact: compact
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!store.canSelectCards)
                    .opacity(store.canSelectCards || card.isSelected ? 1 : 0.56)
                    .accessibilityHint(
                        card.revealedRank == nil
                            ? L10n.string("game.cardHiddenRating", fallback: "選択後に評価が表示されます。")
                            : ""
                    )
                }
            }

            if store.phase == .actionResolving {
                ArenaDeckCTA(
                    title: "プレー中",
                    detail: "コート中央の\n判定を確認",
                    enabled: false,
                    action: {},
                    compact: compact
                )
                .frame(width: compact ? 112 : 164)
                .opacity(0.83)
            } else {
                ArenaDeckCTA(
                    title: "1枚選ぶ",
                    detail: "最適な戦術を\n選択しよう",
                    enabled: false,
                    action: {},
                    compact: compact
                )
                .frame(width: compact ? 112 : 164)
                .opacity(0.83)
            }
        }
        .arenaDeckSurface(compact: compact)
    }
}

private enum ArenaMomentLayout {
    static let compactWidthRatio: CGFloat = 0.74
    static let regularWidthRatio: CGFloat = 0.60
    static let compactHeightRatio: CGFloat = 0.64
    static let regularHeightRatio: CGFloat = 0.48
}

private struct ArenaOutcomeHero: View {
    let feedback: TacticalOutcomeFeedback
    let remainingClock: TimeInterval
    let compact: Bool
    let showsNextSituationAction: Bool
    let onContinueToNextSituation: () -> Void

    var body: some View {
        VStack(spacing: compact ? 8 : 13) {
            HStack(spacing: compact ? 6 : 9) {
                Image(systemName: "scope")
                    .font(.system(size: compact ? 13 : 18, weight: .black))
                Text(feedback.isShotClockViolation ? "SHOT CLOCK" : "DECISION RESULT")
                    .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                    .tracking(compact ? 1 : 1.5)
                Spacer(minLength: 0)
                Image(systemName: feedback.symbolName)
                    .font(.system(size: compact ? 15 : 21, weight: .black))
            }
            .foregroundStyle(ArenaPalette.white.opacity(0.88))

            VStack(spacing: compact ? 2 : 4) {
                Text(feedback.isShotClockViolation ? "ポゼッション終了" : "選択の判定")
                    .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(ArenaPalette.white.opacity(0.72))

                Text(feedback.choiceLabel)
                    .font(.system(size: compact ? 40 : 64, weight: .black, design: .rounded))
                    .foregroundStyle(feedback.choiceTone.arenaColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.52)
                    .shadow(color: feedback.choiceTone.arenaColor.opacity(0.50), radius: compact ? 8 : 14)
            }

            if feedback.isShotClockViolation {
                Text(String(format: "%.1f", max(0, remainingClock)))
                    .font(.system(size: compact ? 54 : 84, weight: .black, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ArenaPalette.alert)
                    .lineLimit(1)
                    .shadow(color: ArenaPalette.alert.opacity(0.48), radius: compact ? 9 : 15)
                    .accessibilityIdentifier("game.outcome.shot-clock")
            }

            Rectangle()
                .fill(ArenaPalette.white.opacity(0.18))
                .frame(height: compact ? 1 : 2)

            VStack(spacing: compact ? 3 : 5) {
                Text("コートの状況")
                    .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(ArenaPalette.white.opacity(0.72))

                Text(feedback.situationLabel)
                    .font(.system(size: compact ? 22 : 34, weight: .black, design: .rounded))
                    .foregroundStyle(feedback.situationTone.arenaColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)

                Text(feedback.situationDetail)
                    .font(.system(size: compact ? 10 : 14, weight: .bold, design: .rounded))
                    .foregroundStyle(ArenaPalette.white.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .lineLimit(compact ? 2 : 1)
                    .minimumScaleFactor(0.68)
            }

            if showsNextSituationAction {
                Button(action: onContinueToNextSituation) {
                    Label("次のシチュエーションを確認", systemImage: "arrow.right.circle.fill")
                        .font(.system(size: compact ? 12 : 17, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, compact ? 15 : 22)
                        .padding(.vertical, compact ? 10 : 14)
                        .background(ArenaPalette.yellow, in: RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("game.outcome.next-situation")
            }
        }
        .padding(compact ? 16 : 25)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: compact ? 18 : 26, style: .continuous)
                .fill(ArenaPalette.black.opacity(0.95))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 18 : 26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    feedback.choiceTone.arenaColor.opacity(0.27),
                                    ArenaPalette.navy.opacity(0.68),
                                    feedback.situationTone.arenaColor.opacity(0.23)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 18 : 26, style: .continuous)
                .stroke(feedback.situationTone.arenaColor, lineWidth: compact ? 2 : 3)
                .shadow(color: feedback.choiceTone.arenaColor.opacity(0.55), radius: compact ? 12 : 20)
        }
        .shadow(color: ArenaPalette.black.opacity(0.72), radius: compact ? 10 : 18, y: 7)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(feedback.isShotClockViolation ? "ショットクロックが" : "選択の判定は")\(feedback.choiceLabel)。コートの状況は\(feedback.situationLabel)。\(feedback.situationDetail)")
        .accessibilityIdentifier("game.outcome.hero")
    }
}

private struct ArenaCourtOutcomeBanner: View {
    let feedback: TacticalOutcomeFeedback
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 7 : 10) {
            Image(systemName: feedback.symbolName)
                .font(.system(size: compact ? 16 : 22, weight: .black))
                .foregroundStyle(feedback.situationTone.arenaColor)
                .frame(width: compact ? 23 : 31)

            VStack(alignment: .leading, spacing: compact ? 1 : 3) {
                Text("選択: \(feedback.choiceLabel)")
                    .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                    .foregroundStyle(feedback.choiceTone.arenaColor)

                Text("結果: \(feedback.situationLabel)")
                    .font(.system(size: compact ? 10 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(ArenaPalette.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                if !compact {
                    Text(feedback.situationDetail)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(ArenaPalette.white.opacity(0.72))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 9 : 13)
        .padding(.vertical, compact ? 7 : 10)
        .background(ArenaPalette.black.opacity(0.91), in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(feedback.situationTone.arenaColor, lineWidth: compact ? 1.5 : 2)
        }
        .shadow(color: feedback.situationTone.arenaColor.opacity(0.28), radius: compact ? 5 : 9, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("選択は\(feedback.choiceLabel)。結果は\(feedback.situationLabel)。\(feedback.situationDetail)")
    }
}

private struct ArenaOutcomePanel: View {
    let feedback: TacticalOutcomeFeedback
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 6) {
            HStack(spacing: compact ? 4 : 6) {
                Image(systemName: feedback.symbolName)
                    .font(.system(size: compact ? 12 : 17, weight: .black))
                    .foregroundStyle(feedback.situationTone.arenaColor)

                Text("判定")
                    .font(.system(size: compact ? 7 : 9, weight: .black))
                    .tracking(compact ? 0.5 : 0.8)
                    .foregroundStyle(ArenaPalette.white.opacity(0.66))
            }

            Text(feedback.choiceLabel)
                .font(.system(size: compact ? 15 : 21, weight: .black, design: .rounded))
                .foregroundStyle(feedback.choiceTone.arenaColor)
                .lineLimit(1)
                .minimumScaleFactor(0.68)

            Text(feedback.situationLabel)
                .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                .foregroundStyle(ArenaPalette.white)
                .lineLimit(1)
                .minimumScaleFactor(0.68)

            Text(compact ? feedback.situationDetail : feedback.choiceDetail)
                .font(.system(size: compact ? 7 : 9, weight: .bold))
                .foregroundStyle(ArenaPalette.white.opacity(0.72))
                .lineLimit(compact ? 2 : 3)
                .minimumScaleFactor(0.72)

            if !compact {
                Text(feedback.situationDetail)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(feedback.situationTone.arenaColor)
                    .lineLimit(2)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(compact ? 9 : 12)
        .background(ArenaPalette.raised, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(feedback.situationTone.arenaColor, lineWidth: compact ? 1.5 : 2)
        }
        .shadow(color: feedback.situationTone.arenaColor.opacity(0.26), radius: compact ? 5 : 9, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("カードの判定は\(feedback.choiceLabel)。局面は\(feedback.situationLabel)。\(feedback.choiceDetail)。\(feedback.situationDetail)")
    }
}

private extension TacticalOutcomeTone {
    var arenaColor: Color {
        switch self {
        case .positive:
            ArenaPalette.success
        case .caution:
            ArenaPalette.yellow
        case .negative:
            ArenaPalette.alert
        }
    }
}

private struct ArenaDeckUtilityRail: View {
    let replayEnabled: Bool
    let onShowOverlayControls: () -> Void
    let onReplay: () -> Void
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 5 : 8) {
            ArenaDeckUtilityButton(title: "配置を確認", icon: "magnifyingglass", enabled: true, action: onShowOverlayControls, compact: compact)
            ArenaDeckUtilityButton(title: "直前を再生", icon: "play.fill", enabled: replayEnabled, action: onReplay, compact: compact)
        }
    }
}

private struct ArenaDeckUtilityButton: View {
    let title: String
    let icon: String
    let enabled: Bool
    let action: () -> Void
    let compact: Bool

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 2 : 4) {
                Image(systemName: icon)
                    .font(.system(size: compact ? 14 : 18, weight: .black))
                Text(title)
                    .font(.system(size: compact ? 8 : 10, weight: .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.66)
            }
            .foregroundStyle(enabled ? ArenaPalette.white : ArenaPalette.muted.opacity(0.42))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ArenaPalette.raised, in: RoundedRectangle(cornerRadius: compact ? 7 : 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 7 : 9, style: .continuous)
                    .stroke(ArenaPalette.innerLine, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct ArenaCardRow<Content: View>: View {
    let compact: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { geometry in
            let spacing = compact ? 5.0 : 9.0
            let width = max(52, (geometry.size.width - (spacing * 4)) / 5)
            HStack(spacing: spacing) {
                content()
                    .frame(width: width)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }
}

private struct ArenaCardFace: View {
    let title: String
    let detail: String
    let duration: String
    let accent: Color
    let artworkCandidates: [String]
    let isSelected: Bool
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 2 : 4) {
            Rectangle()
                .fill(accent)
                .frame(height: compact ? 3 : 5)

            ArenaArtworkImage(candidates: artworkCandidates, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 29 : 48)
                .clipped()
                .padding(.horizontal, compact ? 4 : 6)
                .padding(.top, compact ? 3 : 5)

            Text(title)
                .font(.system(size: compact ? 8 : 12, weight: .black))
                .foregroundStyle(ArenaPalette.white)
                .lineLimit(1)
                .minimumScaleFactor(0.56)

            Text(detail)
                .font(.system(size: compact ? 7 : 9, weight: .bold))
                .foregroundStyle(isSelected ? ArenaPalette.black.opacity(0.78) : accent)
                .lineLimit(1)
                .minimumScaleFactor(0.58)

            Text(duration)
                .font(.system(size: compact ? 7 : 9, weight: .bold, design: .monospaced))
                .foregroundStyle(isSelected ? ArenaPalette.black.opacity(0.66) : ArenaPalette.muted)
                .lineLimit(1)
        }
        .padding(.bottom, compact ? 4 : 6)
        .background(isSelected ? ArenaPalette.yellow : ArenaPalette.black, in: RoundedRectangle(cornerRadius: compact ? 7 : 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 7 : 9, style: .continuous)
                .stroke(isSelected ? ArenaPalette.white : ArenaPalette.chromeLine, lineWidth: isSelected ? 2 : 1)
        }
    }
}

private struct ArenaDeckCTA: View {
    let title: String
    let detail: String
    let enabled: Bool
    let action: () -> Void
    let compact: Bool

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 4 : 6) {
                Image(systemName: "play.fill")
                    .font(.system(size: compact ? 21 : 28, weight: .black))
                Text(title)
                    .font(.system(size: compact ? 14 : 20, weight: .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                Text(detail)
                    .font(.system(size: compact ? 8 : 10, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundStyle(ArenaPalette.black)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ArenaPalette.yellow, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                    .stroke(ArenaPalette.white.opacity(0.58), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.54)
    }
}

private struct ArenaDeckMessage: View {
    let message: String
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 10 : 14) {
            ProgressView()
                .tint(ArenaPalette.yellow)
            VStack(alignment: .leading, spacing: 2) {
                Text("TACTICAL BOARD")
                    .font(.system(size: compact ? 8 : 10, weight: .black))
                    .tracking(0.8)
                    .foregroundStyle(ArenaPalette.yellow)
                Text(message)
                    .font(.system(size: compact ? 12 : 17, weight: .black))
                    .foregroundStyle(ArenaPalette.white)
            }
            Spacer()
        }
        .arenaDeckSurface(compact: compact)
    }
}

private struct ArenaArtworkImage: View {
    let candidates: [String]
    let contentMode: ContentMode

    init(candidates: [String], contentMode: ContentMode = .fit) {
        self.candidates = candidates
        self.contentMode = contentMode
    }

    var body: some View {
        Group {
            if let image = candidates.lazy.compactMap({ KannyArtwork.image(named: $0) }).first {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            }
        }
    }
}

private extension View {
    func arenaDeckSurface(compact: Bool) -> some View {
        padding(compact ? 8 : 11)
            .background(ArenaPalette.surface, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                    .stroke(ArenaPalette.chromeLine, lineWidth: 1)
            }
    }
}

private func cardArtworkCandidates(for category: OffensiveCategory) -> [String] {
    switch category {
    case .backdoor, .straightCut:
        ["tactic-card-backdoor-v2", "tactic-card-route-v1"]
    case .flare:
        ["tactic-card-flare-v2", "tactic-card-route-v1"]
    case .reScreen, .screenFlip:
        ["tactic-card-rescreen-v2", "tactic-card-route-v1"]
    case .curl:
        ["tactic-card-curl-v2", "tactic-card-route-v1"]
    case .hold:
        ["tactic-card-hold-v2", "tactic-card-route-v1"]
    case .pinDown, .relocate, .ghostScreen, .slip, .dribbleHandOff, .ballScreen:
        ["tactic-card-route-v1"]
    }
}

private struct TacticalBoardLayout {
    let size: CGSize

    var isCompact: Bool {
        size.width < 920 || size.height < 520
    }

    var padding: CGFloat { isCompact ? 8 : 14 }
    var gap: CGFloat { isCompact ? 7 : 11 }

    var headerHeight: CGFloat {
        min(max(size.height * 0.13, isCompact ? 50 : 60), 78)
    }

    var handHeight: CGFloat {
        min(max(size.height * 0.31, isCompact ? 122 : 158), isCompact ? 150 : 214)
    }

    var boardHeight: CGFloat {
        max(
            isCompact ? 165 : 240,
            size.height - (padding * 2) - headerHeight - handHeight - (gap * 2)
        )
    }

    var insightWidth: CGFloat {
        min(max(size.width * 0.22, isCompact ? 150 : 185), isCompact ? 205 : 270)
    }
}

private struct TacticalBoardBackground: View {
    var body: some View {
        LinearGradient(
            colors: [KannyPalette.boardPaper, KannyPalette.paper, KannyPalette.boardPaper],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.white.opacity(0.62), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 96)
        }
    }
}

private struct MissionBoardHeader: View {
    let store: GameStore
    let compact: Bool
    let onShowLearningMenu: () -> Void
    let onShowTutorial: () -> Void

    var body: some View {
        HStack(spacing: compact ? 8 : 13) {
            Image(systemName: "scope")
                .font(.system(size: compact ? 17 : 22, weight: .black))
                .foregroundStyle(KannyPalette.warmGold)
                .frame(width: compact ? 27 : 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(KannyStrings.mission.uppercased())
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.68))
                Text(missionText)
                    .font(.system(size: compact ? 14 : 19, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
            .layoutPriority(1)

            Spacer(minLength: 2)

            if !compact {
                ScoreBadge(score: store.score)
            }

            TurnBadge(possession: store.possessionNumber, compact: compact)
            ShotClockBadge(remainingClock: store.remainingClock, isRunning: store.isClockRunning, compact: compact)
            GameMenu(
                store: store,
                compact: compact,
                onShowLearningMenu: onShowLearningMenu,
                onShowTutorial: onShowTutorial
            )
        }
        .padding(.horizontal, compact ? 10 : 15)
        .padding(.vertical, compact ? 7 : 10)
        .background(KannyPalette.navyPanel, in: RoundedRectangle(cornerRadius: compact ? 16 : 21, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 16 : 21, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: KannyPalette.midnight.opacity(0.22), radius: 11, y: 5)
    }

    private var missionText: String {
        "Kannyに3ポイントのチャンスを作れ！"
    }
}

private struct ScoreBadge: View {
    let score: ScoreState

    var body: some View {
        VStack(spacing: 0) {
            Text("SCORE")
                .font(.system(size: 8, weight: .black, design: .rounded))
                .tracking(0.7)
                .foregroundStyle(.white.opacity(0.56))
            Text("\(score.kannyTeam) – \(score.opponent)")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.warmGold)
        }
        .frame(minWidth: 58)
    }
}

private struct TurnBadge: View {
    let possession: Int
    let compact: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text("TURN")
                .font(.system(size: compact ? 7 : 8, weight: .black, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.white.opacity(0.56))
            Text("\(possession) / 5")
                .font(.system(size: compact ? 12 : 16, weight: .black, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(minWidth: compact ? 43 : 55)
    }
}

private struct ShotClockBadge: View {
    let remainingClock: TimeInterval
    let isRunning: Bool
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : 7) {
            Image(systemName: "timer")
                .font(.system(size: compact ? 15 : 20, weight: .bold))
            Text(clockText)
                .font(.system(size: compact ? 19 : 27, weight: .black, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(isRunning ? .white : KannyPalette.warmGold)
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 7 : 9)
        .background(KannyPalette.midnight.opacity(0.76), in: RoundedRectangle(cornerRadius: compact ? 12 : 15, style: .continuous))
    }

    private var clockText: String {
        let precision = remainingClock < 5 ? "%.1f" : "%.0f"
        return String(format: precision, remainingClock)
    }
}

private struct GameMenu: View {
    let store: GameStore
    let compact: Bool
    let onShowLearningMenu: () -> Void
    let onShowTutorial: () -> Void

    var body: some View {
        Menu {
            Section(L10n.string("settings.difficulty", fallback: "難易度")) {
                ForEach(Difficulty.allCases, id: \.rawValue) { difficulty in
                    Button {
                        store.restart(with: difficulty)
                    } label: {
                        Label(
                            difficultyDisplayName(difficulty),
                            systemImage: difficulty == store.difficulty ? "checkmark.circle.fill" : "circle"
                        )
                    }
                }
            }
            Button(action: onShowTutorial) {
                Label("チュートリアル", systemImage: "questionmark.circle.fill")
            }
            Button(action: onShowLearningMenu) {
                Label(KannyStrings.menu, systemImage: "rectangle.grid.2x2.fill")
            }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: compact ? 16 : 20, weight: .black))
                .foregroundStyle(KannyPalette.ink)
                .frame(width: compact ? 35 : 43, height: compact ? 35 : 43)
                .background(KannyPalette.boardPaper, in: RoundedRectangle(cornerRadius: compact ? 11 : 14, style: .continuous))
        }
        .accessibilityLabel(KannyStrings.menu)
    }

    private func difficultyDisplayName(_ difficulty: Difficulty) -> String {
        switch difficulty {
        case .easy:
            return L10n.string("difficulty.easy", fallback: "イージー")
        case .normal:
            return L10n.string("difficulty.normal", fallback: "ノーマル")
        case .hard:
            return L10n.string("difficulty.hard", fallback: "ハード")
        }
    }
}

private struct CourtBoard: View {
    let store: GameStore
    let reducedMotion: Bool
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            CourtSceneView(state: store.courtState, reducedMotion: reducedMotion)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 17 : 23, style: .continuous))

            CourtIdentityPlate(compact: compact)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(compact ? 9 : 13)
                .allowsHitTesting(false)

            HStack(spacing: 7) {
                if !store.recentActionNames.isEmpty {
                    Text(store.recentActionNames.joined(separator: " → "))
                        .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(.black.opacity(0.58), in: Capsule())
                }

                Spacer(minLength: 0)

                CourtControlButton(
                    icon: "backward.frame.fill",
                    label: KannyStrings.replay,
                    enabled: !store.recentActionNames.isEmpty,
                    action: store.replayLastAction
                )
                CourtControlButton(
                    icon: "scope",
                    label: KannyStrings.overlay,
                    enabled: true,
                    action: onShowOverlayControls
                )
            }
            .padding(compact ? 9 : 13)
        }
        .background(KannyPalette.midnight, in: RoundedRectangle(cornerRadius: compact ? 17 : 23, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 17 : 23, style: .continuous)
                .stroke(.white.opacity(0.22), lineWidth: 1)
        }
        .shadow(color: KannyPalette.midnight.opacity(0.24), radius: 12, y: 6)
    }
}

private struct CourtIdentityPlate: View {
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 5 : 8) {
            KannyArtworkImage("kanny-court-player-v1")
                .frame(width: compact ? 40 : 54, height: compact ? 44 : 61)
                .clipped()

            VStack(alignment: .leading, spacing: 1) {
                Text("KANNY")
                    .font(.system(size: compact ? 11 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.warmGold)
                Text("SHOOTER")
                    .font(.system(size: compact ? 7 : 8, weight: .black, design: .rounded))
                    .tracking(0.7)
                    .foregroundStyle(.white.opacity(0.80))
            }
        }
        .padding(.trailing, compact ? 7 : 9)
        .padding(.vertical, compact ? 4 : 5)
        .background(KannyPalette.navyPanel.opacity(0.86), in: Capsule())
        .overlay {
            Capsule().stroke(.white.opacity(0.17), lineWidth: 1)
        }
    }
}

private struct CourtControlButton: View {
    let icon: String
    let label: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(enabled ? .white : .white.opacity(0.38))
                .frame(width: 32, height: 32)
                .background(KannyPalette.navyPanel.opacity(0.86), in: Circle())
                .overlay { Circle().stroke(.white.opacity(0.19), lineWidth: 1) }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

private struct DefenseInsightPanel: View {
    let defenseTitle: String
    let compact: Bool
    let onShowOverlayControls: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 10) {
            Text("DEFENSE READ")
                .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(KannyPalette.warmGold)

            Text(defenseTitle)
                .font(.system(size: compact ? 13 : 17, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.7)

            KannyArtworkImage("defense-template-toplock-v1")
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                        .stroke(.white.opacity(0.16), lineWidth: 1)
                }

            Text("守備が消すレーンと、空く場所を読む。")
                .font(.system(size: compact ? 9 : 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            Button(action: onShowOverlayControls) {
                Label("読み取り補助", systemImage: "scope")
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.midnight)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 7 : 9)
                    .background(KannyPalette.warmGold, in: RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(compact ? 10 : 14)
        .background(KannyPalette.navyPanel, in: RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: KannyPalette.midnight.opacity(0.20), radius: 10, y: 5)
    }
}

private struct GameInteractionPanel: View {
    let store: GameStore
    let compact: Bool

    var body: some View {
        Group {
            switch store.phase {
            case .situationPreview:
                HandPreviewPanel(store: store, compact: compact)
            case .revealingCards:
                BoardStateMessage(message: store.phasePrompt, icon: "rectangle.on.rectangle.angled", compact: compact)
            case .decisionActive, .actionResolving:
                CardDecisionPanel(store: store, compact: compact)
            case .situationSettling:
                BoardStateMessage(message: store.phasePrompt, icon: "arrow.triangle.2.circlepath", compact: compact)
            case .possessionEnded:
                BoardStateMessage(message: store.phasePrompt, icon: "flag.checkered", compact: compact)
            case .review:
                BoardStateMessage(message: store.phasePrompt, icon: "list.clipboard", compact: compact)
            }
        }
    }
}

private struct HandPreviewPanel: View {
    let store: GameStore
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 9 : 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("HAND / PLAY CARDS")
                    .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                    .tracking(0.9)
                    .foregroundStyle(KannyPalette.warmGold)
                Text(store.situationTitle)
                    .font(.system(size: compact ? 12 : 17, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(store.phasePrompt)
                    .font(.system(size: compact ? 9 : 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.70))
                    .lineLimit(2)
            }
            .frame(width: compact ? 90 : 125, alignment: .leading)

            GeometryReader { geometry in
                let cardWidth = max(50, (geometry.size.width - (compact ? 18 : 32)) / 5)
                HStack(spacing: compact ? 4 : 7) {
                    ForEach(PreviewCardSlot.coreHand) { slot in
                        LockedTacticalCard(slot: slot, compact: compact)
                            .frame(width: cardWidth)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }

            Button(action: store.beginSituationBriefing) {
                VStack(spacing: 2) {
                    Image(systemName: "rectangle.stack.fill")
                        .font(.system(size: compact ? 16 : 20, weight: .black))
                    Text(L10n.openCards)
                        .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                }
                .foregroundStyle(KannyPalette.midnight)
                .frame(minWidth: compact ? 66 : 90, minHeight: compact ? 61 : 78)
                .background(KannyPalette.warmGold, in: RoundedRectangle(cornerRadius: compact ? 13 : 17, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!store.canBeginSituationBriefing)
            .opacity(store.canBeginSituationBriefing ? 1 : 0.48)
        }
        .padding(compact ? 11 : 15)
        .background(KannyPalette.navyPanel, in: RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct LockedTacticalCard: View {
    let slot: PreviewCardSlot
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 2 : 3) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(slot.accent)
                .frame(height: compact ? 4 : 6)
                .padding(.horizontal, compact ? 4 : 5)
                .padding(.top, compact ? 4 : 5)

            KannyArtworkImage("tactic-card-route-v1", contentMode: .fill)
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 25 : 39)
                .padding(.horizontal, compact ? 5 : 7)
                .clipped()
                .opacity(0.38)

            Text(slot.title)
                .font(.system(size: compact ? 7 : 9, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.76))
                .lineLimit(1)
                .minimumScaleFactor(0.58)
            Text("LOCKED")
                .font(.system(size: compact ? 7 : 8, weight: .black, design: .rounded))
                .tracking(0.7)
                .foregroundStyle(slot.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, compact ? 3 : 5)
        .background(KannyPalette.boardPaper, in: RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                .stroke(.white.opacity(0.36), lineWidth: 1)
        }
        .accessibilityLabel("\(slot.title)、未公開のカード")
    }
}

private struct PreviewCardSlot: Identifiable {
    let title: String
    let accent: Color
    let duration: String
    let artworkCandidates: [String]

    var id: String { title }

    static let coreHand: [PreviewCardSlot] = [
        PreviewCardSlot(title: "BACKDOOR", accent: ArenaPalette.yellow, duration: "1.0秒", artworkCandidates: ["tactic-card-backdoor-v2", "tactic-card-route-v1"]),
        PreviewCardSlot(title: "FLARE", accent: ArenaPalette.electricBlue, duration: "1.5秒", artworkCandidates: ["tactic-card-flare-v2", "tactic-card-route-v1"]),
        PreviewCardSlot(title: "RE-SCREEN", accent: ArenaPalette.yellow, duration: "1.4秒", artworkCandidates: ["tactic-card-rescreen-v2", "tactic-card-route-v1"]),
        PreviewCardSlot(title: "CURL", accent: ArenaPalette.electricBlue, duration: "1.2秒", artworkCandidates: ["tactic-card-curl-v2", "tactic-card-route-v1"]),
        PreviewCardSlot(title: "HOLD", accent: ArenaPalette.muted, duration: "0.5秒", artworkCandidates: ["tactic-card-hold-v2", "tactic-card-route-v1"])
    ]
}

private struct CardDecisionPanel: View {
    let store: GameStore
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("HAND / PLAY CARDS")
                        .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(KannyPalette.warmGold)
                    Text(store.phase == .actionResolving ? "アクション解決中" : "次の一手を選ぼう")
                        .font(.system(size: compact ? 11 : 14, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(store.defenseTitle)
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.warmGold)
                    .lineLimit(1)
                if store.phase == .actionResolving {
                    ProgressView()
                        .tint(KannyPalette.warmGold)
                }
            }

            GeometryReader { geometry in
                let cardWidth = max(60, (geometry.size.width - (compact ? 20 : 32)) / 5)
                HStack(spacing: compact ? 5 : 8) {
                    ForEach(store.visibleCards) { card in
                        TacticalChoiceCard(card: card, isEnabled: store.canSelectCards, compact: compact) {
                            store.selectCard(card.cardID)
                        }
                        .frame(width: cardWidth)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        .padding(compact ? 10 : 14)
        .background(KannyPalette.navyPanel, in: RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct TacticalChoiceCard: View {
    let card: TacticalCardPresentation
    let isEnabled: Bool
    let compact: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 2 : 3) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(accent)
                    .frame(height: compact ? 4 : 6)
                    .padding(.horizontal, compact ? 4 : 5)
                    .padding(.top, compact ? 4 : 5)

                KannyArtworkImage("tactic-card-route-v1", contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: compact ? 25 : 39)
                    .padding(.horizontal, compact ? 5 : 7)
                    .clipped()

                Text(card.displayNameEN.uppercased())
                    .font(.system(size: compact ? 7 : 9, weight: .black, design: .rounded))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(card.displayNameJP)
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let rank = card.revealedRank, let stars = card.revealedStars {
                    HStack(spacing: 2) {
                        Text("#\(rank)")
                            .font(.system(size: compact ? 7 : 8, weight: .black, design: .rounded))
                            .foregroundStyle(KannyPalette.ink.opacity(0.62))
                        TacticalStarRating(stars: stars, compact: compact)
                    }
                } else {
                    Text("???")
                        .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(KannyPalette.ink.opacity(0.35))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, compact ? 3 : 5)
            .background(
                card.isSelected ? KannyPalette.warmGold.opacity(0.94) : .white,
                in: RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                    .stroke(card.isSelected ? .white : accent.opacity(0.70), lineWidth: card.isSelected ? 2.5 : 1.5)
            }
            .shadow(color: .black.opacity(card.isSelected ? 0.25 : 0.10), radius: card.isSelected ? 6 : 3, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled || card.isSelected ? 1 : 0.72)
        .accessibilityHint(
            card.revealedRank == nil
                ? L10n.string("game.cardHiddenRating", fallback: "選択後に評価が表示されます。")
                : ""
        )
    }

    private var accent: Color {
        cardAccent(for: card.category)
    }
}

private func cardAccent(for category: OffensiveCategory) -> Color {
    switch category {
    case .pinDown, .reScreen:
        return KannyPalette.gold
    case .flare, .curl:
        return KannyPalette.teal
    case .backdoor, .straightCut:
        return KannyPalette.coral
    case .relocate, .ghostScreen:
        return Color(red: 0.30, green: 0.39, blue: 0.74)
    case .slip, .dribbleHandOff, .ballScreen, .screenFlip, .hold:
        return KannyPalette.ink
    }
}

private struct TacticalStarRating: View {
    let stars: Int
    let compact: Bool

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= stars ? "star.fill" : "star")
                    .font(.system(size: compact ? 5 : 7, weight: .bold))
                    .foregroundStyle(index <= stars ? KannyPalette.gold : KannyPalette.ink.opacity(0.18))
            }
        }
    }
}

private struct BoardStateMessage: View {
    let message: String
    let icon: String
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 10 : 14) {
            Image(systemName: icon)
                .font(.system(size: compact ? 19 : 25, weight: .black))
                .foregroundStyle(KannyPalette.warmGold)
            Text(message)
                .font(.system(size: compact ? 13 : 17, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            ProgressView()
                .tint(KannyPalette.warmGold)
        }
        .padding(compact ? 14 : 18)
        .background(KannyPalette.navyPanel, in: RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 17 : 22, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct TacticalOverlayControls: View {
    let store: GameStore

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.string("game.overlays", fallback: "戦術オーバーレイ")) {
                    Toggle(L10n.string("game.overlay.orientation", fallback: "守備者の身体向き"), isOn: toggleBinding(\.showsDefenderOrientation))
                    Toggle(L10n.string("game.overlay.lanes", fallback: "パスコース"), isOn: toggleBinding(\.showsPassingLanes))
                    Toggle(L10n.string("game.overlay.protected", fallback: "守られているスペース"), isOn: toggleBinding(\.showsProtectedSpace))
                    Toggle(L10n.string("game.overlay.screens", fallback: "スクリーン位置"), isOn: toggleBinding(\.showsScreenLocations))
                }
                Text(L10n.string("game.overlayHint", fallback: "答えを直接示さず、守備の向きや役割を読むための補助です。"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle(KannyStrings.overlay)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(KannyStrings.close) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func toggleBinding(_ keyPath: WritableKeyPath<TacticalOverlayOptions, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.overlayOptions[keyPath: keyPath] },
            set: { store.setOverlay(keyPath, enabled: $0) }
        )
    }
}
