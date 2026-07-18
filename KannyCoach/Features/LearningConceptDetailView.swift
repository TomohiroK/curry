import SwiftUI

struct LearningConceptDetailView: View {
    let concept: LearningConcept
    let onStartPractice: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    KannyPill(concept.kind.displayNameJP, color: concept.kind == .defense ? KannyPalette.coral : KannyPalette.teal)
                    Text(concept.japaneseName)
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    Text(concept.englishName)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(KannyPalette.ink.opacity(0.64))
                    Text(concept.shortDefinitionJP)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                }

                LearningRouteDiagram(concept: concept)
                    .frame(height: 190)
                    .kannyCardSurface()

                Text(concept.detailedDefinitionJP)
                    .font(.system(size: 16, weight: .regular, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.86))
                    .lineSpacing(4)
                    .padding(18)
                    .kannyCardSurface()

                if concept.kind == .defense {
                    defenseDetail
                } else {
                    offenseDetail
                }

                Button(action: onStartPractice) {
                    Label(KannyStrings.startPractice, systemImage: "play.fill")
                }
                .buttonStyle(KannyPrimaryButtonStyle())
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
            }
            .padding(20)
        }
        .background(KannyPalette.paper.ignoresSafeArea())
        .navigationTitle(concept.japaneseName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var offenseDetail: some View {
        VStack(spacing: 12) {
            LearningDetailRow(title: L10n.string("learning.detail.prerequisites", fallback: "必要な位置・前提"), value: concept.prerequisitesJP, color: KannyPalette.teal)
            LearningDetailRow(title: L10n.string("learning.detail.objective", fallback: "狙い"), value: concept.objectiveJP, color: KannyPalette.gold)
            LearningDetailRow(title: L10n.string("learning.detail.effective", fallback: "有効な守備"), value: concept.effectiveAgainstJP, color: KannyPalette.teal)
            LearningDetailRow(title: L10n.string("learning.detail.poor", fallback: "苦手な守備"), value: concept.poorMatchupsJP, color: KannyPalette.coral)
            if !concept.followUpsJP.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Text(L10n.string("learning.detail.followups", fallback: "よくある次の一手"))
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    FlowLayout(spacing: 7) {
                        ForEach(concept.followUpsJP, id: \.self) { followUp in
                            KannyPill(followUp, color: KannyPalette.teal)
                        }
                    }
                }
                .padding(17)
                .kannyCardSurface()
            }
        }
    }

    private var defenseDetail: some View {
        VStack(spacing: 12) {
            if !concept.responsibilitiesJP.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.string("learning.detail.responsibilities", fallback: "各守備者の役割"))
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(KannyPalette.ink)
                    ForEach(concept.responsibilitiesJP, id: \.self) { responsibility in
                        Label(responsibility, systemImage: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(KannyPalette.ink.opacity(0.84))
                            .symbolRenderingMode(.hierarchical)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(17)
                .kannyCardSurface()
            }
            LearningDetailRow(title: L10n.string("learning.detail.protects", fallback: "守るもの"), value: concept.protectsJP, color: KannyPalette.coral)
            LearningDetailRow(title: L10n.string("learning.detail.concedes", fallback: "譲るもの"), value: concept.concedesJP, color: KannyPalette.gold)
            if !concept.followUpsJP.isEmpty {
                LearningDetailRow(title: L10n.string("learning.detail.counters", fallback: "想定するカウンター"), value: concept.followUpsJP.joined(separator: "・"), color: KannyPalette.teal)
            }
        }
    }
}

private struct LearningDetailRow: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 11, height: 11)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(value)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .kannyCardSurface()
    }
}

private struct LearningRouteDiagram: View {
    let concept: LearningConcept

    var body: some View {
        Canvas { context, size in
            let court = CGRect(x: size.width * 0.12, y: size.height * 0.08, width: size.width * 0.76, height: size.height * 0.82)
            context.fill(Path(roundedRect: court, cornerRadius: 18), with: .color(KannyPalette.wood))
            context.stroke(Path(roundedRect: court, cornerRadius: 18), with: .color(.white.opacity(0.86)), lineWidth: 2)

            let rim = CGPoint(x: court.midX, y: court.minY + 19)
            context.stroke(Path(ellipseIn: CGRect(x: rim.x - 13, y: rim.y - 5, width: 26, height: 10)), with: .color(KannyPalette.coral), lineWidth: 3)

            let kannyStart = CGPoint(x: court.minX + court.width * 0.23, y: court.midY + court.height * 0.18)
            let target = CGPoint(x: court.midX, y: court.midY - court.height * 0.02)
            let defender = CGPoint(x: court.minX + court.width * 0.17, y: court.midY + court.height * 0.25)
            let screener = CGPoint(x: court.minX + court.width * 0.37, y: court.midY + court.height * 0.11)

            if concept.kind == .defense {
                drawPlayer(context: context, point: target, fill: KannyPalette.coral, label: "D")
                drawPlayer(context: context, point: kannyStart, fill: KannyPalette.teal, label: "K")
                let line = Path { path in
                    path.move(to: target)
                    path.addLine(to: kannyStart)
                }
                context.stroke(line, with: .color(KannyPalette.coral), style: .init(lineWidth: 3, lineCap: .round, dash: [7, 5]))
            } else {
                drawPlayer(context: context, point: kannyStart, fill: KannyPalette.teal, label: "K")
                drawPlayer(context: context, point: defender, fill: KannyPalette.coral, label: "D")
                drawPlayer(context: context, point: screener, fill: KannyPalette.gold, label: "S")
                let route = Path { path in
                    path.move(to: kannyStart)
                    path.addCurve(to: target, control1: CGPoint(x: court.midX * 0.76, y: court.midY - 5), control2: CGPoint(x: court.midX * 1.02, y: court.midY + 28))
                }
                context.stroke(route, with: .color(KannyPalette.teal), style: .init(lineWidth: 4, lineCap: .round, dash: [8, 5]))
            }
        }
        .accessibilityLabel(L10n.string("learning.diagram", fallback: "戦術の配置図"))
    }

    private func drawPlayer(context: GraphicsContext, point: CGPoint, fill: Color, label: String) {
        let circle = CGRect(x: point.x - 16, y: point.y - 16, width: 32, height: 32)
        context.fill(Path(ellipseIn: circle), with: .color(fill))
        context.draw(Text(label).font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(.white), at: point)
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let rows = rows(for: subviews, in: width)
        return CGSize(width: width, height: rows.reduce(0) { $0 + $1.height } + max(0, CGFloat(rows.count - 1) * spacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }

    private func rows(for subviews: Subviews, in width: CGFloat) -> [CGSize] {
        guard width > 0 else { return [] }
        var rows: [CGSize] = []
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > width, rowWidth > 0 {
                rows.append(CGSize(width: rowWidth, height: rowHeight))
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += (rowWidth == 0 ? 0 : spacing) + size.width
            rowHeight = max(rowHeight, size.height)
        }
        if rowWidth > 0 {
            rows.append(CGSize(width: rowWidth, height: rowHeight))
        }
        return rows
    }
}
