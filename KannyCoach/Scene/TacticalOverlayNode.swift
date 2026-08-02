import SpriteKit
import UIKit

@MainActor
final class TacticalOverlayNode: SKNode {
    private var overlayNodes: [SKNode] = []

    func render(
        state: CourtSceneState,
        pointMapper: (NormalizedCourtPoint) -> CGPoint,
        courtSize: CGSize
    ) {
        overlayNodes.forEach { $0.removeFromParent() }
        overlayNodes.removeAll()

        let options = state.overlayOptions
        if options.showsProtectedSpace {
            let protected = SKShapeNode(ellipseOf: CGSize(width: courtSize.width * 0.22, height: courtSize.height * 0.14))
            protected.fillColor = UIColor(red: 0.90, green: 0.30, blue: 0.24, alpha: 0.13)
            protected.strokeColor = UIColor(red: 0.90, green: 0.30, blue: 0.24, alpha: 0.58)
            protected.lineWidth = 2
            // The court texture has insets inside the scene, so overlays must
            // use the same mapper as players instead of a raw court-size origin.
            protected.position = pointMapper(.init(x: 0.50, y: 0.62))
            addOverlay(protected)
        }

        if options.showsPassingLanes, let handler = state.players.first(where: \.isBallHandler) {
            let start = pointMapper(handler.position)
            for teammate in state.players where teammate.team == .offense && teammate.id != handler.id {
                let end = pointMapper(teammate.position)
                let lane = SKShapeNode()
                let path = UIBezierPath()
                path.move(to: start)
                path.addLine(to: end)
                lane.path = path.cgPath
                lane.strokeColor = UIColor(red: 0.96, green: 0.72, blue: 0.14, alpha: 0.70)
                lane.lineWidth = 2
                lane.alpha = 0.85
                addOverlay(lane)
            }
        }

        if options.showsScreenLocations {
            for player in state.players where player.roleLabel.contains("スクリーン") {
                let ring = SKShapeNode(circleOfRadius: 26)
                ring.strokeColor = UIColor(red: 0.05, green: 0.54, blue: 0.62, alpha: 0.88)
                ring.lineWidth = 2
                ring.fillColor = .clear
                ring.position = pointMapper(player.position)
                addOverlay(ring)
            }
        }

        if options.showsDefenderOrientation {
            for player in state.players where player.team == .defense {
                let arrow = orientationArrow(for: player.facing)
                arrow.position = pointMapper(player.position)
                addOverlay(arrow)
            }
        }
    }

    private func addOverlay(_ node: SKNode) {
        node.zPosition = 18
        addChild(node)
        overlayNodes.append(node)
    }

    private func orientationArrow(for facing: CourtFacingDirection) -> SKShapeNode {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: 17))
        path.addLine(to: CGPoint(x: -5, y: 7))
        path.addLine(to: CGPoint(x: 5, y: 7))
        path.close()

        let arrow = SKShapeNode(path: path.cgPath)
        arrow.fillColor = UIColor(red: 0.89, green: 0.28, blue: 0.24, alpha: 0.94)
        arrow.strokeColor = .white
        arrow.lineWidth = 1

        switch facing {
        case .up: arrow.zRotation = 0
        case .upperRight: arrow.zRotation = -.pi / 4
        case .right: arrow.zRotation = -.pi / 2
        case .lowerRight: arrow.zRotation = -.pi * 3 / 4
        case .down: arrow.zRotation = .pi
        case .lowerLeft: arrow.zRotation = .pi * 3 / 4
        case .left: arrow.zRotation = .pi / 2
        case .upperLeft: arrow.zRotation = .pi / 4
        }
        return arrow
    }
}
