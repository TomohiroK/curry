import SwiftUI

struct ReviewDecisionPresentation: Hashable, Identifiable {
    let id: UUID
    let situationTitle: String
    let selectedCardName: String
    let selectedCardEnglishName: String
    let contextualRank: Int
    let stars: Int
    let predictedCardName: String
    let defensePatternName: String
    let positionExplanation: String
    let defenseExplanation: String
    let courtChangeSummary: String
    let betterAlternativeName: String?
    let startingClock: TimeInterval
    let decisionElapsed: TimeInterval
    let actionDuration: TimeInterval
    let remainingClock: TimeInterval
    let endsPossession: Bool
    let startCourtState: CourtSceneState
    let movementCourtState: CourtSceneState
    let resolvedCourtState: CourtSceneState
    let resultTitle: String
    let isMadeThree: Bool
}

struct PossessionReviewView: View {
    let decisions: [ReviewDecisionPresentation]
    let outcomeClock: TimeInterval?
    let onContinue: () -> Void

    @State private var selectedDecisionIndex = 0
    @State private var replayPhase: ReviewReplayPhase = .starting
    @State private var replayTask: Task<Void, Never>?
    @State private var isAutoReplaying = true
    @State private var hasCompletedFullReplay = false

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 460 || geometry.size.width < 940
            let boardSize = ReviewBoardLayout.fittedSize(in: geometry.size)

            ReviewPlaybackBoard(
                decisions: decisions,
                selectedDecisionIndex: selectedDecisionIndex,
                phase: replayPhase,
                outcomeClock: outcomeClock,
                compact: compact,
                allowsManualNavigation: !isAutoReplaying,
                canContinue: hasCompletedFullReplay && selectedDecisionIndex + 1 == decisions.count,
                onSelectDecision: selectDecision,
                onReplay: replayAllDecisions,
                onContinue: onContinue
            )
            .frame(width: boardSize.width, height: boardSize.height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(KannyPalette.paper.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("game.review.page")
        .interactiveDismissDisabled()
        .onAppear(perform: replayAllDecisions)
        .onDisappear {
            replayTask?.cancel()
        }
    }

    private func selectDecision(_ index: Int) {
        guard decisions.indices.contains(index) else { return }
        isAutoReplaying = false
        selectedDecisionIndex = index
        replaySelectedDecision()
    }

    private func replayAllDecisions() {
        guard !decisions.isEmpty else { return }
        replayTask?.cancel()
        isAutoReplaying = true
        hasCompletedFullReplay = false
        replayTask = Task { @MainActor in
            for index in decisions.indices {
                guard !Task.isCancelled else { return }
                selectedDecisionIndex = index
                replayPhase = .starting

                try? await Task.sleep(nanoseconds: ReviewReplayTiming.startHoldNanoseconds)
                guard !Task.isCancelled else { return }
                replayPhase = .moving

                try? await Task.sleep(nanoseconds: ReviewReplayTiming.movementHoldNanoseconds)
                guard !Task.isCancelled else { return }
                replayPhase = .resolved

                guard index + 1 != decisions.count else {
                    isAutoReplaying = false
                    hasCompletedFullReplay = true
                    return
                }
                try? await Task.sleep(nanoseconds: ReviewReplayTiming.resultHoldNanoseconds)
            }
        }
    }

    private func replaySelectedDecision() {
        guard decisions.indices.contains(selectedDecisionIndex) else { return }
        replayTask?.cancel()
        replayPhase = .starting
        replayTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: ReviewReplayTiming.startHoldNanoseconds)
            guard !Task.isCancelled else { return }
            replayPhase = .moving
            try? await Task.sleep(nanoseconds: ReviewReplayTiming.movementHoldNanoseconds)
            guard !Task.isCancelled else { return }
            replayPhase = .resolved
        }
    }
}

private enum ReviewReplayPhase: Equatable {
    case starting
    case moving
    case resolved
}

private enum ReviewReplayTiming {
    static let startHoldNanoseconds: UInt64 = 650_000_000
    static let movementHoldNanoseconds: UInt64 = 900_000_000
    static let resultHoldNanoseconds: UInt64 = 650_000_000
}

private enum ReviewBoardLayout {
    // A half court is 50 by 47 feet. Keeping that ratio prevents the tactical
    // drawing from becoming a shallow strip when controls are present.
    static let halfCourtAspectRatio: CGFloat = 50 / 47
    static let pageInset: CGFloat = 12

    static func fittedSize(in container: CGSize) -> CGSize {
        let maximumWidth = max(1, container.width - pageInset * 2)
        let maximumHeight = max(1, container.height - pageInset * 2)
        let width = min(maximumWidth, maximumHeight * halfCourtAspectRatio)
        return CGSize(width: width, height: width / halfCourtAspectRatio)
    }
}

private struct ReviewPlaybackBoard: View {
    let decisions: [ReviewDecisionPresentation]
    let selectedDecisionIndex: Int
    let phase: ReviewReplayPhase
    let outcomeClock: TimeInterval?
    let compact: Bool
    let allowsManualNavigation: Bool
    let canContinue: Bool
    let onSelectDecision: (Int) -> Void
    let onReplay: () -> Void
    let onContinue: () -> Void

    private var decision: ReviewDecisionPresentation? {
        decisions.indices.contains(selectedDecisionIndex) ? decisions[selectedDecisionIndex] : nil
    }

    private var courtState: CourtSceneState {
        guard let decision else { return .empty }
        switch phase {
        case .starting:
            return decision.startCourtState
        case .moving:
            return decision.movementCourtState
        case .resolved:
            return decision.resolvedCourtState
        }
    }

    private var phaseTitle: String {
        switch phase {
        case .starting: "開始配置を確認"
        case .moving: "カニーが動く"
        case .resolved: decision?.resultTitle ?? "結果"
        }
    }

    var body: some View {
        ZStack {
            ReviewTacticalBoard(
                startState: decision?.startCourtState ?? .empty,
                displayedState: courtState,
                phase: phase,
                compact: compact
            )
            .clipShape(RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous))
            .accessibilityIdentifier("game.review.replay.board")

            ReviewPlaybackControls(
                decision: decision,
                selectedDecisionIndex: selectedDecisionIndex,
                decisionCount: decisions.count,
                phaseTitle: phaseTitle,
                phase: phase,
                outcomeClock: outcomeClock,
                compact: compact,
                allowsManualNavigation: allowsManualNavigation,
                canContinue: canContinue,
                onPrevious: { selectRelativeDecision(-1) },
                onNext: { selectRelativeDecision(1) },
                onReplay: onReplay,
                onContinue: onContinue
            )
        }
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous)
                .stroke(KannyPalette.teal.opacity(0.50), lineWidth: 2)
        }
        .background(.white, in: RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func selectRelativeDecision(_ offset: Int) {
        let targetIndex = selectedDecisionIndex + offset
        guard decisions.indices.contains(targetIndex) else { return }
        onSelectDecision(targetIndex)
    }
}

private struct ReviewPlaybackControls: View {
    let decision: ReviewDecisionPresentation?
    let selectedDecisionIndex: Int
    let decisionCount: Int
    let phaseTitle: String
    let phase: ReviewReplayPhase
    let outcomeClock: TimeInterval?
    let compact: Bool
    let allowsManualNavigation: Bool
    let canContinue: Bool
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onReplay: () -> Void
    let onContinue: () -> Void

    var body: some View {
        VStack {
            HStack(spacing: compact ? 5 : 7) {
                if decisionCount > 1 && allowsManualNavigation {
                    Button(action: onPrevious) {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(ReviewBoardIconButtonStyle())
                    .disabled(selectedDecisionIndex == 0)
                    .accessibilityIdentifier("game.review.replay.previous")
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("ACTION \(selectedDecisionIndex + 1) / \(decisionCount)")
                        .font(.system(size: compact ? 8 : 9, weight: .black, design: .rounded))
                        .tracking(0.6)
                        .accessibilityIdentifier("game.review.replay.action-count")
                    Text(decision?.selectedCardName ?? phaseTitle)
                        .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundStyle(.white)

                if decisionCount > 1 && allowsManualNavigation {
                    Button(action: onNext) {
                        Image(systemName: "chevron.right")
                    }
                    .buttonStyle(ReviewBoardIconButtonStyle())
                    .disabled(selectedDecisionIndex + 1 == decisionCount)
                    .accessibilityIdentifier("game.review.replay.next")
                }

                Spacer(minLength: 0)

                Text(phaseTitle)
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.9))

                if phase == .resolved {
                    Button(action: onReplay) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(ReviewBoardIconButtonStyle())
                    .accessibilityLabel("再生")
                    .accessibilityIdentifier("game.review.replay")
                }
            }
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 6 : 8)
            .background(KannyPalette.ink.opacity(0.86), in: Capsule())

            Spacer(minLength: 0)

            if phase == .resolved && canContinue {
                HStack(spacing: compact ? 7 : 9) {
                    if let outcomeClock {
                        Text("CLOCK \(String(format: "%.1f", max(0, outcomeClock)))")
                            .font(.system(size: compact ? 10 : 12, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .accessibilityIdentifier("game.review.shot-clock")
                    }

                    Spacer(minLength: 0)

                    Button(action: onContinue) {
                        Label("続ける", systemImage: "arrow.right")
                    }
                    .buttonStyle(ReviewBoardContinueButtonStyle())
                    .accessibilityIdentifier("game.review.continue")
                }
                .padding(compact ? 8 : 10)
                .background(KannyPalette.ink.opacity(0.82), in: Capsule())
            }
        }
        .padding(compact ? 8 : 10)
    }
}

private struct ReviewBoardIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .black))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(.white.opacity(configuration.isPressed ? 0.18 : 0.12), in: Circle())
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

private struct ReviewBoardContinueButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .black, design: .rounded))
            .foregroundStyle(KannyPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(KannyPalette.gold.opacity(configuration.isPressed ? 0.78 : 1), in: Capsule())
            .opacity(configuration.isPressed ? 0.76 : 1)
    }
}

private struct ReviewTacticalBoard: View {
    let startState: CourtSceneState
    let displayedState: CourtSceneState
    let phase: ReviewReplayPhase
    let compact: Bool

    private var markers: [ReviewBoardMarker] {
        ReviewBoardMarker.make(from: displayedState)
    }

    private var startMarkersByID: [String: ReviewBoardMarker] {
        Dictionary(uniqueKeysWithValues: ReviewBoardMarker.make(from: startState).map { ($0.id, $0) })
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                ReviewHalfCourtSurface()

                Canvas { context, canvasSize in
                    drawRoutes(in: &context, size: canvasSize)
                }

                ForEach(markers) { marker in
                    ReviewBoardPlayer(marker: marker, compact: compact)
                        .position(point(for: marker.position, in: size))
                }

                Circle()
                    .fill(KannyPalette.gold)
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                    .frame(width: compact ? 10 : 13, height: compact ? 10 : 13)
                    .position(point(for: displayedState.ball.position, in: size))
                    .accessibilityLabel("ボール")

                if phase == .resolved {
                    Text(displayedState.actionLabel ?? "結果")
                        .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, compact ? 8 : 10)
                        .padding(.vertical, compact ? 4 : 6)
                        .background(KannyPalette.ink.opacity(0.84), in: Capsule())
                        .padding(compact ? 8 : 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .animation(.easeInOut(duration: 0.78), value: markers)
            .animation(.easeInOut(duration: 0.78), value: displayedState.ball.position)
        }
        .background(KannyPalette.wood)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("真上から見たハーフコート作戦ボード")
    }

    private func drawRoutes(in context: inout GraphicsContext, size: CGSize) {
        switch phase {
        case .starting:
            break
        case .moving:
            for path in displayedState.movementPaths where path.points.count > 1 {
                drawRoute(
                    from: path.points[0],
                    to: path.points[path.points.count - 1],
                    color: KannyPalette.teal,
                    dashed: false,
                    context: &context,
                    size: size
                )
            }
        case .resolved:
            for marker in markers {
                guard let startMarker = startMarkersByID[marker.id],
                      distance(startMarker.position, marker.position) > 0.025 else {
                    continue
                }
                drawRoute(
                    from: startMarker.position,
                    to: marker.position,
                    color: marker.team == .defense ? KannyPalette.coral : KannyPalette.teal,
                    dashed: marker.team == .defense,
                    context: &context,
                    size: size
                )
            }
        }
    }

    private func drawRoute(
        from start: NormalizedCourtPoint,
        to end: NormalizedCourtPoint,
        color: Color,
        dashed: Bool,
        context: inout GraphicsContext,
        size: CGSize
    ) {
        var route = Path()
        route.move(to: point(for: start, in: size))
        route.addLine(to: point(for: end, in: size))
        context.stroke(
            route,
            with: .color(color),
            style: StrokeStyle(lineWidth: compact ? 2 : 3, lineCap: .round, dash: dashed ? [5, 4] : [])
        )
    }

    private func point(for position: NormalizedCourtPoint, in size: CGSize) -> CGPoint {
        let inset: CGFloat = compact ? 19 : 25
        return CGPoint(
            x: inset + position.x * max(1, size.width - inset * 2),
            y: inset + (1 - position.y) * max(1, size.height - inset * 2)
        )
    }

    private func distance(_ lhs: NormalizedCourtPoint, _ rhs: NormalizedCourtPoint) -> CGFloat {
        hypot(lhs.x - rhs.x, lhs.y - rhs.y)
    }
}

private struct ReviewHalfCourtSurface: View {
    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 9, dy: 9)
            context.fill(Path(roundedRect: bounds, cornerRadius: 14), with: .color(KannyPalette.wood))

            let lineColor = Color.white.opacity(0.88)
            let basket = CGPoint(x: bounds.midX, y: bounds.minY + bounds.height * 0.11)
            let paint = CGRect(
                x: bounds.midX - bounds.width * 0.15,
                y: bounds.minY,
                width: bounds.width * 0.30,
                height: bounds.height * 0.36
            )
        context.fill(Path(roundedRect: paint, cornerRadius: 2), with: .color(KannyPalette.navyLift.opacity(0.74)))
            context.stroke(Path(paint), with: .color(lineColor), lineWidth: 1.5)

            var freeThrow = Path()
            freeThrow.addEllipse(in: CGRect(
                x: bounds.midX - bounds.width * 0.10,
                y: bounds.minY + bounds.height * 0.27,
                width: bounds.width * 0.20,
                height: bounds.height * 0.18
            ))
            context.stroke(freeThrow, with: .color(lineColor), lineWidth: 1.5)

            var threePoint = Path()
            threePoint.move(to: CGPoint(x: bounds.minX + bounds.width * 0.08, y: bounds.minY + bounds.height * 0.02))
            threePoint.addLine(to: CGPoint(x: bounds.minX + bounds.width * 0.08, y: bounds.minY + bounds.height * 0.52))
            threePoint.addArc(
                center: basket,
                radius: bounds.width * 0.43,
                startAngle: .degrees(162),
                endAngle: .degrees(18),
                clockwise: true
            )
            threePoint.addLine(to: CGPoint(x: bounds.maxX - bounds.width * 0.08, y: bounds.minY + bounds.height * 0.02))
            context.stroke(threePoint, with: .color(lineColor), lineWidth: 1.8)

            context.stroke(
                Path(ellipseIn: CGRect(x: basket.x - 7, y: basket.y - 4, width: 14, height: 7)),
                with: .color(KannyPalette.coral),
                lineWidth: 2.5
            )
            context.stroke(
                Path(CGRect(x: basket.x - 16, y: basket.y - 13, width: 32, height: 2)),
                with: .color(lineColor),
                lineWidth: 2
            )
        }
    }
}

private struct ReviewBoardMarker: Hashable, Identifiable {
    let id: String
    let label: String
    let position: NormalizedCourtPoint
    let team: CourtTeam
    let isKanny: Bool

    static func make(from state: CourtSceneState) -> [ReviewBoardMarker] {
        state.players.map { player in
            ReviewBoardMarker(
                id: player.team == .defense ? "defense-\(player.displayName)" : player.id,
                label: player.team == .defense ? player.displayName : (player.isKanny ? "K" : player.displayName),
                position: player.position,
                team: player.team,
                isKanny: player.isKanny
            )
        }
    }
}

private struct ReviewBoardPlayer: View {
    let marker: ReviewBoardMarker
    let compact: Bool

    var body: some View {
        if marker.isKanny {
            KannyArtworkImage("kanny-court-player-v1")
                .frame(width: compact ? 32 : 40, height: compact ? 32 : 40)
                .clipShape(Circle())
                .overlay(Circle().stroke(KannyPalette.gold, lineWidth: 2))
                .accessibilityLabel("カニー")
        } else {
            Circle()
                .fill(marker.team == .defense ? KannyPalette.coral : KannyPalette.teal)
                .overlay {
                    Text(marker.label)
                        .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.2))
                .frame(width: compact ? 22 : 28, height: compact ? 22 : 28)
                .accessibilityLabel(marker.team == .defense ? "守備 \(marker.label)" : "攻撃 \(marker.label)")
        }
    }
}

private struct ReviewReplayActionButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isSelected ? .white : KannyPalette.ink)
            .background(
                isSelected ? KannyPalette.teal.opacity(configuration.isPressed ? 0.74 : 1) : KannyPalette.tealSoft,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.76 : 1)
    }
}

private struct ReviewOnePageHeader: View {
    let decisionCount: Int
    let compact: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("POSSESSION REVIEW")
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                    .tracking(compact ? 0.9 : 1.2)
                    .foregroundStyle(KannyPalette.teal)
                Text("振り返り")
                    .font(.system(size: compact ? 23 : 29, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
            }

            Spacer(minLength: 0)

            Label("全\(decisionCount)アクション", systemImage: "rectangle.3.group.fill")
                .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.teal)
                .padding(.horizontal, compact ? 10 : 13)
                .padding(.vertical, compact ? 7 : 9)
                .background(KannyPalette.tealSoft, in: Capsule())
        }
        .accessibilityIdentifier("game.review.header")
    }
}

private struct ReviewOnePageOutcome: View {
    let title: String
    let detail: String
    let clock: TimeInterval?
    let isPositive: Bool
    let compact: Bool

    private var color: Color { isPositive ? KannyPalette.teal : KannyPalette.coral }

    var body: some View {
        HStack(spacing: compact ? 9 : 12) {
            Image(systemName: clock == nil ? "basketball.fill" : "timer")
                .font(.system(size: compact ? 17 : 21, weight: .black))
                .foregroundStyle(color)
                .frame(width: compact ? 26 : 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: compact ? 16 : 19, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.system(size: compact ? 10 : 12, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.68))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if let clock {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("CLOCK")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(KannyPalette.coral)
                    Text(String(format: "%.1f", max(0, clock)))
                        .font(.system(size: compact ? 22 : 27, weight: .black, design: .monospaced))
                        .foregroundStyle(KannyPalette.coral)
                        .monospacedDigit()
                        .accessibilityIdentifier("game.review.shot-clock")
                }
            }
        }
        .padding(.horizontal, compact ? 12 : 15)
        .padding(.vertical, compact ? 8 : 11)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous)
                .stroke(color.opacity(0.25), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("game.review.outcome")
    }
}

private struct ReviewActionTimeline: View {
    let decisions: [ReviewDecisionPresentation]
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 5 : 9) {
            ForEach(Array(decisions.enumerated()), id: \.element.id) { index, decision in
                ReviewActionSummaryCard(
                    decision: decision,
                    actionNumber: index + 1,
                    compact: compact
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("game.review.action.\(index)")

                if index + 1 < decisions.count {
                    Image(systemName: "arrow.right")
                        .font(.system(size: compact ? 13 : 17, weight: .black))
                        .foregroundStyle(KannyPalette.gold)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("game.review.actions")
    }
}

private struct ReviewActionSummaryCard: View {
    let decision: ReviewDecisionPresentation
    let actionNumber: Int
    let compact: Bool

    private var accent: Color {
        decision.stars >= 4 ? KannyPalette.teal : (decision.stars >= 3 ? KannyPalette.gold : KannyPalette.coral)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            HStack(spacing: 6) {
                Text("ACTION \(actionNumber)")
                    .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                    .tracking(compact ? 0.55 : 0.8)
                    .foregroundStyle(accent)
                Spacer(minLength: 0)
                Text("★ \(decision.stars)")
                    .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.gold)
            }

            Text(decision.situationTitle)
                .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.58))
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(decision.selectedCardName)
                    .font(.system(size: compact ? 17 : 21, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                    .lineLimit(1)
                Text(decision.selectedCardEnglishName.uppercased())
                    .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Divider()

            ReviewActionFact(
                title: "相手の守備",
                value: "\(decision.predictedCardName) / \(decision.defensePatternName)",
                icon: "shield.fill",
                color: KannyPalette.coral,
                compact: compact
            )

            ReviewActionFact(
                title: "局面の変化",
                value: decision.courtChangeSummary,
                icon: "arrow.right.circle.fill",
                color: accent,
                compact: compact
            )

            Text(decision.positionExplanation)
                .font(.system(size: compact ? 10 : 12, weight: .semibold, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.76))
                .lineLimit(compact ? 2 : 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, compact ? 7 : 9)
                .padding(.vertical, compact ? 5 : 7)
                .background(KannyPalette.tealSoft.opacity(0.76), in: RoundedRectangle(cornerRadius: compact ? 9 : 11, style: .continuous))

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Image(systemName: "timer")
                    .font(.system(size: compact ? 9 : 11, weight: .bold))
                    .foregroundStyle(decision.endsPossession ? KannyPalette.coral : KannyPalette.teal)
                Text("\(reviewTime(decision.startingClock)) → \(reviewTime(decision.remainingClock))")
                    .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.67))
                    .monospacedDigit()
                if decision.endsPossession {
                    Spacer(minLength: 0)
                    Text("FINAL")
                        .font(.system(size: compact ? 8 : 9, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.coral)
                }
            }

            if let betterAlternativeName = decision.betterAlternativeName {
                Text("より良い選択: \(betterAlternativeName)")
                    .font(.system(size: compact ? 9 : 10, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.teal)
                    .lineLimit(1)
            }
        }
        .padding(compact ? 9 : 12)
        .background(.white, in: RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 14 : 18, style: .continuous)
                .stroke(accent.opacity(0.40), lineWidth: 1.5)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct ReviewActionFact: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    let compact: Bool

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 5 : 7) {
            Image(systemName: icon)
                .font(.system(size: compact ? 9 : 11, weight: .black))
                .foregroundStyle(color)
                .frame(width: compact ? 12 : 15)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: compact ? 8 : 9, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.48))
                Text(value)
                    .font(.system(size: compact ? 10 : 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.84))
                    .lineLimit(2)
            }
        }
    }
}

private struct ReviewOnePageFooter: View {
    let onRetry: () -> Void
    let onContinue: () -> Void
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            Button(action: onRetry) {
                Label("もう一度", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(KannyPalette.teal)
            .frame(maxWidth: .infinity, minHeight: compact ? 38 : 44)
            .accessibilityIdentifier("game.review.retry")

            Button(action: onContinue) {
                Label("続ける", systemImage: "arrow.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(KannyPrimaryButtonStyle())
            .frame(maxWidth: .infinity, minHeight: compact ? 38 : 44)
            .accessibilityIdentifier("game.review.continue")
        }
    }
}

private func reviewTime(_ interval: TimeInterval) -> String {
    String(format: "%.1f秒", max(0, interval))
}

private struct ReviewPersistentControls: View {
    let decisionCount: Int
    let onShowDecision: (Int) -> Void
    let onRetry: () -> Void
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Label("選択の解説", systemImage: "text.book.closed.fill")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.68))

                ForEach(0..<decisionCount, id: \.self) { index in
                    Button("解説 \(index + 1)") {
                        onShowDecision(index)
                    }
                    .buttonStyle(ReviewJumpButtonStyle())
                    .accessibilityIdentifier("game.review.jump.\(index)")
                }
            }

            HStack(spacing: 10) {
                Button(action: onRetry) {
                    Label("もう一度", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(KannyPalette.teal)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("game.review.retry")

                Button(action: onContinue) {
                    Label("続ける", systemImage: "arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KannyPrimaryButtonStyle())
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("game.review.continue")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(KannyPalette.line.opacity(0.82))
                .frame(height: 1)
        }
        .accessibilityIdentifier("game.review.navigator")
    }
}

private struct ReviewJumpButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(KannyPalette.teal.opacity(configuration.isPressed ? 0.74 : 1), in: Capsule())
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

private struct ReviewExplanationPanel: View {
    let decision: ReviewDecisionPresentation
    let decisionIndex: Int
    let decisionCount: Int
    let onPreviousDecision: () -> Void
    let onNextDecision: () -> Void
    let onClose: () -> Void
    @State private var selectedPageIndex = 0

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 560 || geometry.size.width < 900
            let selectedPage = pages[selectedPageIndex]

            ZStack {
                KannyPalette.paper
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: compact ? 10 : 14) {
                    HStack(spacing: 10) {
                        Label("PLAY EXPLANATION", systemImage: "lightbulb.fill")
                            .font(.system(size: compact ? 11 : 14, weight: .black, design: .rounded))
                            .tracking(compact ? 0.8 : 1.1)
                            .foregroundStyle(KannyPalette.teal)

                        Spacer(minLength: 0)

                        Text("\(decisionIndex + 1) / \(decisionCount)")
                            .font(.system(size: compact ? 13 : 16, weight: .black, design: .rounded))
                            .foregroundStyle(KannyPalette.ink.opacity(0.62))

                        Button(action: onClose) {
                            Label("閉じる", systemImage: "xmark")
                        }
                        .buttonStyle(.bordered)
                        .tint(KannyPalette.ink)
                            .accessibilityIdentifier("game.review.explanation.close")
                    }

                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(decision.situationTitle)
                                .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                                .foregroundStyle(KannyPalette.teal)
                            Text(decision.selectedCardName)
                                .font(.system(size: compact ? 24 : 30, weight: .black, design: .rounded))
                                .foregroundStyle(KannyPalette.ink)
                            Text(decision.selectedCardEnglishName)
                                .font(.system(size: compact ? 12 : 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(KannyPalette.ink.opacity(0.52))
                        }
                        Spacer(minLength: 0)
                        VStack(alignment: .trailing, spacing: 5) {
                            Text("順位 \(decision.contextualRank)")
                                .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                                .foregroundStyle(KannyPalette.ink.opacity(0.64))
                            StarRating(stars: decision.stars)
                        }
                    }

                    HStack(spacing: 10) {
                        ReviewCourtSnapshot()
                            .frame(width: compact ? 136 : 178, height: compact ? 88 : 112)
                            .background(KannyPalette.wood, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                        VStack(alignment: .leading, spacing: compact ? 7 : 10) {
                            HStack {
                                Label("見るポイント", systemImage: selectedPage.icon)
                                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                                    .foregroundStyle(selectedPage.color)
                                Spacer(minLength: 0)
                                Text("\(selectedPageIndex + 1) / \(pages.count)")
                                    .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                                    .foregroundStyle(KannyPalette.ink.opacity(0.56))
                            }

                            Text(selectedPage.title)
                                .font(.system(size: compact ? 18 : 22, weight: .black, design: .rounded))
                                .foregroundStyle(KannyPalette.ink)

                            Text(selectedPage.value)
                                .font(.system(size: compact ? 15 : 17, weight: .medium, design: .rounded))
                                .foregroundStyle(KannyPalette.ink.opacity(0.82))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .padding(compact ? 11 : 14)
                        .background(KannyPalette.tealSoft.opacity(0.76), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    .accessibilityIdentifier("game.review.explanation.item.\(selectedPageIndex)")

                    HStack(spacing: 10) {
                        Button {
                            guard selectedPageIndex > 0 else { return }
                            selectedPageIndex -= 1
                        } label: {
                            Label("前の項目", systemImage: "chevron.left")
                        }
                        .buttonStyle(.bordered)
                        .disabled(selectedPageIndex == 0)
                        .accessibilityIdentifier("game.review.explanation.previous-item")

                        Button {
                            guard selectedPageIndex + 1 < pages.count else { return }
                            selectedPageIndex += 1
                        } label: {
                            Label("次の項目", systemImage: "chevron.right")
                        }
                        .buttonStyle(KannyPrimaryButtonStyle())
                        .disabled(selectedPageIndex + 1 >= pages.count)
                        .accessibilityIdentifier("game.review.explanation.next-item")

                        Spacer(minLength: 0)

                        Text("本文は省略せず表示")
                            .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                            .foregroundStyle(KannyPalette.ink.opacity(0.52))
                    }

                    HStack(spacing: 10) {
                        Button(action: onPreviousDecision) {
                            Label("前の選択", systemImage: "arrow.left")
                        }
                        .buttonStyle(.bordered)
                        .disabled(decisionIndex == 0)
                        .accessibilityIdentifier("game.review.explanation.previous-decision")

                        Button(action: onNextDecision) {
                            Label("次の選択", systemImage: "arrow.right")
                        }
                        .buttonStyle(.bordered)
                        .tint(KannyPalette.teal)
                        .disabled(decisionIndex + 1 >= decisionCount)
                        .accessibilityIdentifier("game.review.explanation.next-decision")
                    }
                }
                .padding(compact ? 16 : 24)
            }
        }
        .accessibilityIdentifier("game.review.explanation")
    }

    private var clockSummary: String {
        let finish = decision.endsPossession ? "終了" : "次局面"
        return String(
            format: "%.1f秒 → −%.1f秒 → %@ %.1f秒",
            decision.startingClock,
            decision.actionDuration,
            finish,
            decision.remainingClock
        )
    }

    private var pages: [ReviewExplanationPage] {
        var pages = [
            ReviewExplanationPage(
                title: "守備の予測",
                value: decision.predictedCardName,
                icon: "eye.fill",
                color: KannyPalette.coral
            ),
            ReviewExplanationPage(
                title: "守備パターン",
                value: decision.defensePatternName,
                icon: "shield.fill",
                color: KannyPalette.coral
            ),
            ReviewExplanationPage(
                title: "ポジションとの適合",
                value: decision.positionExplanation,
                icon: "scope",
                color: KannyPalette.teal
            ),
            ReviewExplanationPage(
                title: "局面の変化",
                value: decision.courtChangeSummary,
                icon: "arrow.triangle.turn.up.right.diamond.fill",
                color: KannyPalette.gold
            ),
            ReviewExplanationPage(
                title: "守備が機能した理由",
                value: decision.defenseExplanation,
                icon: "figure.defense",
                color: KannyPalette.coral
            ),
            ReviewExplanationPage(
                title: "ショットクロック",
                value: clockSummary,
                icon: "timer",
                color: decision.endsPossession ? KannyPalette.coral : KannyPalette.teal
            )
        ]

        if let betterAlternativeName = decision.betterAlternativeName {
            pages.append(
                ReviewExplanationPage(
                    title: "より良い選択肢",
                    value: "\(betterAlternativeName)を選ぶと、今の守備への対応をさらに良くできます。",
                    icon: "arrow.up.right.circle.fill",
                    color: KannyPalette.teal
                )
            )
        }

        return pages
    }
}

private struct ReviewExplanationPage {
    let title: String
    let value: String
    let icon: String
    let color: Color
}

private struct ReviewDecisionCard: View {
    let decision: ReviewDecisionPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(decision.situationTitle)
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.teal)
                    Text(decision.selectedCardName)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    Text(decision.selectedCardEnglishName)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(KannyPalette.ink.opacity(0.55))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    Text(L10n.string("review.rank", fallback: "順位") + " \(decision.contextualRank)")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink.opacity(0.67))
                    StarRating(stars: decision.stars)
                }
            }

            ReviewCourtSnapshot()
                .frame(height: 118)
                .background(KannyPalette.wood, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(spacing: 9) {
                ReviewCausalRow(
                    title: L10n.string("review.prediction", fallback: "守備の予測"),
                    value: decision.predictedCardName,
                    icon: "eye.fill",
                    color: KannyPalette.coral
                )
                ReviewCausalRow(
                    title: L10n.string("review.defense", fallback: "守備パターン"),
                    value: decision.defensePatternName,
                    icon: "shield.fill",
                    color: KannyPalette.coral
                )
                ReviewCausalRow(
                    title: L10n.string("review.position", fallback: "ポジションとの適合"),
                    value: decision.positionExplanation,
                    icon: "scope",
                    color: KannyPalette.teal
                )
                ReviewCausalRow(
                    title: L10n.string("review.result", fallback: "局面の変化"),
                    value: decision.courtChangeSummary,
                    icon: "arrow.triangle.turn.up.right.diamond.fill",
                    color: KannyPalette.gold
                )
                ReviewCausalRow(
                    title: L10n.string("review.whyDefense", fallback: "なぜ守備が機能したか"),
                    value: decision.defenseExplanation,
                    icon: "figure.defense",
                    color: KannyPalette.coral
                )
            }

            ReviewClockBreakdown(decision: decision)

            if let betterAlternativeName = decision.betterAlternativeName {
                Label(
                    L10n.string("review.betterAlternative", fallback: "より良い選択肢") + "：\(betterAlternativeName)",
                    systemImage: "arrow.up.right.circle.fill"
                )
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.teal)
                .padding(.top, 2)
            }
        }
        .padding(17)
        .kannyCardSurface()
    }
}

private struct ReviewCausalRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 19)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.56))
                Text(value)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.83))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ReviewClockBreakdown: View {
    let decision: ReviewDecisionPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.string("review.clock", fallback: "ショットクロックの内訳"))
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink)
            HStack(spacing: 0) {
                ClockItem(title: L10n.string("review.clockStart", fallback: "局面開始"), value: time(decision.startingClock), color: KannyPalette.ink)
                ClockItem(title: L10n.string("review.decisionTime", fallback: "判断時間"), value: "−\(time(decision.decisionElapsed))", color: KannyPalette.coral)
                ClockItem(title: L10n.string("review.actionTime", fallback: "アクション"), value: "−\(time(decision.actionDuration))", color: KannyPalette.coral)
                ClockItem(
                    title: decision.endsPossession ? "終了時" : L10n.string("review.clockNext", fallback: "次局面"),
                    value: time(decision.remainingClock),
                    color: decision.endsPossession ? KannyPalette.coral : KannyPalette.teal
                )
            }
        }
        .padding(12)
        .background(KannyPalette.tealSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func time(_ interval: TimeInterval) -> String {
        String(format: "%.1f秒", interval)
    }
}

private struct ClockItem: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(KannyPalette.ink.opacity(0.56))
                .lineLimit(1)
            Text(value)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StarRating: View {
    let stars: Int

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= stars ? "star.fill" : "star")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(index <= stars ? KannyPalette.gold : KannyPalette.ink.opacity(0.2))
            }
        }
        .accessibilityLabel(L10n.string("review.stars", fallback: "評価") + " \(stars)/5")
    }
}

private struct ReviewCourtSnapshot: View {
    var body: some View {
        Canvas { context, size in
            let court = CGRect(x: size.width * 0.08, y: size.height * 0.08, width: size.width * 0.84, height: size.height * 0.82)
            context.stroke(Path(roundedRect: court, cornerRadius: 12), with: .color(.white.opacity(0.86)), lineWidth: 2)
            let hoop = CGPoint(x: court.midX, y: court.minY + 15)
            context.stroke(Path(ellipseIn: CGRect(x: hoop.x - 12, y: hoop.y - 4, width: 24, height: 8)), with: .color(KannyPalette.coral), lineWidth: 2)
            let players: [(CGPoint, Color, String)] = [
                (CGPoint(x: court.minX + court.width * 0.25, y: court.midY + 8), KannyPalette.teal, "K"),
                (CGPoint(x: court.midX, y: court.maxY - 22), KannyPalette.teal, "P"),
                (CGPoint(x: court.maxX - court.width * 0.22, y: court.midY + 16), KannyPalette.teal, "P"),
                (CGPoint(x: court.minX + court.width * 0.20, y: court.midY - 7), KannyPalette.coral, "D"),
                (CGPoint(x: court.midX + 17, y: court.midY - 10), KannyPalette.coral, "D"),
                (CGPoint(x: court.maxX - court.width * 0.2, y: court.midY + 3), KannyPalette.coral, "D")
            ]
            for (point, color, label) in players {
                context.fill(Path(ellipseIn: CGRect(x: point.x - 11, y: point.y - 11, width: 22, height: 22)), with: .color(color))
                context.draw(Text(label).font(.system(size: 10, weight: .black, design: .rounded)).foregroundStyle(.white), at: point)
            }
        }
        .accessibilityLabel(L10n.string("review.snapshot", fallback: "局面スナップショット"))
    }
}
