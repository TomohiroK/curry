import SwiftUI

struct KannyPreGameSpotlightView: View {
    let courtState: CourtSceneState
    let finalActionTitle: String
    let finalActionSymbol: String
    let onStartGame: () -> Void
    let onGoHome: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var currentStep = 0

    private let steps = PreGameSpotlightStep.all

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 520
            let step = steps[currentStep]
            let instructionWidth = min(
                geometry.size.width * (compact ? 0.66 : 0.56),
                compact ? 430 : 620
            )

            ZStack {
                Color.black

                CourtSceneView(
                    state: courtState.highlighting(step.spotlightTarget),
                    reducedMotion: reducedMotion
                )
                .overlay(Color.black.opacity(0.22))
                .ignoresSafeArea()

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.72),
                        .clear,
                        Color.black.opacity(0.82)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack(spacing: compact ? 10 : 16) {
                    header(step: step, compact: compact)

                    HStack(alignment: .top, spacing: compact ? 8 : 16) {
                        SpotlightInstructionCard(step: step, compact: compact)
                            .frame(width: instructionWidth, alignment: .leading)

                        Spacer(minLength: 0)

                        controls(compact: compact)
                    }

                    Spacer(minLength: 0)
                }
                .padding(compact ? 14 : 26)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .interactiveDismissDisabled()
    }

    private func header(step: PreGameSpotlightStep, compact: Bool) -> some View {
        HStack(spacing: compact ? 7 : 10) {
            Image(systemName: "scope")
                .font(.system(size: compact ? 13 : 18, weight: .black))
                .foregroundStyle(step.accent)

            Text("試合前チェック")
                .font(.system(size: compact ? 13 : 18, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Spacer(minLength: 0)

            Text("\(currentStep + 1) / \(steps.count)")
                .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .padding(.horizontal, compact ? 8 : 11)
                .padding(.vertical, compact ? 5 : 7)
                .background(.black.opacity(0.48), in: Capsule())

            Button(action: onGoHome) {
                Label("ホーム", systemImage: "house.fill")
                    .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 8 : 11)
                    .padding(.vertical, compact ? 5 : 7)
                    .background(.black.opacity(0.48), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, compact ? 11 : 16)
        .padding(.vertical, compact ? 9 : 12)
        .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: compact ? 10 : 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 15, style: .continuous)
                .stroke(step.accent.opacity(0.74), lineWidth: 1.5)
        }
    }

    private func controls(compact: Bool) -> some View {
        HStack(spacing: compact ? 10 : 14) {
            if currentStep > 0 {
                Button {
                    withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.22)) {
                        currentStep -= 1
                    }
                } label: {
                    Label("戻る", systemImage: "chevron.left")
                        .font(.system(size: compact ? 12 : 15, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, compact ? 13 : 18)
                        .padding(.vertical, compact ? 10 : 13)
                        .background(.black.opacity(0.60), in: RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                if currentStep == steps.count - 1 {
                    onStartGame()
                } else {
                    withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.22)) {
                        currentStep += 1
                    }
                }
            } label: {
                let isFinalStep = currentStep == steps.count - 1
                Label(
                    isFinalStep ? finalActionTitle : "次へ",
                    systemImage: isFinalStep ? finalActionSymbol : "arrow.right"
                )
                .font(.system(size: compact ? 13 : 16, weight: .black, design: .rounded))
                .foregroundStyle(.black)
                .padding(.horizontal, compact ? 17 : 24)
                .padding(.vertical, compact ? 11 : 15)
                .background(steps[currentStep].accent, in: RoundedRectangle(cornerRadius: compact ? 11 : 15, style: .continuous))
                .shadow(color: steps[currentStep].accent.opacity(0.58), radius: compact ? 7 : 12, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(currentStep == steps.count - 1 ? finalActionTitle : "次の位置を見る")
            .accessibilityIdentifier(currentStep == steps.count - 1 ? "game.pregame.start" : "game.pregame.next")
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

private struct SpotlightInstructionCard: View {
    let step: PreGameSpotlightStep
    let compact: Bool

    var body: some View {
        HStack(alignment: .center, spacing: compact ? 10 : 16) {
            Image(systemName: step.symbol)
                .font(.system(size: compact ? 26 : 40, weight: .black))
                .foregroundStyle(step.accent)
                .frame(width: compact ? 42 : 62)

            VStack(alignment: .leading, spacing: compact ? 3 : 7) {
                Text(step.eyebrow)
                    .font(.system(size: compact ? 9 : 12, weight: .black, design: .rounded))
                    .tracking(compact ? 0.6 : 1)
                    .foregroundStyle(step.accent)

                Text(step.title)
                    .font(.system(size: compact ? 18 : 27, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                Text(step.detail)
                    .font(.system(size: compact ? 11 : 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(compact ? 12 : 18)
        .background(.black.opacity(0.80), in: RoundedRectangle(cornerRadius: compact ? 13 : 19, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 13 : 19, style: .continuous)
                .stroke(step.accent.opacity(0.82), lineWidth: 2)
        }
        .shadow(color: step.accent.opacity(0.28), radius: compact ? 10 : 18, y: 5)
        .accessibilityElement(children: .combine)
    }
}

private struct PreGameSpotlightStep: Identifiable {
    let target: CourtSpotlightTarget
    let eyebrow: String
    let title: String
    let detail: String
    let symbol: String
    let accent: Color

    var id: String { title }
    var spotlightTarget: CourtSpotlightTarget { target }

    static let all: [PreGameSpotlightStep] = [
        PreGameSpotlightStep(
            target: .kanny,
            eyebrow: "KANNY POSITION",
            title: "光っている選手がカニー",
            detail: "ゴールドのリングで位置を確認。ここへ3Pのチャンスを作ります。",
            symbol: "scope",
            accent: Color(red: 1.0, green: 0.77, blue: 0.08)
        ),
        PreGameSpotlightStep(
            target: .ballHandler,
            eyebrow: "BALL HANDLER POSITION",
            title: "青く光る選手がボールマン",
            detail: "最初にボールを持つ味方です。カニーへつながるプレーを選びます。",
            symbol: "basketball.fill",
            accent: Color(red: 0.08, green: 0.62, blue: 1.0)
        ),
        PreGameSpotlightStep(
            target: .both,
            eyebrow: "CONNECT THE TWO",
            title: "カードで2人をつなぐ",
            detail: "ゲーム開始後、まず相手の守備パターンを読みます。全体を確認してから「戦術を選ぶ」を押すと、大きな手札が開きます。",
            symbol: "rectangle.stack.fill",
            accent: Color(red: 1.0, green: 0.77, blue: 0.08)
        ),
        PreGameSpotlightStep(
            target: .both,
            eyebrow: "READ THE RESULT",
            title: "選択と局面を見比べる",
            detail: "カードの評価と局面の好転・悪化を色で確認します。迷ったら「配置を確認」で守備の向きを読みましょう。",
            symbol: "checkmark.circle.fill",
            accent: Color(red: 0.20, green: 0.86, blue: 0.47)
        ),
        PreGameSpotlightStep(
            target: .both,
            eyebrow: "GAME READY",
            title: "2人の位置を確認できました",
            detail: "ボールマンからカニーへ、守備の隙を突く一手を組み立てましょう。",
            symbol: "checkmark.seal.fill",
            accent: Color(red: 1.0, green: 0.77, blue: 0.08)
        )
    ]
}
