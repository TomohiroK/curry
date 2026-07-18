import SpriteKit
import UIKit

@MainActor
final class MovementPathRenderer: SKNode {
    private var pathNodes: [String: SKNode] = [:]

    func render(paths: [CourtMovementPathPresentation], pointMapper: (NormalizedCourtPoint) -> CGPoint) {
        pathNodes.values.forEach { $0.removeFromParent() }
        pathNodes.removeAll()

        for path in paths where path.points.count > 1 {
            let node = pathNode(for: path, pointMapper: pointMapper)
            node.name = "movement-path-\(path.id)"
            addChild(node)
            pathNodes[path.id] = node
        }
    }

    private func pathNode(
        for path: CourtMovementPathPresentation,
        pointMapper: (NormalizedCourtPoint) -> CGPoint
    ) -> SKNode {
        let container = SKNode()
        let bezier = UIBezierPath()
        bezier.move(to: pointMapper(path.points[0]))
        for point in path.points.dropFirst() {
            bezier.addLine(to: pointMapper(point))
        }

        let color = path.isDefensive
            ? UIColor(red: 0.89, green: 0.28, blue: 0.24, alpha: 0.86)
            : UIColor(red: 0.04, green: 0.54, blue: 0.62, alpha: 0.90)
        let line = SKShapeNode(path: bezier.cgPath)
        line.strokeColor = color
        line.lineWidth = 3
        line.lineCap = .round
        line.alpha = 0.92
        container.addChild(line)

        guard let last = path.points.last, let previous = path.points.dropLast().last else { return container }
        let end = pointMapper(last)
        let beforeEnd = pointMapper(previous)
        let angle = atan2(end.y - beforeEnd.y, end.x - beforeEnd.x)
        let arrowPath = UIBezierPath()
        arrowPath.move(to: CGPoint(x: 0, y: 0))
        arrowPath.addLine(to: CGPoint(x: -11, y: 5))
        arrowPath.addLine(to: CGPoint(x: -11, y: -5))
        arrowPath.close()
        let arrow = SKShapeNode(path: arrowPath.cgPath)
        arrow.fillColor = color
        arrow.strokeColor = .clear
        arrow.position = end
        arrow.zRotation = angle
        container.addChild(arrow)

        return container
    }
}
