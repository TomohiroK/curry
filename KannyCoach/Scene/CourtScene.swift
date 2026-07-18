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
    private let actionLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private var playerNodes: [String: PlayerNode] = [:]
    private var currentState = CourtSceneState.preview

    private let courtInsets = UIEdgeInsets(top: 28, left: 36, bottom: 42, right: 36)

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
        apply(currentState, animated: false, reducedMotion: true)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard view != nil else { return }
        drawCourt()
        apply(currentState, animated: false, reducedMotion: true)
    }

    func apply(_ state: CourtSceneState, animated: Bool = true, reducedMotion: Bool = false) {
        currentState = state
        guard view != nil else { return }

        let visibleIDs = Set(state.players.map(\.id))
        let staleIDs = playerNodes.keys.filter { !visibleIDs.contains($0) }
        for identifier in staleIDs {
            playerNodes[identifier]?.removeFromParent()
            playerNodes.removeValue(forKey: identifier)
        }

        for player in state.players {
            let node: PlayerNode
            if let existing = playerNodes[player.id] {
                node = existing
            } else {
                node = PlayerNode(playerID: player.id)
                playerLayer.addChild(node)
                playerNodes[player.id] = node
            }

            node.apply(
                player,
                animated: animated,
                reducedMotion: reducedMotion,
                isSpotlightTarget: isSpotlightTarget(player, in: state.spotlightTarget),
                dimsForSpotlight: state.spotlightTarget != nil
            )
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
        actionLabel.text = state.actionLabel
        actionLabel.isHidden = state.actionLabel == nil
    }

    private var playableCourtRect: CGRect {
        CGRect(
            x: courtInsets.left,
            y: courtInsets.bottom,
            width: max(size.width - courtInsets.left - courtInsets.right, 1),
            height: max(size.height - courtInsets.top - courtInsets.bottom, 1)
        )
    }

    private var playableCourtSize: CGSize { playableCourtRect.size }

    private func courtPoint(for point: NormalizedCourtPoint) -> CGPoint {
        let court = playableCourtRect
        return CGPoint(
            x: court.minX + court.width * point.x,
            y: court.minY + court.height * point.y
        )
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

        addChild(courtLayer)
        addChild(movementLayer)
        addChild(playerLayer)
        addChild(overlayLayer)
        addChild(ballNode)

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
}

struct CourtSceneView: View {
    let state: CourtSceneState
    let reducedMotion: Bool

    @State private var scene = CourtScene()

    init(state: CourtSceneState, reducedMotion: Bool = false) {
        self.state = state
        self.reducedMotion = reducedMotion
    }

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            .accessibilityLabel("戦術コート")
            .onAppear {
                scene.apply(state, animated: false, reducedMotion: reducedMotion)
            }
            .onChange(of: state) { _, newState in
                scene.apply(newState, animated: true, reducedMotion: reducedMotion)
            }
            .onChange(of: reducedMotion) { _, enabled in
                scene.apply(state, animated: false, reducedMotion: enabled)
            }
    }
}
