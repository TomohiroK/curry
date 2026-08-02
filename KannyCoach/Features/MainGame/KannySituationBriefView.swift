import SwiftUI

struct KannySituationBriefView: View {
    let brief: GameSituationBrief
    let courtState: CourtSceneState
    let remainingClock: TimeInterval
    let onContinue: () -> Void
    let onGoHome: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var showsHint = false
    @State private var chromeFrames: [SituationChromeElement: CGRect] = [:]

    var body: some View {
        GeometryReader { geometry in
            let chrome = SituationBriefChromeLayout.metrics(for: geometry.size)
            let compact = chrome.compact
            let labelExclusionZones = labelExclusionZones(
                in: geometry.size,
                includesHint: showsHint
            )
            let visibleCourtState = showsHint
                ? courtState.withPlayerLabelMode(.hidden).highlighting(nil)
                : courtState

            ZStack {
                SituationBriefPalette.ink

                CourtSceneView(
                    state: visibleCourtState,
                    reducedMotion: reducedMotion,
                    labelExclusionZones: labelExclusionZones
                )
                    .accessibilityIdentifier("game.situation.court.\(brief.formationID.rawValue)")
                    .ignoresSafeArea()

                LinearGradient(
                    colors: [
                        SituationBriefPalette.ink.opacity(0.44),
                        .clear,
                        SituationBriefPalette.ink.opacity(0.12)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    header(compact: compact)
                        .situationChromeFrame(.header)

                    Spacer(minLength: 0)

                    controls(compact: compact)
                        .situationChromeFrame(.controls)
                }
                .padding(chrome.outerPadding)

                SituationDefenseStatus(
                    brief: brief,
                    compact: compact,
                    maximumWidth: chrome.statusMaximumWidth
                )
                    .situationChromeFrame(.defenseStatus)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.top, chrome.statusTopOffset)
                    .padding(.leading, chrome.outerPadding)

                if showsHint {
                    SituationHintPanel(
                        brief: brief,
                        compact: compact,
                        onClose: { showsHint = false }
                    )
                    .situationChromeFrame(.hint)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(chrome.outerPadding)
                    .padding(.bottom, chrome.hintBottomOffset)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .coordinateSpace(name: SituationBriefCoordinateSpace.name)
            .onPreferenceChange(SituationChromeFramePreferenceKey.self) { frames in
                chromeFrames = frames
            }
        }
        .interactiveDismissDisabled()
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("game.situation.read")
    }

    private func labelExclusionZones(
        in viewportSize: CGSize,
        includesHint: Bool
    ) -> [CourtLabelExclusionZone] {
        let requiredElements: Set<SituationChromeElement> = [.header, .defenseStatus, .controls]
        let hasMeasuredRequiredChrome = requiredElements.allSatisfy { chromeFrames[$0] != nil }
        guard hasMeasuredRequiredChrome else {
            return SituationBriefChromeLayout.conservativeLabelExclusionZones(
                for: viewportSize,
                includesHint: includesHint
            )
        }

        return chromeFrames.compactMap { element, frame in
            guard includesHint || element != .hint else { return nil }
            return CourtLabelExclusionZone(
                id: element.rawValue,
                rect: NormalizedSceneRect(
                    viewRect: frame.insetBy(
                        dx: -SituationBriefChromeLayout.exclusionMargin,
                        dy: -SituationBriefChromeLayout.exclusionMargin
                    ),
                    in: viewportSize
                )
            )
        }
    }

    private func header(compact: Bool) -> some View {
        HStack(spacing: compact ? 8 : 12) {
            HStack(spacing: compact ? 6 : 9) {
                Label("GAME SITUATION", systemImage: "eye.fill")
                    .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                    .tracking(compact ? 0.8 : 1.2)
                    .foregroundStyle(SituationBriefPalette.gold)
                    .padding(.horizontal, compact ? 10 : 14)
                    .padding(.vertical, compact ? 7 : 10)
                    .background(SituationBriefPalette.ink.opacity(0.76), in: Capsule())

                SituationStageBadge(stageNumber: brief.stageNumber, compact: compact)
            }

            Spacer(minLength: 0)

            SituationBriefShotClock(remainingClock: remainingClock, compact: compact)

            Button(action: onGoHome) {
                Label("ホーム", systemImage: "house.fill")
                    .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 9 : 13)
                    .padding(.vertical, compact ? 7 : 9)
                    .background(SituationBriefPalette.ink.opacity(0.76), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("game.situation.home")
        }
    }

    private func controls(compact: Bool) -> some View {
        HStack(alignment: .bottom, spacing: compact ? 9 : 14) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showsHint.toggle()
                }
            } label: {
                Label("ヒント", systemImage: "lightbulb.fill")
                    .font(.system(size: compact ? 11 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(SituationBriefPalette.gold)
                    .padding(.horizontal, compact ? 12 : 16)
                    .padding(.vertical, compact ? 9 : 12)
                    .background(SituationBriefPalette.ink.opacity(0.82), in: Capsule())
                    .overlay {
                        Capsule()
                            .stroke(SituationBriefPalette.gold.opacity(0.56), lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("game.situation.hint")

            PositionLegend(compact: compact)

            Spacer(minLength: 0)

            Button(action: onContinue) {
                Label("配置を確認して戦術を選ぶ", systemImage: "rectangle.stack.fill")
                    .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, compact ? 13 : 19)
                    .padding(.vertical, compact ? 10 : 13)
                    .background(SituationBriefPalette.gold, in: RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous))
                    .shadow(color: SituationBriefPalette.gold.opacity(0.36), radius: compact ? 7 : 12, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("game.situation.continue")
        }
    }
}

private enum SituationChromeElement: String, Hashable {
    case header
    case defenseStatus
    case controls
    case hint
}

private enum SituationBriefCoordinateSpace {
    static let name = "kanny-situation-viewport"
}

private struct SituationChromeFramePreferenceKey: PreferenceKey {
    static let defaultValue: [SituationChromeElement: CGRect] = [:]

    static func reduce(
        value: inout [SituationChromeElement: CGRect],
        nextValue: () -> [SituationChromeElement: CGRect]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

private extension View {
    func situationChromeFrame(_ element: SituationChromeElement) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: SituationChromeFramePreferenceKey.self,
                    value: [element: proxy.frame(in: .named(SituationBriefCoordinateSpace.name))]
                )
            }
        }
    }
}

struct SituationBriefChromeMetrics {
    let compact: Bool
    let outerPadding: CGFloat
    let statusTopOffset: CGFloat
    let statusMaximumWidth: CGFloat
    let headerReservedHeight: CGFloat
    let controlsReservedHeight: CGFloat
    let hintReservedHeight: CGFloat
    let hintBottomOffset: CGFloat
}

/// Uses measured SwiftUI frames once available, but supplies a conservative
/// first-frame profile so labels never flash under chrome while it is measured.
enum SituationBriefChromeLayout {
    static let exclusionMargin: CGFloat = 6

    static func metrics(for viewportSize: CGSize) -> SituationBriefChromeMetrics {
        let compact = viewportSize.height < 520 || viewportSize.width < 900
        return SituationBriefChromeMetrics(
            compact: compact,
            outerPadding: compact ? 13 : 24,
            statusTopOffset: compact ? 52 : 76,
            statusMaximumWidth: compact ? 320 : 430,
            headerReservedHeight: compact ? 40 : 52,
            controlsReservedHeight: compact ? 48 : 62,
            hintReservedHeight: compact ? 244 : 330,
            hintBottomOffset: compact ? 58 : 72
        )
    }

    static func conservativeLabelExclusionZones(
        for viewportSize: CGSize,
        includesHint: Bool
    ) -> [CourtLabelExclusionZone] {
        let metrics = metrics(for: viewportSize)
        let availableWidth = max(viewportSize.width - metrics.outerPadding * 2, 1)
        let header = CGRect(
            x: metrics.outerPadding,
            y: metrics.outerPadding,
            width: availableWidth,
            height: metrics.headerReservedHeight
        )
        let defenseStatus = CGRect(
            x: metrics.outerPadding,
            y: metrics.statusTopOffset,
            width: min(metrics.statusMaximumWidth, availableWidth),
            height: metrics.compact ? 62 : 78
        )
        let controls = CGRect(
            x: metrics.outerPadding,
            y: max(viewportSize.height - metrics.outerPadding - metrics.controlsReservedHeight, 0),
            width: availableWidth,
            height: metrics.controlsReservedHeight
        )
        var rects: [(SituationChromeElement, CGRect)] = [
            (.header, header),
            (.defenseStatus, defenseStatus),
            (.controls, controls)
        ]
        if includesHint {
            let hint = CGRect(
                x: metrics.outerPadding,
                y: max(
                    viewportSize.height
                        - metrics.outerPadding
                        - metrics.hintBottomOffset
                        - metrics.hintReservedHeight,
                    0
                ),
                width: min(metrics.compact ? 360 : 470, availableWidth),
                height: metrics.hintReservedHeight
            )
            rects.append((.hint, hint))
        }
        return rects.map { element, rect in
            CourtLabelExclusionZone(
                id: element.rawValue,
                rect: NormalizedSceneRect(
                    viewRect: rect.insetBy(dx: -exclusionMargin, dy: -exclusionMargin),
                    in: viewportSize
                )
            )
        }
    }
}

private struct SituationDefenseStatus: View {
    let brief: GameSituationBrief
    let compact: Bool
    let maximumWidth: CGFloat

    private var hasTransition: Bool { brief.defenseTransition != nil }

    private var transitionColor: Color {
        switch brief.defenseTransition?.transitionState {
        case .improved: .green
        case .stalled: SituationBriefPalette.gold
        case .worsened, nil: SituationBriefPalette.defender
        }
    }

    private var transitionTitle: String {
        switch brief.defenseTransition?.transitionState {
        case .improved: "SITUATION IMPROVED"
        case .stalled: "SITUATION STALLED"
        case .worsened: "SITUATION WORSENED"
        case nil: hasTransition ? "DEFENSE CHANGE" : "START DEFENSE"
        }
    }

    var body: some View {
        HStack(spacing: compact ? 7 : 10) {
            Image(systemName: hasTransition ? "arrow.triangle.swap" : "shield.fill")
                .font(.system(size: compact ? 13 : 18, weight: .black))
                .foregroundStyle(hasTransition ? transitionColor : SituationBriefPalette.gold)
                .frame(width: compact ? 18 : 24)

            VStack(alignment: .leading, spacing: compact ? 1 : 3) {
                HStack(spacing: compact ? 4 : 6) {
                    Text("STAGE \(brief.stageNumber)")
                        .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                        .tracking(compact ? 0.7 : 1.0)
                        .foregroundStyle(SituationBriefPalette.gold)

                    Text(transitionTitle)
                        .font(.system(size: compact ? 8 : 10, weight: .black, design: .rounded))
                        .tracking(compact ? 0.7 : 1.0)
                        .foregroundStyle(hasTransition ? transitionColor : SituationBriefPalette.gold)
                }

                if let transition = brief.defenseTransition {
                    HStack(spacing: compact ? 4 : 6) {
                        Text(transition.previousDefenseTitle)
                            .foregroundStyle(.white.opacity(0.62))
                        Image(systemName: "arrow.right")
                            .font(.system(size: compact ? 8 : 10, weight: .black))
                            .foregroundStyle(SituationBriefPalette.defender)
                        Text(transition.currentDefenseTitle)
                            .foregroundStyle(.white)
                    }
                    .font(.system(size: compact ? 11 : 15, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                } else {
                    Text(brief.defenseTitle)
                        .font(.system(size: compact ? 13 : 18, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 7 : 10)
        .frame(maxWidth: maximumWidth, alignment: .leading)
        .background(SituationBriefPalette.ink.opacity(0.88), in: RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous)
                .stroke(
                    (hasTransition ? transitionColor : SituationBriefPalette.gold).opacity(0.72),
                    lineWidth: compact ? 1 : 1.5
                )
        }
        .shadow(color: .black.opacity(0.42), radius: compact ? 5 : 8, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(hasTransition ? "game.situation.defense-change" : "game.situation.defense-start")
    }

    private var accessibilityLabel: String {
        guard let transition = brief.defenseTransition else {
            return "開始守備: \(brief.defenseTitle)"
        }
        let stateLabel: String
        switch transition.transitionState {
        case .improved: stateLabel = "局面は好転"
        case .stalled: stateLabel = "局面は停滞"
        case .worsened: stateLabel = "局面は悪化"
        case nil: stateLabel = "守備が切り替わった"
        }
        return "\(stateLabel): \(transition.previousDefenseTitle) から \(transition.currentDefenseTitle)"
    }
}

private struct SituationStageBadge: View {
    let stageNumber: Int
    let compact: Bool

    private var stageTitle: String {
        switch stageNumber {
        case 1:
            "1ST STAGE"
        case 2:
            "2ND STAGE"
        default:
            "STAGE \(stageNumber)"
        }
    }

    private var subtitle: String {
        stageNumber == 1 ? "START DEFENSE" : "NEW DEFENSE"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(stageTitle)
                .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                .tracking(compact ? 0.5 : 0.8)
            Text(subtitle)
                .font(.system(size: compact ? 6 : 8, weight: .black, design: .rounded))
                .tracking(compact ? 0.4 : 0.6)
                .opacity(0.72)
        }
        .foregroundStyle(SituationBriefPalette.ink)
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 5 : 7)
        .background(SituationBriefPalette.gold, in: RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("game.situation.stage.\(stageNumber)")
        .accessibilityLabel("第\(stageNumber)ステージ。\(stageNumber == 1 ? "開始守備" : "新しい開始守備")")
    }
}

private struct SituationBriefShotClock: View {
    let remainingClock: TimeInterval
    let compact: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: compact ? 0 : 1) {
            Text("SHOT CLOCK")
                .font(.system(size: compact ? 7 : 10, weight: .black, design: .rounded))
                .tracking(compact ? 0.6 : 0.9)
                .foregroundStyle(SituationBriefPalette.gold)
                .accessibilityIdentifier("game.situation.shot-clock")
            Text(String(format: remainingClock < 10 ? "%.1f" : "%.0f", remainingClock))
                .font(.system(size: compact ? 18 : 26, weight: .black, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text("戦術選択で開始")
                .font(.system(size: compact ? 6 : 8, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 5 : 7)
        .background(SituationBriefPalette.ink.opacity(0.76), in: RoundedRectangle(cornerRadius: compact ? 9 : 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 9 : 12, style: .continuous)
                .stroke(SituationBriefPalette.gold.opacity(0.48), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct PositionLegend: View {
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 5 : 8) {
            PositionLegendItem(color: SituationBriefPalette.gold, title: "カニー", compact: compact)
            PositionLegendItem(color: SituationBriefPalette.ballHandler, title: "ボールマン", compact: compact)
            PositionLegendItem(color: SituationBriefPalette.defender, title: "守備", compact: compact)
        }
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 7 : 9)
        .background(SituationBriefPalette.ink.opacity(0.76), in: Capsule())
        .accessibilityIdentifier("game.situation.legend")
    }
}

private struct PositionLegendItem: View {
    let color: Color
    let title: String
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 3 : 5) {
            Circle()
                .fill(color)
                .frame(width: compact ? 7 : 9, height: compact ? 7 : 9)
            Text(title)
                .font(.system(size: compact ? 9 : 11, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
        }
    }
}

private struct SituationHintPanel: View {
    let brief: GameSituationBrief
    let compact: Bool
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 10) {
            HStack(spacing: compact ? 6 : 8) {
                Label("ヒント", systemImage: "lightbulb.fill")
                    .font(.system(size: compact ? 12 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(SituationBriefPalette.gold)

                Spacer(minLength: 0)

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: compact ? 17 : 21, weight: .bold))
                        .foregroundStyle(.white.opacity(0.78))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("ヒントを閉じる")
            }

            Text(brief.situationTitle)
                .font(.system(size: compact ? 23 : 31, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Text("相手の守備: \(brief.defenseTitle)")
                .font(.system(size: compact ? 14 : 18, weight: .black, design: .rounded))
                .foregroundStyle(SituationBriefPalette.defender)

            Text(brief.defenseDescription)
                .font(.system(size: compact ? 11 : 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.94))

            Divider().overlay(.white.opacity(0.18))

            Text("見るポイント")
                .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                .foregroundStyle(SituationBriefPalette.gold)
            Text(brief.readPoint)
                .font(.system(size: compact ? 11 : 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))
        }
        .padding(compact ? 14 : 19)
        .frame(maxWidth: compact ? 360 : 470, alignment: .leading)
        .background(SituationBriefPalette.ink.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 16 : 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 16 : 22, style: .continuous)
                .stroke(SituationBriefPalette.gold.opacity(0.56), lineWidth: compact ? 1.5 : 2)
        }
        .shadow(color: .black.opacity(0.72), radius: compact ? 12 : 20, y: 7)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("game.situation.hint-panel")
    }
}

private enum SituationBriefPalette {
    static let ink = Color(red: 0.012, green: 0.020, blue: 0.032)
    static let gold = Color(red: 1.000, green: 0.770, blue: 0.080)
    static let ballHandler = Color(red: 0.080, green: 0.620, blue: 1.000)
    static let defender = Color(red: 1.000, green: 0.280, blue: 0.245)
}
