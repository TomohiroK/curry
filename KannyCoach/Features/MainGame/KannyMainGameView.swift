import SwiftUI

struct KannyMainGameView: View {
    let store: GameStore
    let onShowLearningMenu: () -> Void

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @State private var showsOverlayControls = false
    @State private var showsReview = false

    var body: some View {
        GeometryReader { geometry in
            let layout = TacticalBoardLayout(size: geometry.size)

            VStack(spacing: layout.gap) {
                MissionBoardHeader(
                    store: store,
                    compact: layout.isCompact,
                    onShowLearningMenu: onShowLearningMenu
                )
                .frame(height: layout.headerHeight)

                HStack(spacing: layout.gap) {
                    CourtBoard(
                        store: store,
                        reducedMotion: accessibilityReduceMotion,
                        compact: layout.isCompact,
                        onShowOverlayControls: { showsOverlayControls = true }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    DefenseInsightPanel(
                        defenseTitle: store.defenseTitle,
                        compact: layout.isCompact,
                        onShowOverlayControls: { showsOverlayControls = true }
                    )
                    .frame(width: layout.insightWidth)
                }
                .frame(height: layout.boardHeight)

                GameInteractionPanel(store: store, compact: layout.isCompact)
                    .frame(height: layout.handHeight)
            }
            .padding(layout.padding)
            .background(TacticalBoardBackground().ignoresSafeArea())
        }
        .onChange(of: store.phase) { _, phase in
            guard phase == .possessionEnded else { return }
            store.enterReview()
            showsReview = true
        }
        .sheet(isPresented: $showsReview) {
            PossessionReviewView(
                decisions: store.reviewDecisions,
                outcomeTitle: store.reviewOutcomeTitle,
                outcomeDetail: store.reviewOutcomeDetail,
                onContinue: {
                    showsReview = false
                    store.reset()
                },
                onRetry: {
                    showsReview = false
                    store.reset()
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
            GameMenu(store: store, compact: compact, onShowLearningMenu: onShowLearningMenu)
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

            Button(action: store.openCards) {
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
            .disabled(!store.canOpenCards)
            .opacity(store.canOpenCards ? 1 : 0.48)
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

    var id: String { title }

    static let coreHand: [PreviewCardSlot] = [
        PreviewCardSlot(title: "PIN DOWN", accent: KannyPalette.gold),
        PreviewCardSlot(title: "FLARE", accent: KannyPalette.teal),
        PreviewCardSlot(title: "BACKDOOR", accent: KannyPalette.coral),
        PreviewCardSlot(title: "CURL", accent: Color(red: 0.30, green: 0.39, blue: 0.74)),
        PreviewCardSlot(title: "CUT", accent: KannyPalette.ink)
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
                            store.selectCard(card)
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
