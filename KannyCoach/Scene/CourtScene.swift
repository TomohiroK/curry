import SpriteKit
import SwiftUI
import UIKit

@MainActor
final class CourtScene: SKScene {
    private let courtLayer = SKNode()
    private let movementLayer = MovementPathRenderer()
    private let playerLayer = SKNode()
    private let overlayLayer = TacticalOverlayNode()
    private let ballNode = BallNode()
    private let madeThreeBallNode = BallNode()
    private let madeThreeEffectsLayer = SKNode()
    private let actionLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private var playerNodes: [String: PlayerNode] = [:]
    private var currentState = CourtSceneState.empty
    private var currentLabelExclusionZones: [CourtLabelExclusionZone] = []
    private var lastPlayedMadeThreeID: UUID?

    override init() {
        super.init(size: CGSize(width: 1_200, height: 760))
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.04, green: 0.18, blue: 0.25, alpha: 1)
    }

    required init?(coder aDecoder: NSCoder) {
        nil
    }

    override func didMove(to view: SKView) {
        buildLayersIfNeeded()
        drawCourt()
        apply(
            currentState,
            animated: false,
            reducedMotion: true,
            labelExclusionZones: currentLabelExclusionZones
        )
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard view != nil else { return }
        drawCourt()
        apply(
            currentState,
            animated: false,
            reducedMotion: true,
            labelExclusionZones: currentLabelExclusionZones
        )
    }

    func apply(
        _ state: CourtSceneState,
        animated: Bool = true,
        reducedMotion: Bool = false,
        labelExclusionZones: [CourtLabelExclusionZone] = []
    ) {
        currentState = state
        currentLabelExclusionZones = labelExclusionZones
        guard view != nil else { return }

        let visibleIDs = Set(state.players.map(\.id))
        let staleIDs = playerNodes.keys.filter { !visibleIDs.contains($0) }
        for identifier in staleIDs {
            playerNodes[identifier]?.removeFromParent()
            playerNodes.removeValue(forKey: identifier)
        }

        let labelLayout = state.playerLabelMode != .hidden
            ? CourtLabelLayoutResolver.resolve(
                players: state.players,
                sceneSize: size,
                exclusionZones: labelExclusionZones,
                labelMode: state.playerLabelMode
            )
            : CourtLabelLayoutResult(geometries: [:], issues: [])
#if DEBUG
        if !labelLayout.isValid {
            assertionFailure("No collision-free court label layout: \(labelLayout.issues)")
        }
#endif
        for player in state.players {
            let node: PlayerNode
            if let existing = playerNodes[player.id] {
                node = existing
            } else {
                node = PlayerNode(playerID: player.id)
                playerLayer.addChild(node)
                playerNodes[player.id] = node
            }

            let labelGeometry = labelLayout.geometries[player.id]
            node.apply(
                player,
                animated: animated,
                reducedMotion: reducedMotion,
                isSpotlightTarget: isSpotlightTarget(player, in: state.spotlightTarget),
                dimsForSpotlight: state.dimsNonSpotlightPlayers,
                labelMode: labelGeometry == nil ? .hidden : state.playerLabelMode,
                labelPlacement: labelGeometry?.placement ?? .below
            )
            node.zPosition = CourtLayout.depth(for: player.position)
            let depthScale = CourtLayout.playerScale(for: player.position)
            if animated && !reducedMotion {
                node.run(.scale(to: depthScale, duration: 0.28), withKey: "court-depth-scale")
            } else {
                node.setScale(depthScale)
            }
            let target = courtPoint(for: player.position)
            if animated && !reducedMotion {
                node.run(.move(to: target, duration: 0.28), withKey: "court-position")
            } else {
                node.position = target
            }
        }

        ballNode.apply(state.ball, animated: animated, reducedMotion: reducedMotion)
        let ballTarget = courtPoint(for: state.ball.position)
        if animated && !reducedMotion {
            ballNode.run(.move(to: ballTarget, duration: 0.20), withKey: "ball-position")
        } else {
            ballNode.position = ballTarget
        }

        movementLayer.render(paths: state.movementPaths, pointMapper: courtPoint(for:))
        overlayLayer.render(state: state, pointMapper: courtPoint(for:), courtSize: playableCourtSize)
        actionLabel.text = state.madeThreeAnimation == nil ? state.actionLabel : "3PT MADE!"
        actionLabel.isHidden = actionLabel.text == nil

        if let animation = state.madeThreeAnimation,
           animation.id != lastPlayedMadeThreeID {
            lastPlayedMadeThreeID = animation.id
            playMadeThreeAnimation(animation, reducedMotion: reducedMotion)
        }
    }

    private var playableCourtRect: CGRect {
        CourtSceneGeometry.playableCourtRect(in: size)
    }

    private var playableCourtSize: CGSize { playableCourtRect.size }

    private func courtPoint(for point: NormalizedCourtPoint) -> CGPoint {
        CourtSceneGeometry.point(for: point, in: size)
    }

    private func isSpotlightTarget(
        _ player: CourtPlayerPresentation,
        in target: CourtSpotlightTarget?
    ) -> Bool {
        switch target {
        case .kanny:
            player.isKanny
        case .ballHandler:
            player.isBallHandler
        case .both:
            player.isKanny || player.isBallHandler
        case nil:
            false
        }
    }

    private func buildLayersIfNeeded() {
        guard courtLayer.parent == nil else { return }
        courtLayer.zPosition = 1
        movementLayer.zPosition = 10
        playerLayer.zPosition = 20
        overlayLayer.zPosition = 30
        ballNode.zPosition = 40
        madeThreeBallNode.zPosition = 55
        madeThreeBallNode.name = "made-three-ball"
        madeThreeBallNode.isHidden = true
        madeThreeEffectsLayer.zPosition = 60

        addChild(courtLayer)
        addChild(movementLayer)
        addChild(playerLayer)
        addChild(overlayLayer)
        addChild(ballNode)
        addChild(madeThreeBallNode)
        addChild(madeThreeEffectsLayer)

        actionLabel.fontSize = 16
        actionLabel.fontColor = .white
        actionLabel.horizontalAlignmentMode = .center
        actionLabel.verticalAlignmentMode = .center
        actionLabel.zPosition = 50
        actionLabel.position = CGPoint(x: size.width * 0.5, y: size.height * 0.05)
        actionLabel.alpha = 0.96
        addChild(actionLabel)
    }

    private func drawCourt() {
        courtLayer.removeAllChildren()
        let court = playableCourtRect
        let texture = KannyArtwork.texture(named: "court-topdown-arena-v2")
            ?? KannyArtwork.texture(named: "court-topdown-warm-v1")
        guard let texture else {
            return
        }

        let textureSize = texture.size()
        let scale = max(
            court.width / max(textureSize.width, 1),
            court.height / max(textureSize.height, 1)
        )
        let imageNode = SKSpriteNode(texture: texture)
        imageNode.size = CGSize(width: textureSize.width * scale, height: textureSize.height * scale)
        imageNode.position = CGPoint(x: court.midX, y: court.midY)

        let cropNode = SKCropNode()
        let mask = SKShapeNode(rect: court, cornerRadius: 24)
        mask.fillColor = .white
        mask.strokeColor = .clear
        cropNode.maskNode = mask
        cropNode.addChild(imageNode)
        courtLayer.addChild(cropNode)

        let border = SKShapeNode(rect: court, cornerRadius: 24)
        border.fillColor = .clear
        border.strokeColor = UIColor.white.withAlphaComponent(0.32)
        border.lineWidth = 2
        courtLayer.addChild(border)

        actionLabel.position = CGPoint(x: size.width * 0.5, y: court.minY + 16)
    }

    private func playMadeThreeAnimation(
        _ animation: MadeThreeAnimation,
        reducedMotion: Bool
    ) {
        guard let shooter = playerNodes[animation.shooterID] else { return }

        let profile = MadeThreeProfile(variant: animation.variant)
        let rim = courtPoint(for: CourtLayout.displayPoint(from: CourtLayout.basketTarget))
        let direction: CGFloat = shooter.position.x < rim.x ? 1 : -1
        let start = CGPoint(
            x: shooter.position.x + direction * 12,
            y: shooter.position.y + 31
        )

        madeThreeBallNode.removeAllActions()
        madeThreeEffectsLayer.removeAllChildren()
        madeThreeBallNode.apply(
            CourtBallPresentation(
                position: NormalizedCourtPoint(x: 0.5, y: 0.5),
                state: .shooting
            ),
            animated: false,
            reducedMotion: true
        )
        madeThreeBallNode.position = start
        madeThreeBallNode.alpha = 1
        madeThreeBallNode.setScale(profile.ballScale)
        madeThreeBallNode.isHidden = false
        shooter.playMadeThreeRelease(animation.variant, reducedMotion: reducedMotion)

        guard !reducedMotion else {
            madeThreeBallNode.position = rim
            madeThreeBallNode.isHidden = true
            showMadeThreeEffect(at: rim, variant: animation.variant, reducedMotion: true)
            return
        }

        let midpoint = CGPoint(x: (start.x + rim.x) / 2, y: max(start.y, rim.y))
        let control = CGPoint(
            x: midpoint.x + direction * playableCourtRect.width * profile.lateralArcRatio,
            y: midpoint.y + playableCourtRect.height * profile.arcHeightRatio
        )
        let path = UIBezierPath()
        path.move(to: start)
        path.addQuadCurve(to: rim, controlPoint: control)

        let flight = SKAction.follow(path.cgPath, asOffset: false, orientToPath: false, duration: profile.flightDuration)
        let spin = SKAction.rotate(byAngle: .pi * 5, duration: profile.flightDuration)
        madeThreeBallNode.run(.group([flight, spin])) { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.madeThreeBallNode.isHidden = true
                self.showMadeThreeEffect(at: rim, variant: animation.variant, reducedMotion: false)
            }
        }
    }

    private func showMadeThreeEffect(
        at rim: CGPoint,
        variant: MadeThreeVariant,
        reducedMotion: Bool
    ) {
        let accent = UIColor(red: 1.0, green: 0.77, blue: 0.08, alpha: 1)
        let ring = SKShapeNode(ellipseOf: CGSize(width: 68, height: 26))
        ring.position = rim
        ring.strokeColor = accent
        ring.fillColor = accent.withAlphaComponent(0.20)
        ring.lineWidth = 3
        ring.alpha = reducedMotion ? 0.92 : 1
        madeThreeEffectsLayer.addChild(ring)

        let net = SKShapeNode(rectOf: CGSize(width: 39, height: 24), cornerRadius: 7)
        net.position = CGPoint(x: rim.x, y: rim.y - 13)
        net.fillColor = UIColor.white.withAlphaComponent(0.76)
        net.strokeColor = UIColor.white.withAlphaComponent(0.9)
        net.lineWidth = 1.5
        net.alpha = reducedMotion ? 0.86 : 1
        madeThreeEffectsLayer.addChild(net)

        let madeLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
        madeLabel.text = "3PT MADE!"
        madeLabel.fontSize = variant == .highArc ? 31 : 27
        madeLabel.fontColor = accent
        madeLabel.horizontalAlignmentMode = .center
        madeLabel.verticalAlignmentMode = .center
        madeLabel.position = CGPoint(x: rim.x, y: rim.y + 43)
        madeLabel.alpha = reducedMotion ? 1 : 0
        madeLabel.zPosition = 2
        madeThreeEffectsLayer.addChild(madeLabel)

        guard !reducedMotion else {
            let staticExit = SKAction.sequence([.wait(forDuration: 0.55), .removeFromParent()])
            ring.run(staticExit)
            net.run(staticExit)
            madeLabel.run(staticExit)
            return
        }

        ring.run(
            .sequence([
                .group([
                    .scale(to: variant == .highArc ? 2.1 : 1.72, duration: 0.32),
                    .fadeOut(withDuration: 0.32)
                ]),
                .removeFromParent()
            ])
        )
        net.run(
            .sequence([
                .group([
                    .scaleY(to: 1.56, duration: 0.12),
                    .rotate(byAngle: 0.08, duration: 0.12)
                ]),
                .group([
                    .scaleY(to: 0.82, duration: 0.18),
                    .rotate(byAngle: -0.16, duration: 0.18)
                ]),
                .fadeOut(withDuration: 0.18),
                .removeFromParent()
            ])
        )
        madeLabel.run(
            .sequence([
                .group([
                    .fadeIn(withDuration: 0.12),
                    .moveBy(x: 0, y: 17, duration: 0.34),
                    .scale(to: variant == .highArc ? 1.18 : 1.08, duration: 0.34)
                ]),
                .wait(forDuration: 0.32),
                .fadeOut(withDuration: 0.22),
                .removeFromParent()
            ])
        )

        let particleCount = variant == .highArc ? 10 : 7
        for index in 0..<particleCount {
            let particle = SKShapeNode(circleOfRadius: 3)
            particle.fillColor = index.isMultiple(of: 2) ? accent : .white
            particle.strokeColor = .clear
            particle.position = rim
            particle.zPosition = 1
            madeThreeEffectsLayer.addChild(particle)

            let angle = CGFloat(index) / CGFloat(particleCount) * .pi * 2
            let distance: CGFloat = variant == .highArc ? 48 : 36
            let destination = CGPoint(
                x: rim.x + cos(angle) * distance,
                y: rim.y + sin(angle) * distance
            )
            particle.run(
                .sequence([
                    .group([
                        .move(to: destination, duration: 0.34),
                        .fadeOut(withDuration: 0.34),
                        .scale(to: 0.45, duration: 0.34)
                    ]),
                    .removeFromParent()
                ])
            )
        }
    }
}

private struct MadeThreeProfile {
    let flightDuration: TimeInterval
    let arcHeightRatio: CGFloat
    let lateralArcRatio: CGFloat
    let ballScale: CGFloat

    init(variant: MadeThreeVariant) {
        switch variant {
        case .quickRelease:
            flightDuration = 0.48
            arcHeightRatio = 0.16
            lateralArcRatio = 0.015
            ballScale = 0.86
        case .sideStep:
            flightDuration = 0.62
            arcHeightRatio = 0.20
            lateralArcRatio = 0.075
            ballScale = 0.92
        case .highArc:
            flightDuration = 0.78
            arcHeightRatio = 0.31
            lateralArcRatio = 0.025
            ballScale = 1.0
        }
    }
}

struct CourtSceneView: View {
    let state: CourtSceneState
    let reducedMotion: Bool
    let labelExclusionZones: [CourtLabelExclusionZone]

    @State private var scene = CourtScene()

    init(
        state: CourtSceneState,
        reducedMotion: Bool = false,
        labelExclusionZones: [CourtLabelExclusionZone] = []
    ) {
        self.state = state
        self.reducedMotion = reducedMotion
        self.labelExclusionZones = labelExclusionZones
    }

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            .accessibilityLabel("戦術コート")
            .onAppear {
                scene.apply(
                    state,
                    animated: false,
                    reducedMotion: reducedMotion,
                    labelExclusionZones: labelExclusionZones
                )
            }
            .onChange(of: state) { _, newState in
                scene.apply(
                    newState,
                    animated: true,
                    reducedMotion: reducedMotion,
                    labelExclusionZones: labelExclusionZones
                )
            }
            .onChange(of: labelExclusionZones) { _, newZones in
                scene.apply(
                    state,
                    animated: false,
                    reducedMotion: reducedMotion,
                    labelExclusionZones: newZones
                )
            }
            .onChange(of: reducedMotion) { _, enabled in
                scene.apply(
                    state,
                    animated: false,
                    reducedMotion: enabled,
                    labelExclusionZones: labelExclusionZones
                )
            }
    }
}
