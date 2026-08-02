import SwiftUI

struct DefenseLabView: View {
    let concepts: [LearningConcept]
    let content: ScenarioContent?
    let onStartPractice: () -> Void
    let onBack: () -> Void

    @State private var selectedConceptID: String

    init(
        concepts: [LearningConcept] = LearningCatalog.defenseTemplates,
        content: ScenarioContent? = nil,
        onStartPractice: @escaping () -> Void,
        onBack: @escaping () -> Void = {}
    ) {
        self.concepts = concepts
        self.content = content
        self.onStartPractice = onStartPractice
        self.onBack = onBack
        let preferredConcept = concepts.first {
            $0.id == "top-lock" || $0.englishName.localizedCaseInsensitiveContains("top lock")
        } ?? concepts.first
        _selectedConceptID = State(initialValue: preferredConcept?.id ?? "")
    }

    var body: some View {
        GeometryReader { geometry in
            if let selectedConcept {
                    DefenseTemplateLibrary(
                        concepts: concepts,
                        content: content,
                        selectedConcept: selectedConcept,
                    selectedIndex: selectedIndex,
                    size: geometry.size,
                    onSelect: { selectedConceptID = $0.id },
                    onStartPractice: onStartPractice,
                    onBack: onBack
                )
            } else {
                ContentUnavailableView(
                    KannyStrings.noResults,
                    systemImage: "shield.slash",
                    description: Text("守備テンプレートを読み込めませんでした。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DefenseLibraryPalette.navy.ignoresSafeArea())
            }
        }
    }

    private var selectedConcept: LearningConcept? {
        concepts.first(where: { $0.id == selectedConceptID }) ?? concepts.first
    }

    private var selectedIndex: Int {
        guard let index = concepts.firstIndex(where: { $0.id == selectedConceptID }) else { return 0 }
        return index
    }
}

private enum DefenseLibraryPalette {
    static let navy = Color(red: 0.025, green: 0.105, blue: 0.190)
    static let navyLift = Color(red: 0.045, green: 0.170, blue: 0.290)
    static let ink = Color(red: 0.025, green: 0.065, blue: 0.115)
    static let white = Color(red: 0.975, green: 0.970, blue: 0.945)
    static let softWhite = Color(red: 0.945, green: 0.945, blue: 0.925)
    static let gold = Color(red: 1.000, green: 0.755, blue: 0.100)
    static let red = Color(red: 0.810, green: 0.105, blue: 0.105)
    static let green = Color(red: 0.110, green: 0.390, blue: 0.145)
    static let blue = Color(red: 0.045, green: 0.310, blue: 0.690)
    static let line = Color(red: 0.060, green: 0.130, blue: 0.190).opacity(0.18)
}

private struct DefenseTemplateLibrary: View {
    let concepts: [LearningConcept]
    let content: ScenarioContent?
    let selectedConcept: LearningConcept
    let selectedIndex: Int
    let size: CGSize
    let onSelect: (LearningConcept) -> Void
    let onStartPractice: () -> Void
    let onBack: () -> Void

    private var layout: DefenseLibraryLayout { DefenseLibraryLayout(size: size) }

    var body: some View {
        VStack(spacing: layout.gap) {
            DefenseLibraryHeader(compact: layout.compact, onBack: onBack)
                .frame(height: layout.headerHeight)
                .zIndex(3)

            GeometryReader { mainGeometry in
                HStack(spacing: layout.gap) {
                    DefenseVisualBrief(
                        concept: selectedConcept,
                        content: content,
                        templateNumber: selectedIndex + 1,
                        compact: layout.compact
                    )
                    .frame(width: mainGeometry.size.width * 0.47)

                    DefenseExplanationCard(concept: selectedConcept, compact: layout.compact)
                        .frame(width: mainGeometry.size.width * 0.27)

                    DefenseCounterCard(concept: selectedConcept, compact: layout.compact)
                }
            }
            .frame(height: layout.heroHeight)
            .clipped()

            DefenseTemplateCarousel(
                concepts: concepts,
                content: content,
                selectedConceptID: selectedConcept.id,
                compact: layout.compact,
                onSelect: onSelect
            )
            .frame(height: layout.carouselHeight)
            .clipped()

            DefenseLibraryFooter(
                concept: selectedConcept,
                compact: layout.compact,
                onStartPractice: onStartPractice
            )
            .frame(height: layout.footerHeight)
        }
        .padding(layout.padding)
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(DefenseLibraryPalette.navy)
    }
}

private struct DefenseLibraryLayout {
    let size: CGSize

    var compact: Bool { size.width < 980 || size.height < 650 }
    var padding: CGFloat { compact ? 9 : 15 }
    var gap: CGFloat { compact ? 7 : 11 }
    var headerHeight: CGFloat { compact ? 38 : 52 }
    var heroHeight: CGFloat { min(max(size.height * 0.51, compact ? 180 : 285), compact ? 205 : 370) }
    var carouselHeight: CGFloat { min(max(size.height * 0.17, compact ? 60 : 135), compact ? 68 : 168) }
    var footerHeight: CGFloat {
        max(
            compact ? 50 : 82,
            size.height - (padding * 2) - headerHeight - heroHeight - carouselHeight - (gap * 3)
        )
    }
}

private struct DefenseLibraryHeader: View {
    let compact: Bool
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: compact ? 8 : 12) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: compact ? 19 : 27, weight: .black))
                .foregroundStyle(.white)
            Text("守備テンプレート図鑑")
                .font(.system(size: compact ? 20 : 29, weight: .black))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text("タップで別のテンプレートを選べます")
                .font(.system(size: compact ? 10 : 14, weight: .bold))
                .foregroundStyle(.white.opacity(0.60))
                .lineLimit(1)
            Spacer()
            Button(action: onBack) {
                Label("ゲームへ戻る", systemImage: "arrow.left")
                    .font(.system(size: compact ? 9 : 12, weight: .black))
                    .foregroundStyle(DefenseLibraryPalette.ink)
                    .padding(.horizontal, compact ? 8 : 11)
                    .padding(.vertical, compact ? 6 : 8)
                    .background(DefenseLibraryPalette.gold, in: RoundedRectangle(cornerRadius: compact ? 6 : 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, compact ? 8 : 13)
        .background(DefenseLibraryPalette.ink.opacity(0.58), in: RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))
    }
}

private struct DefenseVisualBrief: View {
    let concept: LearningConcept
    let content: ScenarioContent?
    let templateNumber: Int
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            HStack(spacing: compact ? 8 : 12) {
                VStack(spacing: 0) {
                    Text("テンプレート")
                        .font(.system(size: compact ? 8 : 10, weight: .black))
                        .foregroundStyle(.white.opacity(0.72))
                    Text(String(format: "%02d", templateNumber))
                        .font(.system(size: compact ? 20 : 29, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .frame(minWidth: compact ? 62 : 78)
                .padding(.vertical, compact ? 5 : 8)
                .background(DefenseLibraryPalette.ink.opacity(0.70), in: RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(concept.englishName.uppercased())
                        .font(.system(size: compact ? 18 : 27, weight: .black))
                        .foregroundStyle(DefenseLibraryPalette.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.58)
                    Text(concept.japaneseName)
                        .font(.system(size: compact ? 11 : 15, weight: .black))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    DefenseStars(compact: compact, highlightedCount: max(2, min(4, templateNumber + 1)))
                }
                Spacer(minLength: 0)
            }

            Text(concept.shortDefinitionJP)
                .font(.system(size: compact ? 11 : 14, weight: .bold))
                .foregroundStyle(.white.opacity(0.90))
                .lineLimit(2)
                .minimumScaleFactor(0.70)

            HStack(spacing: compact ? 6 : 10) {
                DefenseDiagramCard(
                    title: "初期配置",
                    concept: concept,
                    content: content,
                    style: .setup,
                    compact: compact
                )
                DefenseDiagramCard(
                    title: "守備の狙い",
                    concept: concept,
                    content: content,
                    style: .pressure,
                    compact: compact
                )
            }
        }
        .padding(compact ? 9 : 13)
        .background(DefenseLibraryPalette.ink.opacity(0.62), in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(.white.opacity(0.23), lineWidth: 1)
        }
    }
}

private struct DefenseDiagramCard: View {
    let title: String
    let concept: LearningConcept
    let content: ScenarioContent?
    let style: DefenseDiagramStyle
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 4 : 7) {
            Text(title)
                .font(.system(size: compact ? 11 : 15, weight: .black))
                .foregroundStyle(DefenseLibraryPalette.ink)
            DefenseTemplateSchematic(
                conceptID: concept.id,
                content: content,
                style: style
            )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DefenseLibraryPalette.softWhite)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 5 : 8, style: .continuous))
        }
        .padding(compact ? 6 : 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DefenseLibraryPalette.white, in: RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))
    }
}

private enum DefenseDiagramStyle {
    case setup
    case pressure
}

private struct DefenseTemplateSchematic: View {
    let conceptID: String
    let content: ScenarioContent?
    let style: DefenseDiagramStyle

    private var preview: DefenseTemplatePreview? {
        guard let content,
              let descriptor = DefenseTemplateCatalog.descriptor(for: conceptID),
              let formation = content.formation(withID: descriptor.previewFormationID),
              let pattern = content.defensivePattern(withID: DefensivePatternID(descriptor.conceptID)),
              let diagram = pattern.courtDiagram(for: formation.id) else {
            return nil
        }
        return DefenseTemplatePreview(formation: formation, diagram: diagram)
    }

    var body: some View {
        GeometryReader { geometry in
            if let preview {
                DefenseMiniCourt(
                    formation: preview.formation,
                    diagram: preview.diagram,
                    style: style,
                    size: geometry.size
                )
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text("配置図なし")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(DefenseLibraryPalette.ink.opacity(0.55))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(conceptID) の守備配置図")
        .accessibilityIdentifier("defense.template.preview.\(conceptID)")
    }
}

private struct DefenseTemplatePreview {
    let formation: FormationDefinition
    let diagram: DefensiveCourtDiagram
}

private struct DefenseMiniCourt: View {
    let formation: FormationDefinition
    let diagram: DefensiveCourtDiagram
    let style: DefenseDiagramStyle
    let size: CGSize

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.80, green: 0.49, blue: 0.18), Color(red: 0.94, green: 0.72, blue: 0.34)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            DefenseMiniCourtLines()
                .stroke(Color.white.opacity(0.82), lineWidth: max(1, min(size.width, size.height) * 0.011))
                .padding(size.width * 0.06)

            ForEach(formation.players) { player in
                offenseMarker(for: player)
            }

            ForEach(diagram.placements) { placement in
                defenderMarker(for: placement)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private func offenseMarker(for player: FormationPlayer) -> some View {
        let point = position(for: CourtLayout.displayPoint(for: player.spot))
        let isKanny = player.role == .kanny
        Circle()
            .fill(isKanny ? DefenseLibraryPalette.gold : Color.white)
            .frame(width: markerSize, height: markerSize)
            .overlay {
                Circle().stroke(DefenseLibraryPalette.ink.opacity(0.72), lineWidth: 1)
            }
            .overlay {
                if isKanny {
                    Text("K")
                        .font(.system(size: markerSize * 0.52, weight: .black, design: .rounded))
                        .foregroundStyle(DefenseLibraryPalette.ink)
                }
            }
            .position(point)
    }

    @ViewBuilder
    private func defenderMarker(for placement: DefensiveCourtDiagramPlacement) -> some View {
        let point = position(for: CourtLayout.displayPoint(from: placement.position))
        let isPressure = placement.coverageKind == .doubleTeam
            || (style == .pressure && placement.coverageKind == .help)
        Circle()
            .fill(placement.coverageKind == .help ? DefenseLibraryPalette.blue : DefenseLibraryPalette.red)
            .frame(width: markerSize, height: markerSize)
            .overlay {
                Circle().stroke(Color.white.opacity(0.92), lineWidth: 1)
            }
            .overlay {
                if isPressure {
                    Circle()
                        .stroke(DefenseLibraryPalette.gold, lineWidth: 2)
                        .frame(width: markerSize + 7, height: markerSize + 7)
                }
            }
            .position(point)
    }

    private var markerSize: CGFloat {
        max(8, min(17, min(size.width, size.height) * 0.095))
    }

    private func position(for point: NormalizedCourtPoint) -> CGPoint {
        CGPoint(x: point.x * size.width, y: (1 - point.y) * size.height)
    }
}

private struct DefenseMiniCourtLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRoundedRect(in: rect, cornerSize: CGSize(width: rect.width * 0.08, height: rect.width * 0.08))
        let paint = CGRect(
            x: rect.midX - rect.width * 0.20,
            y: rect.minY,
            width: rect.width * 0.40,
            height: rect.height * 0.36
        )
        path.addRect(paint)
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.36),
            radius: rect.width * 0.13,
            startAngle: .degrees(0),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.05),
            radius: rect.width * 0.40,
            startAngle: .degrees(205),
            endAngle: .degrees(335),
            clockwise: false
        )
        return path
    }
}

private struct DefenseExplanationCard: View {
    let concept: LearningConcept
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DefenseExplanationRow(
                icon: "target",
                color: DefenseLibraryPalette.red,
                title: "守備の目的",
                detail: concept.objectiveJP,
                compact: compact
            )
            DefenseExplanationDivider()
            DefenseExplanationRow(
                icon: "shield.fill",
                color: DefenseLibraryPalette.blue,
                title: "守備の強み",
                detail: concept.protectsJP,
                compact: compact
            )
            DefenseExplanationDivider()
            DefenseExplanationRow(
                icon: "exclamationmark.triangle.fill",
                color: DefenseLibraryPalette.gold,
                title: "守備の弱点（代償）",
                detail: concept.concedesJP,
                compact: compact
            )
            DefenseExplanationDivider()
            DefenseExplanationRow(
                icon: "lightbulb.fill",
                color: DefenseLibraryPalette.green,
                title: "攻撃の考え方",
                detail: concept.followUpsJP.isEmpty ? concept.detailedDefinitionJP : concept.followUpsJP.joined(separator: "・"),
                compact: compact
            )
        }
        .padding(compact ? 8 : 12)
        .background(DefenseLibraryPalette.white, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
    }
}

private struct DefenseExplanationRow: View {
    let icon: String
    let color: Color
    let title: String
    let detail: String
    let compact: Bool

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 7 : 10) {
            Image(systemName: icon)
                .font(.system(size: compact ? 15 : 20, weight: .black))
                .foregroundStyle(color)
                .frame(width: compact ? 19 : 25)
            VStack(alignment: .leading, spacing: compact ? 2 : 4) {
                Text(title)
                    .font(.system(size: compact ? 10 : 15, weight: .black))
                    .foregroundStyle(color)
                Text(detail)
                    .font(.system(size: compact ? 9 : 12, weight: .semibold))
                    .foregroundStyle(DefenseLibraryPalette.ink)
                    .lineLimit(compact ? 1 : 3)
                    .minimumScaleFactor(compact ? 0.60 : 0.72)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, compact ? 2 : 7)
    }
}

private struct DefenseExplanationDivider: View {
    var body: some View {
        Rectangle()
            .fill(DefenseLibraryPalette.line)
            .frame(height: 1)
    }
}

private struct DefenseCounterCard: View {
    let concept: LearningConcept
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            Text("ベストな攻撃選択")
                .font(.system(size: compact ? 11 : 16, weight: .black))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, compact ? 8 : 11)
                .padding(.vertical, compact ? 5 : 7)
                .background(DefenseLibraryPalette.green, in: RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous))

            Text(recommendedName.uppercased())
                .font(.system(size: compact ? 16 : 23, weight: .black))
                .foregroundStyle(DefenseLibraryPalette.green)
                .lineLimit(compact ? 1 : 2)
                .minimumScaleFactor(0.60)

            DefenseArtworkImage(
                candidates: ["defense-template-backdoor-v2", "defense-template-toplock-v1"],
                contentMode: .fill
            )
            .frame(maxWidth: .infinity)
            // Reserve room for the reason below the diagram on a landscape phone.
            .frame(height: compact ? 54 : 150)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous))

            Text("なぜ有効か？")
                .font(.system(size: compact ? 11 : 15, weight: .black))
                .foregroundStyle(DefenseLibraryPalette.green)
            Text(counterExplanation)
                .font(.system(size: compact ? 9 : 12, weight: .semibold))
                .foregroundStyle(DefenseLibraryPalette.ink)
                .lineLimit(compact ? 1 : 4)
                .minimumScaleFactor(compact ? 0.60 : 0.70)
        }
        .padding(compact ? 8 : 11)
        .background(DefenseLibraryPalette.white, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
    }

    private var recommendedName: String {
        concept.followUpsJP.first ?? "バックドア"
    }

    private var counterExplanation: String {
        "守備が優先している場所を見て、空いた \(concept.concedesJP) を素早く使います。"
    }
}

private struct DefenseTemplateCarousel: View {
    let concepts: [LearningConcept]
    let content: ScenarioContent?
    let selectedConceptID: String
    let compact: Bool
    let onSelect: (LearningConcept) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            Text("他の守備テンプレート")
                .font(.system(size: compact ? 10 : 14, weight: .black))
                .foregroundStyle(.white)
                .padding(.leading, compact ? 3 : 6)

            GeometryReader { geometry in
                let gap: CGFloat = compact ? 5 : 8
                let cardWidth = max(110, (geometry.size.width - (gap * CGFloat(max(concepts.count - 1, 0)))) / CGFloat(max(concepts.count, 1)))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: gap) {
                        ForEach(Array(concepts.enumerated()), id: \.element.id) { index, concept in
                            Button {
                                onSelect(concept)
                            } label: {
                                DefenseTemplateCard(
                                    concept: concept,
                                    content: content,
                                    templateNumber: index + 1,
                                    isSelected: concept.id == selectedConceptID,
                                    compact: compact
                                )
                                .frame(width: cardWidth)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(compact ? 7 : 10)
        .background(DefenseLibraryPalette.ink.opacity(0.55), in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous)
                .stroke(.white.opacity(0.17), lineWidth: 1)
        }
    }
}

private struct DefenseTemplateCard: View {
    let concept: LearningConcept
    let content: ScenarioContent?
    let templateNumber: Int
    let isSelected: Bool
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 4) {
            HStack(spacing: 5) {
                Text(String(format: "%02d", templateNumber))
                    .font(.system(size: compact ? 9 : 11, weight: .black, design: .monospaced))
                    .foregroundStyle(DefenseLibraryPalette.ink.opacity(0.70))
                Text(concept.englishName.uppercased())
                    .font(.system(size: compact ? 9 : 12, weight: .black))
                    .foregroundStyle(DefenseLibraryPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)
            }
            DefenseStars(compact: compact, highlightedCount: max(1, min(4, templateNumber)))
            DefenseTemplateSchematic(
                conceptID: concept.id,
                content: content,
                style: .setup
            )
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 28 : 68)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 4 : 6, style: .continuous))
            Text("対策: \(concept.followUpsJP.first ?? "状況を読む")")
                .font(.system(size: compact ? 8 : 10, weight: .bold))
                .foregroundStyle(DefenseLibraryPalette.green)
                .lineLimit(1)
                .minimumScaleFactor(0.58)
        }
        .padding(compact ? 5 : 8)
        .background(DefenseLibraryPalette.white, in: RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous)
                .stroke(isSelected ? DefenseLibraryPalette.gold : DefenseLibraryPalette.line, lineWidth: isSelected ? 3 : 1)
        }
    }
}

private struct DefenseLibraryFooter: View {
    let concept: LearningConcept
    let compact: Bool
    let onStartPractice: () -> Void

    var body: some View {
        HStack(spacing: compact ? 7 : 11) {
            HStack(spacing: compact ? 6 : 10) {
                DefenseArtworkImage(candidates: ["kanny-coach-tip-v2", "kanny-portrait-arena-v2", "kanny-court-player-v1"])
                    .frame(width: compact ? 47 : 68, height: compact ? 50 : 73)
                    .clipped()

                VStack(alignment: .leading, spacing: compact ? 2 : 4) {
                    Text("コーチのヒント")
                        .font(.system(size: compact ? 10 : 14, weight: .black))
                        .foregroundStyle(DefenseLibraryPalette.green)
                    Text("守備が何を捨てているかを見つけ、その空いた場所を次の一手で使おう。")
                        .font(.system(size: compact ? 9 : 12, weight: .semibold))
                        .foregroundStyle(DefenseLibraryPalette.ink)
                        .lineLimit(compact ? 2 : 3)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(compact ? 6 : 9)
            .background(DefenseLibraryPalette.white, in: RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))

            DefenseLegend(compact: compact)
                .frame(width: compact ? 158 : 215)

            Button(action: onStartPractice) {
                VStack(spacing: compact ? 3 : 5) {
                    Text("練習モードで試す")
                        .font(.system(size: compact ? 12 : 17, weight: .black))
                    Text("\(concept.japaneseName) の問題に挑戦")
                        .font(.system(size: compact ? 8 : 10, weight: .bold))
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: compact ? 21 : 28, weight: .black))
                }
                .foregroundStyle(DefenseLibraryPalette.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DefenseLibraryPalette.gold, in: RoundedRectangle(cornerRadius: compact ? 8 : 11, style: .continuous))
            }
            .buttonStyle(.plain)
            .frame(width: compact ? 135 : 205)
        }
    }
}

private struct DefenseLegend: View {
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
            Text("記号の説明")
                .font(.system(size: compact ? 9 : 12, weight: .black))
                .foregroundStyle(DefenseLibraryPalette.ink)
            HStack(spacing: compact ? 4 : 6) {
                Circle().fill(DefenseLibraryPalette.blue).frame(width: compact ? 8 : 11, height: compact ? 8 : 11)
                Text("攻撃")
                Circle().fill(DefenseLibraryPalette.red).frame(width: compact ? 8 : 11, height: compact ? 8 : 11)
                Text("守備")
            }
            .font(.system(size: compact ? 8 : 10, weight: .bold))
            .foregroundStyle(DefenseLibraryPalette.ink.opacity(0.78))
            Text("コート上の配置と役割を見比べよう。")
                .font(.system(size: compact ? 8 : 10, weight: .semibold))
                .foregroundStyle(DefenseLibraryPalette.ink.opacity(0.70))
                .lineLimit(2)
        }
        .padding(compact ? 6 : 9)
        .frame(maxHeight: .infinity, alignment: .leading)
        .background(DefenseLibraryPalette.softWhite, in: RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))
    }
}

private struct DefenseStars: View {
    let compact: Bool
    let highlightedCount: Int

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= highlightedCount ? "star.fill" : "star")
                    .font(.system(size: compact ? 6 : 8, weight: .bold))
                    .foregroundStyle(index <= highlightedCount ? DefenseLibraryPalette.gold : DefenseLibraryPalette.ink.opacity(0.32))
            }
        }
    }
}

private struct DefenseArtworkImage: View {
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
