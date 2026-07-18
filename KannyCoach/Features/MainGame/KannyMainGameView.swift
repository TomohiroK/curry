import SwiftUI

struct KannyMainGameView: View {
    let store: GameStore
    let onShowLearningMenu: () -> Void

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @State private var showsOverlayControls = false
    @State private var showsReview = false

    var body: some View {
        GeometryReader { geometry in
            let hudHeight = max(58, geometry.size.height * 0.09)
            let courtHeight = max(210, geometry.size.height * 0.70)

            VStack(spacing: 7) {
                GameHUDView(store: store, onShowMenu: onShowLearningMenu)
                    .frame(height: hudHeight)

                ZStack(alignment: .bottomTrailing) {
                    CourtSceneView(
                        state: store.courtState,
                        reducedMotion: accessibilityReduceMotion
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(.white.opacity(0.20), lineWidth: 1)
                    }

                    HStack(spacing: 8) {
                        Button {
                            store.replayLastAction()
                        } label: {
                            Image(systemName: "backward.frame.fill")
                        }
                        .accessibilityLabel(KannyStrings.replay)
                        .disabled(store.recentActionNames.isEmpty)

                        Button {
                            showsOverlayControls = true
                        } label: {
                            Image(systemName: "scope")
                        }
                        .accessibilityLabel(KannyStrings.overlay)
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(KannyPalette.ink)
                    .padding(9)
                    .background(.white.opacity(0.94), in: Capsule())
                    .padding(12)
                }
                .frame(height: courtHeight)

                GameInteractionPanel(store: store)
                    .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.top, 7)
            .padding(.bottom, 8)
            .background(KannyPalette.paper.ignoresSafeArea())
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

private struct GameHUDView: View {
    let store: GameStore
    let onShowMenu: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("KANNY")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(L10n.string("game.team", fallback: "チーム"))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.52))
            }
            Text("\(store.score.kannyTeam)")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink)

            Text("–")
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.36))
            Text("\(store.score.opponent)")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink)
            Text(L10n.string("game.opponent", fallback: "相手"))
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.52))

            Spacer(minLength: 2)

            VStack(spacing: 1) {
                Text(KannyStrings.shotClock)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
                HStack(spacing: 5) {
                    Image(systemName: "timer")
                    Text(clockText)
                }
                .font(.system(size: 25, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                if !store.isClockRunning {
                    Text(KannyStrings.paused)
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(KannyPalette.gold)
                }
            }
            .frame(minWidth: 104)
            .padding(.vertical, 5)
            .padding(.horizontal, 9)
            .background(KannyPalette.ink, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            Menu {
                ForEach(Difficulty.allCases, id: \.rawValue) { difficulty in
                    Button {
                        store.restart(with: difficulty)
                    } label: {
                        Label(difficultyDisplayName(difficulty), systemImage: difficulty == store.difficulty ? "checkmark" : "circle")
                    }
                }
                Divider()
                Button(action: onShowMenu) {
                    Label(KannyStrings.menu, systemImage: "rectangle.grid.2x2")
                }
            } label: {
                VStack(spacing: 1) {
                    Text(difficultyDisplayName(store.difficulty))
                        .font(.system(size: 11, weight: .black, design: .rounded))
                    Text("#\(store.possessionNumber)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundStyle(KannyPalette.ink)
                .frame(minWidth: 55, minHeight: 40)
                .background(KannyPalette.tealSoft, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .accessibilityLabel(KannyStrings.menu)
        }
        .padding(.horizontal, 10)
    }

    private var clockText: String {
        let precision = store.remainingClock < 5 ? "%.1f" : "%.0f"
        return String(format: precision, store.remainingClock)
    }

    private func difficultyDisplayName(_ difficulty: Difficulty) -> String {
        switch difficulty {
        case .easy: L10n.string("difficulty.easy", fallback: "イージー")
        case .normal: L10n.string("difficulty.normal", fallback: "ノーマル")
        case .hard: L10n.string("difficulty.hard", fallback: "ハード")
        }
    }
}

private struct GameInteractionPanel: View {
    let store: GameStore

    var body: some View {
        Group {
            switch store.phase {
            case .situationPreview:
                PreviewControls(store: store)
            case .revealingCards:
                StateMessagePanel(message: store.phasePrompt, icon: "rectangle.on.rectangle.angled")
            case .decisionActive, .actionResolving:
                CardDecisionPanel(store: store)
            case .situationSettling:
                StateMessagePanel(message: store.phasePrompt, icon: "arrow.triangle.2.circlepath")
            case .possessionEnded:
                StateMessagePanel(message: store.phasePrompt, icon: "flag.checkered")
            case .review:
                StateMessagePanel(message: store.phasePrompt, icon: "list.clipboard")
            }
        }
    }
}

private struct PreviewControls: View {
    let store: GameStore

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.situationTitle)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(store.phasePrompt)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.66))
                if !store.recentActionNames.isEmpty {
                    Text(store.recentActionNames.joined(separator: " → "))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(KannyPalette.teal)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button(action: store.openCards) {
                Label(L10n.openCards, systemImage: "rectangle.stack.fill")
            }
            .buttonStyle(KannyPrimaryButtonStyle())
            .disabled(!store.canOpenCards)
            .opacity(store.canOpenCards ? 1 : 0.52)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(KannyPalette.line, lineWidth: 1)
        }
    }
}

private struct CardDecisionPanel: View {
    let store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.phase == .actionResolving ? L10n.string("game.actionInProgress", fallback: "アクション解決中") : store.phasePrompt)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    Text(store.defenseTitle)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(KannyPalette.coral)
                }
                Spacer()
                if store.phase == .actionResolving {
                    ProgressView()
                        .tint(KannyPalette.teal)
                }
            }

            GeometryReader { geometry in
                let width = max(90, (geometry.size.width - 28) / 5)
                HStack(spacing: 7) {
                    ForEach(store.visibleCards) { card in
                        TacticalChoiceCard(card: card, isEnabled: store.canSelectCards) {
                            store.selectCard(card)
                        }
                        .frame(width: width)
                    }
                }
                .frame(width: geometry.size.width, alignment: .center)
            }
            .frame(height: 112)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(KannyPalette.line, lineWidth: 1)
        }
    }
}

private struct TacticalChoiceCard: View {
    let card: TacticalCardPresentation
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                TacticalRouteIcon(category: card.category)
                    .frame(height: 25)
                Text(card.displayNameJP)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.66)
                Text(String(format: "%.1f秒", card.executionDuration))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.55))
                if let rank = card.revealedRank, let stars = card.revealedStars {
                    HStack(spacing: 2) {
                        Text("#\(rank)")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(KannyPalette.ink.opacity(0.66))
                        TacticalStarRating(stars: stars)
                    }
                    .transition(.opacity)
                } else {
                    Color.clear.frame(height: 13)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 3)
            .padding(.vertical, 7)
            .background(card.isSelected ? KannyPalette.gold.opacity(0.23) : KannyPalette.paper, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(card.isSelected ? KannyPalette.gold : KannyPalette.line, lineWidth: card.isSelected ? 2 : 1)
            }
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
}

private struct TacticalRouteIcon: View {
    let category: OffensiveCategory

    var body: some View {
        Canvas { context, size in
            let start = CGPoint(x: size.width * 0.22, y: size.height * 0.73)
            let middle = CGPoint(x: size.width * 0.48, y: size.height * 0.42)
            let end = CGPoint(x: size.width * 0.78, y: size.height * routeEndY)
            let route = Path { path in
                path.move(to: start)
                if isCurved {
                    path.addQuadCurve(to: end, control: middle)
                } else {
                    path.addLine(to: end)
                }
            }
            context.stroke(route, with: .color(KannyPalette.teal), style: .init(lineWidth: 3, lineCap: .round, dash: [5, 3]))
            context.fill(Path(ellipseIn: CGRect(x: start.x - 3.5, y: start.y - 3.5, width: 7, height: 7)), with: .color(KannyPalette.teal))
            context.fill(Path(ellipseIn: CGRect(x: end.x - 4, y: end.y - 4, width: 8, height: 8)), with: .color(KannyPalette.gold))
        }
        .accessibilityHidden(true)
    }

    private var isCurved: Bool {
        switch category {
        case .pinDown, .flare, .curl, .relocate, .reScreen, .screenFlip: true
        case .backdoor, .ghostScreen, .slip, .dribbleHandOff, .ballScreen, .hold, .straightCut: false
        }
    }

    private var routeEndY: CGFloat {
        switch category {
        case .backdoor, .straightCut, .slip: 0.18
        default: 0.35
        }
    }
}

private struct TacticalStarRating: View {
    let stars: Int

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= stars ? "star.fill" : "star")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(index <= stars ? KannyPalette.gold : KannyPalette.ink.opacity(0.2))
            }
        }
    }
}

private struct StateMessagePanel: View {
    let message: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(KannyPalette.teal)
            Text(message)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.ink)
            Spacer()
            ProgressView()
                .tint(KannyPalette.teal)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(KannyPalette.line, lineWidth: 1)
        }
    }
}

private struct TacticalOverlayControls: View {
    let store: GameStore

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
        }
    }

    private func toggleBinding(_ keyPath: WritableKeyPath<TacticalOverlayOptions, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.overlayOptions[keyPath: keyPath] },
            set: { store.setOverlay(keyPath, enabled: $0) }
        )
    }
}
