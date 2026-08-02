import SwiftUI

struct KannyHomeView: View {
    let store: GameStore
    let onStartGame: () -> Void
    let onOpenOffenseLab: () -> Void
    let onOpenDefenseLab: () -> Void
    let onOpenGlossary: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let layout = HomeLayout(size: geometry.size)

            ZStack {
                HomeArenaBackdrop()

                VStack(spacing: layout.gap) {
                    HStack(spacing: layout.gap) {
                        HomeHeroColumn(layout: layout)
                            .frame(width: layout.heroColumnWidth)

                        HomeActionColumn(
                            layout: layout,
                            store: store,
                            onStartGame: onStartGame,
                            onOpenOffenseLab: onOpenOffenseLab,
                            onOpenDefenseLab: onOpenDefenseLab,
                            onOpenGlossary: onOpenGlossary,
                            onOpenSettings: onOpenSettings
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    HomeBottomNavigation(compact: layout.isCompact)
                        .frame(height: layout.navigationHeight)
                }
                .padding(layout.padding)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .environment(\.colorScheme, .dark)
        }
    }
}

private enum HomePalette {
    static let black = Color(red: 0.010, green: 0.019, blue: 0.032)
    static let deepNavy = Color(red: 0.016, green: 0.062, blue: 0.120)
    static let panel = Color(red: 0.030, green: 0.072, blue: 0.124)
    static let panelLift = Color(red: 0.060, green: 0.130, blue: 0.220)
    static let blue = Color(red: 0.065, green: 0.390, blue: 0.720)
    static let gold = Color(red: 1.000, green: 0.735, blue: 0.085)
    static let warmGold = Color(red: 1.000, green: 0.865, blue: 0.400)
    static let red = Color(red: 0.720, green: 0.115, blue: 0.095)
    static let purple = Color(red: 0.285, green: 0.135, blue: 0.490)
    static let text = Color(red: 0.965, green: 0.977, blue: 1.000)
    static let muted = Color(red: 0.660, green: 0.710, blue: 0.790)
    static let line = Color.white.opacity(0.18)
}

private struct HomeLayout {
    let size: CGSize

    var isCompact: Bool { size.height < 510 || size.width < 1_050 }
    var padding: CGFloat { isCompact ? 8 : 14 }
    var gap: CGFloat { isCompact ? 6 : 12 }
    var navigationHeight: CGFloat { isCompact ? 48 : 74 }
    var heroColumnWidth: CGFloat { size.width * (isCompact ? 0.42 : 0.425) }
    var profileHeight: CGFloat { isCompact ? 54 : 82 }
    var recentHeight: CGFloat { isCompact ? 66 : 102 }
    var resourceHeight: CGFloat { isCompact ? 36 : 54 }
    var missionHeight: CGFloat { isCompact ? 46 : 72 }
    var labHeight: CGFloat { isCompact ? 74 : 126 }
    var summaryHeight: CGFloat { isCompact ? 40 : 62 }
    func playableHeight(in availableHeight: CGFloat) -> CGFloat {
        let reserved = resourceHeight + missionHeight + labHeight + summaryHeight + (gap * 4)
        return min(max(isCompact ? 92 : 160, availableHeight - reserved), isCompact ? 155 : 320)
    }
}

private struct HomeArenaBackdrop: View {
    var body: some View {
        ZStack {
            HomePalette.black
            KannyArtworkImage("home-arena-backdrop-v1", contentMode: .fill)
                .overlay {
                    LinearGradient(
                        colors: [
                            HomePalette.deepNavy.opacity(0.10),
                            HomePalette.black.opacity(0.30),
                            HomePalette.black.opacity(0.86)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .overlay {
                    LinearGradient(
                        colors: [.clear, HomePalette.black.opacity(0.26)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}

private struct HomeHeroColumn: View {
    let layout: HomeLayout

    var body: some View {
        VStack(spacing: layout.gap) {
            HomeProfileCard(compact: layout.isCompact)
                .frame(height: layout.profileHeight)

            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: layout.isCompact ? 3 : 7) {
                    Text("カニーに")
                        .font(.system(size: layout.isCompact ? 20 : 32, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(HomePalette.warmGold)
                        .shadow(color: .black.opacity(0.9), radius: 0, x: 2, y: 3)

                    Text("打たせろ")
                        .font(.system(size: layout.isCompact ? 31 : 53, weight: .black, design: .rounded))
                        .italic()
                        .kerning(layout.isCompact ? -1.4 : -2.3)
                        .foregroundStyle(HomePalette.text)
                        .shadow(color: .black.opacity(0.95), radius: 0, x: 3, y: 4)

                    Text("戦術コーチシミュレーション")
                        .font(.system(size: layout.isCompact ? 8 : 13, weight: .black, design: .rounded))
                        .tracking(layout.isCompact ? 0.4 : 1.0)
                        .foregroundStyle(HomePalette.text)
                        .padding(.horizontal, layout.isCompact ? 7 : 11)
                        .padding(.vertical, layout.isCompact ? 4 : 7)
                        .background(HomePalette.deepNavy.opacity(0.94), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(HomePalette.gold.opacity(0.72), lineWidth: 1)
                        }
                }
                .padding(.leading, layout.isCompact ? 4 : 12)
                .padding(.top, layout.isCompact ? 2 : 10)

                KannyArtworkImage("home-squad-hero-v1")
                    .scaledToFit()
                    .frame(
                        width: layout.heroColumnWidth * (layout.isCompact ? 0.82 : 0.95),
                        height: max(120, layout.size.height * (layout.isCompact ? 0.48 : 0.60))
                    )
                    .scaleEffect(x: layout.isCompact ? 1.12 : 1.20, y: 1.0, anchor: .bottom)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .offset(y: layout.isCompact ? 7 : 11)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            HomeRecentPlayCard(compact: layout.isCompact)
                .frame(height: layout.recentHeight)
        }
    }
}

private struct HomeProfileCard: View {
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 7 : 12) {
            KannyArtworkImage("kanny-portrait-arena-v2")
                .frame(width: compact ? 42 : 61, height: compact ? 42 : 61)
                .background(HomePalette.black, in: Circle())
                .clipShape(Circle())
                .overlay { Circle().stroke(HomePalette.gold, lineWidth: compact ? 1.5 : 2) }

            VStack(alignment: .leading, spacing: compact ? 1 : 4) {
                Text("KANNY")
                    .font(.system(size: compact ? 13 : 21, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
                Text("戦術コーチ")
                    .font(.system(size: compact ? 9 : 13, weight: .bold, design: .rounded))
                    .foregroundStyle(HomePalette.muted)
                GeometryReader { proxy in
                    Capsule()
                        .fill(HomePalette.black.opacity(0.68))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(LinearGradient(colors: [HomePalette.gold, HomePalette.warmGold], startPoint: .leading, endPoint: .trailing))
                                .frame(width: proxy.size.width * 0.77)
                        }
                }
                .frame(height: compact ? 5 : 9)
            }

            Spacer(minLength: 0)

            VStack(spacing: compact ? 1 : 4) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: compact ? 15 : 24, weight: .bold))
                    .foregroundStyle(HomePalette.gold)
                Text("ROOKIE")
                    .font(.system(size: compact ? 6 : 9, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
            }
            .frame(width: compact ? 42 : 68)
        }
        .padding(.horizontal, compact ? 7 : 12)
        .padding(.vertical, compact ? 5 : 9)
        .homePanel(cornerRadius: compact ? 8 : 13)
    }
}

private struct HomeRecentPlayCard: View {
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 7 : 11) {
            KannyArtworkImage("court-topdown-arena-v2", contentMode: .fill)
                .frame(width: compact ? 76 : 126, height: compact ? 47 : 74)
                .background(HomePalette.deepNavy, in: RoundedRectangle(cornerRadius: compact ? 5 : 8, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: compact ? 5 : 8, style: .continuous))

            VStack(alignment: .leading, spacing: compact ? 2 : 5) {
                Text("最近のプレイ")
                    .font(.system(size: compact ? 8 : 12, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.muted)
                Text("3Pチャンスを発見")
                    .font(.system(size: compact ? 11 : 16, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
                HStack(spacing: compact ? 3 : 5) {
                    ForEach(0..<3, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .font(.system(size: compact ? 7 : 11, weight: .black))
                            .foregroundStyle(HomePalette.gold)
                    }
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "play.fill")
                .font(.system(size: compact ? 12 : 18, weight: .black))
                .foregroundStyle(HomePalette.text)
                .frame(width: compact ? 28 : 42, height: compact ? 28 : 42)
                .background(HomePalette.panelLift, in: RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous))
        }
        .padding(compact ? 7 : 11)
        .homePanel(cornerRadius: compact ? 8 : 13)
    }
}

private struct HomeActionColumn: View {
    let layout: HomeLayout
    let store: GameStore
    let onStartGame: () -> Void
    let onOpenOffenseLab: () -> Void
    let onOpenDefenseLab: () -> Void
    let onOpenGlossary: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let playableHeight = layout.playableHeight(in: proxy.size.height)

            VStack(spacing: layout.gap) {
                HomeResourceBar(compact: layout.isCompact, cardCount: store.availableCardCount, possession: store.possessionNumber, onOpenSettings: onOpenSettings)
                    .frame(height: layout.resourceHeight)

                HStack(spacing: layout.gap) {
                    HomeMissionCard(
                        title: "今日のミッション",
                        detail: "3Pを3回成功させよう",
                        progress: "1 / 3",
                        symbol: "diamond.fill",
                        reward: "×10",
                        accent: HomePalette.blue,
                        compact: layout.isCompact
                    )
                    HomeMissionCard(
                        title: "デイリーチャレンジ",
                        detail: "フレアで得点する",
                        progress: "0 / 1",
                        symbol: "star.circle.fill",
                        reward: "×500",
                        accent: HomePalette.gold,
                        compact: layout.isCompact
                    )
                }
                .frame(height: layout.missionHeight)

                HomePlayCard(compact: layout.isCompact, height: playableHeight, action: onStartGame)

                HStack(spacing: layout.gap) {
                    HomeLearningTile(
                        japaneseTitle: "攻撃を学ぶ",
                        englishTitle: "OFFENSE LAB",
                        detail: "戦術と動きを学び、\n攻撃の引き出しを増やそう",
                        systemImage: "rectangle.3.group.fill",
                        colors: [Color(red: 0.025, green: 0.20, blue: 0.39), Color(red: 0.040, green: 0.31, blue: 0.56)],
                        compact: layout.isCompact,
                        action: onOpenOffenseLab
                    )
                    HomeLearningTile(
                        japaneseTitle: "守備を学ぶ",
                        englishTitle: "DEFENSE LAB",
                        detail: "守備パターンを学び、\n相手の意図を理解しよう",
                        systemImage: "shield.fill",
                        colors: [Color(red: 0.34, green: 0.05, blue: 0.06), Color(red: 0.62, green: 0.12, blue: 0.09)],
                        compact: layout.isCompact,
                        action: onOpenDefenseLab
                    )
                    HomeLearningTile(
                        japaneseTitle: "用語集",
                        englishTitle: "GLOSSARY",
                        detail: "バスケ用語を調べて、\n理解を深めよう",
                        systemImage: "text.book.closed.fill",
                        colors: [Color(red: 0.20, green: 0.08, blue: 0.35), Color(red: 0.36, green: 0.15, blue: 0.56)],
                        compact: layout.isCompact,
                        action: onOpenGlossary
                    )
                }
                .frame(height: layout.labHeight)

                HomeProgressBar(
                    compact: layout.isCompact,
                    cardCount: store.availableCardCount,
                    possession: store.possessionNumber,
                    onOpenSettings: onOpenSettings
                )
                .frame(height: layout.summaryHeight)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct HomeResourceBar: View {
    let compact: Bool
    let cardCount: Int
    let possession: Int
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: compact ? 5 : 10) {
            HomeResourcePill(symbol: "bolt.fill", text: "手札 \(cardCount)", accent: HomePalette.gold, compact: compact)
            HomeResourcePill(symbol: "circle.grid.cross.fill", text: "局面 \(possession) / 5", accent: HomePalette.warmGold, compact: compact)
            HomeResourcePill(symbol: "diamond.fill", text: "学習メモ", accent: HomePalette.blue, compact: compact)

            Button(action: onOpenSettings) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: compact ? 13 : 19, weight: .black))
                    .foregroundStyle(HomePalette.text)
                    .frame(width: compact ? 34 : 52, height: compact ? 32 : 48)
                    .background(HomePalette.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 7 : 11, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: compact ? 7 : 11, style: .continuous)
                            .stroke(HomePalette.line, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("設定を開く")
        }
    }
}

private struct HomeResourcePill: View {
    let symbol: String
    let text: String
    let accent: Color
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : 8) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 9 : 15, weight: .black))
                .foregroundStyle(accent)
            Text(text)
                .font(.system(size: compact ? 8 : 13, weight: .black, design: .rounded))
                .foregroundStyle(HomePalette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, compact ? 7 : 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(HomePalette.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 7 : 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 7 : 11, style: .continuous)
                .stroke(HomePalette.line, lineWidth: 1)
        }
    }
}

private struct HomeMissionCard: View {
    let title: String
    let detail: String
    let progress: String
    let symbol: String
    let reward: String
    let accent: Color
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 6 : 11) {
            VStack(alignment: .leading, spacing: compact ? 2 : 5) {
                Text(title)
                    .font(.system(size: compact ? 8 : 13, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
                Text(detail)
                    .font(.system(size: compact ? 10 : 16, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                HStack(spacing: compact ? 4 : 7) {
                    Capsule()
                        .fill(HomePalette.black.opacity(0.75))
                        .overlay(alignment: .leading) {
                            Capsule().fill(accent).frame(width: compact ? 28 : 74)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: compact ? 4 : 7)
                    Text(progress)
                        .font(.system(size: compact ? 8 : 12, weight: .black, design: .rounded))
                        .foregroundStyle(HomePalette.text)
                }
            }

            VStack(spacing: 1) {
                Image(systemName: symbol)
                    .font(.system(size: compact ? 15 : 24, weight: .black))
                    .foregroundStyle(accent)
                Text(reward)
                    .font(.system(size: compact ? 8 : 12, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
            }
            .frame(width: compact ? 36 : 58)
            .frame(maxHeight: .infinity)
            .background(HomePalette.black.opacity(0.48), in: RoundedRectangle(cornerRadius: compact ? 5 : 8, style: .continuous))
        }
        .padding(compact ? 6 : 11)
        .homePanel(cornerRadius: compact ? 7 : 11)
    }
}

private struct HomePlayCard: View {
    let compact: Bool
    let height: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                LinearGradient(
                    colors: [HomePalette.warmGold, HomePalette.gold, Color(red: 0.80, green: 0.43, blue: 0.05)],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                KannyArtworkImage("court-topdown-arena-v2", contentMode: .fill)
                    .opacity(0.14)
                    .overlay(Color.white.opacity(0.06))

                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: compact ? 4 : 10) {
                        Text("PLAY")
                            .font(.system(size: compact ? 31 : 55, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(HomePalette.black)
                            .tracking(compact ? -1.5 : -2.5)
                        Text("ゲームを始める")
                            .font(.system(size: compact ? 13 : 23, weight: .black, design: .rounded))
                            .foregroundStyle(HomePalette.black)
                        HStack(spacing: compact ? 4 : 7) {
                            Image(systemName: "scope")
                            Text("開始前チェック：カニーとボールマンを確認")
                                .lineLimit(1)
                                .minimumScaleFactor(0.55)
                        }
                        .font(.system(size: compact ? 7 : 12, weight: .black, design: .rounded))
                        .foregroundStyle(HomePalette.deepNavy)
                        .padding(.horizontal, compact ? 6 : 10)
                        .padding(.vertical, compact ? 4 : 7)
                        .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: compact ? 5 : 8, style: .continuous))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, compact ? 12 : 24)
                    .padding(.vertical, compact ? 8 : 18)

                    KannyArtworkImage("home-play-kanny-v1")
                        .scaledToFit()
                        .frame(width: compact ? 104 : 205, height: compact ? 132 : 270)
                        .offset(y: compact ? 17 : 29)
                        .padding(.trailing, compact ? 4 : 22)
                }

                HStack(spacing: compact ? 3 : 6) {
                    Image(systemName: "chevron.right")
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: compact ? 12 : 23, weight: .black))
                .foregroundStyle(HomePalette.black.opacity(0.75))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, compact ? 8 : 16)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous)
                .stroke(HomePalette.warmGold.opacity(0.92), lineWidth: 2)
        }
        .shadow(color: HomePalette.gold.opacity(0.28), radius: compact ? 8 : 16, y: 5)
        .accessibilityLabel("ゲームを始める")
        .accessibilityIdentifier("home.play")
    }
}

private struct HomeLearningTile: View {
    let japaneseTitle: String
    let englishTitle: String
    let detail: String
    let systemImage: String
    let colors: [Color]
    let compact: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)

                VStack(alignment: .leading, spacing: compact ? 2 : 6) {
                    Text(japaneseTitle)
                        .font(.system(size: compact ? 13 : 24, weight: .black, design: .rounded))
                        .foregroundStyle(HomePalette.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(englishTitle)
                        .font(.system(size: compact ? 7 : 12, weight: .black, design: .rounded))
                        .tracking(compact ? 0.3 : 0.7)
                        .foregroundStyle(HomePalette.text.opacity(0.95))
                    Text(detail)
                        .font(.system(size: compact ? 6 : 10, weight: .bold, design: .rounded))
                        .foregroundStyle(HomePalette.text.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(compact ? 7 : 14)

                Image(systemName: systemImage)
                    .font(.system(size: compact ? 23 : 48, weight: .black))
                    .foregroundStyle(.white.opacity(0.30))
                    .padding(compact ? 6 : 12)
            }
            .clipShape(RoundedRectangle(cornerRadius: compact ? 8 : 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 8 : 13, style: .continuous)
                    .stroke(.white.opacity(0.30), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(japaneseTitle)
    }
}

private struct HomeProgressBar: View {
    let compact: Bool
    let cardCount: Int
    let possession: Int
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: compact ? 0 : 6) {
            HomeSummaryMetric(symbol: "rectangle.stack.fill", label: "所持カード", value: "\(cardCount) 枚", accent: HomePalette.text, compact: compact)
            HomeSummaryMetric(symbol: "star.fill", label: "今週の発見", value: "8", accent: HomePalette.gold, compact: compact)
            HomeSummaryMetric(symbol: "trophy.fill", label: "ポゼッション", value: "\(possession) / 5", accent: HomePalette.warmGold, compact: compact)

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: compact ? 14 : 20, weight: .black))
                    .foregroundStyle(HomePalette.text)
                    .frame(width: compact ? 40 : 68)
                    .frame(maxHeight: .infinity)
                    .background(HomePalette.panelLift, in: RoundedRectangle(cornerRadius: compact ? 6 : 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: compact ? 6 : 10, style: .continuous)
                            .stroke(HomePalette.line, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("設定を開く")
        }
        .padding(compact ? 4 : 7)
        .homePanel(cornerRadius: compact ? 7 : 11)
    }
}

private struct HomeSummaryMetric: View {
    let symbol: String
    let label: String
    let value: String
    let accent: Color
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 4 : 8) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 11 : 18, weight: .black))
                .foregroundStyle(accent)
            VStack(alignment: .leading, spacing: compact ? 0 : 2) {
                Text(label)
                    .font(.system(size: compact ? 6 : 10, weight: .bold, design: .rounded))
                    .foregroundStyle(HomePalette.muted)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: compact ? 9 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(HomePalette.text)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, compact ? 4 : 9)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(HomePalette.line)
                .frame(width: 1)
                .padding(.vertical, compact ? 4 : 8)
        }
    }
}

private struct HomeBottomNavigation: View {
    let compact: Bool

    private let items: [(String, String)] = [
        ("ホーム", "house.fill"),
        ("デッキ", "rectangle.stack.fill"),
        ("ショップ", "cart.fill"),
        ("ランキング", "crown.fill"),
        ("プロフィール", "person.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(spacing: compact ? 1 : 4) {
                    Image(systemName: item.1)
                        .font(.system(size: compact ? 15 : 25, weight: .black))
                    Text(item.0)
                        .font(.system(size: compact ? 7 : 12, weight: .black, design: .rounded))
                        .lineLimit(1)
                }
                .foregroundStyle(index == 0 ? HomePalette.black : HomePalette.text.opacity(0.92))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if index == 0 {
                        RoundedRectangle(cornerRadius: compact ? 7 : 11, style: .continuous)
                            .fill(LinearGradient(colors: [HomePalette.warmGold, HomePalette.gold], startPoint: .top, endPoint: .bottom))
                            .padding(compact ? 3 : 5)
                    }
                }
            }
        }
        .padding(.horizontal, compact ? 3 : 6)
        .background(HomePalette.panel.opacity(0.97), in: RoundedRectangle(cornerRadius: compact ? 9 : 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 9 : 14, style: .continuous)
                .stroke(HomePalette.line, lineWidth: 1)
        }
    }
}

private extension View {
    func homePanel(cornerRadius: CGFloat) -> some View {
        background(HomePalette.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(HomePalette.line, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.30), radius: 8, y: 4)
    }
}
