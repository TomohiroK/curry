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

    private let courtInsets = UIEdgeInsets(top: 24, left: 36, bottom: 20, right: 36)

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

            node.apply(player, animated: animated, reducedMotion: reducedMotion)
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
        let wood = SKShapeNode(rect: court, cornerRadius: 24)
        wood.fillColor = UIColor(red: 0.91, green: 0.68, blue: 0.41, alpha: 1)
        wood.strokeColor = UIColor(red: 0.99, green: 0.89, blue: 0.67, alpha: 1)
        wood.lineWidth = 3
        courtLayer.addChild(wood)

        let grain = SKShapeNode()
        let grainPath = UIBezierPath()
        let lineCount = 14
        for index in 1..<lineCount {
            let y = court.minY + court.height * CGFloat(index) / CGFloat(lineCount)
            grainPath.move(to: CGPoint(x: court.minX + 4, y: y))
            grainPath.addLine(to: CGPoint(x: court.maxX - 4, y: y + (index.isMultiple(of: 2) ? 2 : -2)))
        }
        grain.path = grainPath.cgPath
        grain.strokeColor = UIColor.white.withAlphaComponent(0.13)
        grain.lineWidth = 1
        courtLayer.addChild(grain)

        let lineColor = UIColor(red: 0.97, green: 0.95, blue: 0.86, alpha: 0.94)
        let basketX = court.midX
        let baselineY = court.maxY - court.height * 0.06
        let rimY = baselineY - court.height * 0.055
        let keyWidth = court.width * 0.25
        let keyHeight = court.height * 0.27

        let paint = SKShapeNode(rect: CGRect(x: basketX - keyWidth / 2, y: baselineY - keyHeight, width: keyWidth, height: keyHeight))
        paint.fillColor = UIColor(red: 0.95, green: 0.84, blue: 0.63, alpha: 0.35)
        paint.strokeColor = lineColor
        paint.lineWidth = 3
        courtLayer.addChild(paint)

        let freeThrowCircle = SKShapeNode(circleOfRadius: keyWidth / 2)
        freeThrowCircle.position = CGPoint(x: basketX, y: baselineY - keyHeight)
        freeThrowCircle.strokeColor = lineColor
        freeThrowCircle.lineWidth = 3
        freeThrowCircle.fillColor = .clear
        courtLayer.addChild(freeThrowCircle)

        let threePointPath = UIBezierPath()
        let arcCenter = CGPoint(x: basketX, y: rimY)
        let radius = min(court.width * 0.42, court.height * 0.64)
        let start = CGFloat.pi * 1.18
        let end = CGFloat.pi * 1.82
        threePointPath.addArc(withCenter: arcCenter, radius: radius, startAngle: start, endAngle: end, clockwise: false)
        let leftArcEnd = threePointPath.currentPoint
        threePointPath.addLine(to: CGPoint(x: court.minX + court.width * 0.04, y: baselineY))
        let threePoint = SKShapeNode(path: threePointPath.cgPath)
        threePoint.strokeColor = lineColor
        threePoint.lineWidth = 3
        courtLayer.addChild(threePoint)

        let rightPath = UIBezierPath()
        rightPath.move(to: CGPoint(x: court.maxX - court.width * 0.04, y: baselineY))
        rightPath.addLine(to: CGPoint(x: court.maxX - court.width * 0.04, y: leftArcEnd.y))
        let rightLine = SKShapeNode(path: rightPath.cgPath)
        rightLine.strokeColor = lineColor
        rightLine.lineWidth = 3
        courtLayer.addChild(rightLine)

        let backboard = SKShapeNode(rectOf: CGSize(width: court.width * 0.14, height: 5), cornerRadius: 2)
        backboard.position = CGPoint(x: basketX, y: baselineY - 8)
        backboard.fillColor = UIColor.white.withAlphaComponent(0.93)
        backboard.strokeColor = UIColor(red: 0.15, green: 0.24, blue: 0.28, alpha: 1)
        backboard.lineWidth = 1
        courtLayer.addChild(backboard)

        let rim = SKShapeNode(ellipseOf: CGSize(width: 26, height: 10))
        rim.position = CGPoint(x: basketX, y: rimY)
        rim.strokeColor = UIColor(red: 0.90, green: 0.26, blue: 0.11, alpha: 1)
        rim.lineWidth = 3
        rim.fillColor = .clear
        courtLayer.addChild(rim)

        let net = SKShapeNode()
        let netPath = UIBezierPath()
        netPath.move(to: CGPoint(x: basketX - 11, y: rimY - 4))
        netPath.addLine(to: CGPoint(x: basketX - 5, y: rimY - 23))
        netPath.addLine(to: CGPoint(x: basketX + 5, y: rimY - 23))
        netPath.addLine(to: CGPoint(x: basketX + 11, y: rimY - 4))
        net.path = netPath.cgPath
        net.strokeColor = UIColor.white.withAlphaComponent(0.80)
        net.lineWidth = 2
        courtLayer.addChild(net)

        let baseline = SKShapeNode()
        let baselinePath = UIBezierPath()
        baselinePath.move(to: CGPoint(x: court.minX, y: baselineY))
        baselinePath.addLine(to: CGPoint(x: court.maxX, y: baselineY))
        baseline.path = baselinePath.cgPath
        baseline.strokeColor = lineColor
        baseline.lineWidth = 3
        courtLayer.addChild(baseline)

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
