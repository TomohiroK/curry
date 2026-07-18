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
}

struct PossessionReviewView: View {
    let decisions: [ReviewDecisionPresentation]
    let outcomeTitle: String
    let outcomeDetail: String
    let onContinue: () -> Void
    let onRetry: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    KannySectionHeader(
                        eyebrow: L10n.string("review.eyebrow", fallback: "POSSESSION REVIEW"),
                        title: L10n.string("review.title", fallback: "ポゼッションレビュー"),
                        subtitle: L10n.string("review.subtitle", fallback: "選択・予測・守備の変化を順番に振り返ろう。")
                    )

                    outcomeCard

                    ForEach(decisions) { decision in
                        ReviewDecisionCard(decision: decision)
                    }

                    HStack(spacing: 12) {
                        Button(action: onRetry) {
                            Label(KannyStrings.retry, systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                        .tint(KannyPalette.teal)

                        Button(action: onContinue) {
                            Label(KannyStrings.continueGame, systemImage: "arrow.right")
                        }
                        .buttonStyle(KannyPrimaryButtonStyle())
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
                }
                .padding(20)
            }
            .background(KannyPalette.paper.ignoresSafeArea())
            .navigationTitle(KannyStrings.review)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var outcomeCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: outcomeIcon)
                .font(.system(size: 27, weight: .black))
                .foregroundStyle(outcomeColor)
                .frame(width: 38)
            VStack(alignment: .leading, spacing: 4) {
                Text(outcomeTitle)
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundStyle(KannyPalette.ink)
                Text(outcomeDetail)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(17)
        .background(outcomeColor.opacity(0.11), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(outcomeColor.opacity(0.24), lineWidth: 1)
        }
    }

    private var outcomeColor: Color {
        decisions.last?.stars ?? 0 >= 4 ? KannyPalette.teal : KannyPalette.coral
    }

    private var outcomeIcon: String {
        decisions.last?.stars ?? 0 >= 4 ? "basketball.fill" : "lightbulb.fill"
    }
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
                ClockItem(title: L10n.string("review.clockNext", fallback: "次局面"), value: time(decision.remainingClock), color: KannyPalette.teal)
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
