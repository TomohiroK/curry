import SwiftUI

struct KannyTutorialView: View {
    let onFinish: () -> Void

    @State private var currentStep = 0

    private let steps = KannyTutorialStep.all

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 520
            let step = steps[currentStep]

            ZStack {
                TutorialBackdrop()
                    // The tutorial is a full-screen coaching mode, so its dark arena must also cover the landscape safe-area margins.
                    .ignoresSafeArea()

                VStack(spacing: compact ? 10 : 16) {
                    header(compact: compact)

                    HStack(spacing: compact ? 16 : 28) {
                        TutorialArtwork(kind: step.artwork)
                            .frame(width: geometry.size.width * (compact ? 0.34 : 0.39))
                            .frame(maxHeight: .infinity)

                        VStack(alignment: .leading, spacing: compact ? 8 : 13) {
                            Text(step.eyebrow)
                                .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                                .tracking(1.1)
                                .foregroundStyle(KannyPalette.warmGold)

                            Text(step.title)
                                .font(.system(size: compact ? 23 : 32, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(step.detail)
                                .font(.system(size: compact ? 13 : 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.78))
                                .fixedSize(horizontal: false, vertical: true)

                            Label(step.actionHint, systemImage: step.actionIcon)
                                .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                                .foregroundStyle(KannyPalette.midnight)
                                .padding(.horizontal, compact ? 12 : 16)
                                .padding(.vertical, compact ? 9 : 11)
                                .background(KannyPalette.warmGold, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: .infinity)

                    footer(compact: compact)
                }
                .padding(compact ? 16 : 28)
            }
            .ignoresSafeArea()
        }
        .interactiveDismissDisabled()
    }

    private func header(compact: Bool) -> some View {
        HStack {
            Label("KANNY COACH", systemImage: "basketball.fill")
                .font(.system(size: compact ? 14 : 17, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Spacer()

            Text("STEP \(currentStep + 1) / \(steps.count)")
                .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.65))

            Button("スキップ", action: onFinish)
                .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.warmGold)
                .padding(.leading, compact ? 10 : 15)
        }
    }

    private func footer(compact: Bool) -> some View {
        HStack(spacing: compact ? 10 : 14) {
            Button {
                guard currentStep > 0 else { return }
                currentStep -= 1
            } label: {
                Label("戻る", systemImage: "chevron.left")
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 13 : 17)
                    .padding(.vertical, compact ? 10 : 12)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(currentStep == 0)
            .opacity(currentStep == 0 ? 0.38 : 1)

            Spacer()

            HStack(spacing: 5) {
                ForEach(steps.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == currentStep ? KannyPalette.warmGold : .white.opacity(0.28))
                        .frame(width: index == currentStep ? 20 : 7, height: 7)
                }
            }

            Spacer()

            Button {
                if currentStep == steps.count - 1 {
                    onFinish()
                } else {
                    currentStep += 1
                }
            } label: {
                Label(
                    currentStep == steps.count - 1 ? "ゲームを始める" : "次へ",
                    systemImage: currentStep == steps.count - 1 ? "play.fill" : "arrow.right"
                )
                .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.midnight)
                .padding(.horizontal, compact ? 13 : 17)
                .padding(.vertical, compact ? 10 : 12)
                .background(KannyPalette.warmGold, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}

private struct TutorialBackdrop: View {
    var body: some View {
        KannyPalette.midnight
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(KannyPalette.navyLift.opacity(0.56))
                    .frame(height: 86)
            }
    }
}

private struct TutorialArtwork: View {
    let kind: KannyTutorialArtwork

    var body: some View {
        ZStack {
            switch kind {
            case .kanny:
                KannyArtworkImage("kanny-portrait-arena-v2")
                    .padding(10)
            case .court:
                KannyArtworkImage("court-topdown-arena-v2", contentMode: .fill)
                    .clipped()
            case .cards:
                KannyArtworkImage("tactic-card-backdoor-v2", contentMode: .fill)
                    .padding(16)
                    .background(KannyPalette.midnight)
            case .defense:
                KannyArtworkImage("defense-template-setup-v2")
                    .padding(18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(KannyPalette.midnight.opacity(0.45), in: RoundedRectangle(cornerRadius: 25, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 25, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
        .clipped()
    }
}

private struct KannyTutorialStep {
    let eyebrow: String
    let title: String
    let detail: String
    let actionHint: String
    let actionIcon: String
    let artwork: KannyTutorialArtwork

    static let all: [KannyTutorialStep] = [
        KannyTutorialStep(
            eyebrow: "STEP 1 / MISSION",
            title: "まず、コートを読む",
            detail: "白いユニフォームがKannyと味方、紺のユニフォームが守備です。ミッションは、Kannyに3ポイントのチャンスを作ること。",
            actionHint: "コートと右の守備表示を確認",
            actionIcon: "eye.fill",
            artwork: .court
        ),
        KannyTutorialStep(
            eyebrow: "STEP 2 / HAND",
            title: "大きく開く手札を見る",
            detail: "ゲーム開始後と各プレーの後に、今の局面で選べる5つの戦術カードが大きく自動表示されます。カードの評価はまだ見えません。",
            actionHint: "ポップアップのカードを確認",
            actionIcon: "rectangle.stack.fill",
            artwork: .cards
        ),
        KannyTutorialStep(
            eyebrow: "STEP 3 / CHOICE",
            title: "一手を1枚選ぶ",
            detail: "カードをタップすると、そのプレーが実行されます。結果と評価を見て、守備の狙いを読み直しましょう。",
            actionHint: "カードを1枚タップして実行",
            actionIcon: "hand.tap.fill",
            artwork: .kanny
        ),
        KannyTutorialStep(
            eyebrow: "STEP 4 / READ",
            title: "迷ったら、読み取り補助",
            detail: "右の「読み取り補助」で守備者の向き、パスコース、守られているスペースを重ねて確認できます。いつでも閉じてプレーへ戻れます。",
            actionHint: "右の読み取り補助を使う",
            actionIcon: "scope",
            artwork: .defense
        )
    ]
}

private enum KannyTutorialArtwork {
    case kanny
    case court
    case cards
    case defense
}
