import SpriteKit
import UIKit

@MainActor
final class BallNode: SKNode {
    private let ball = SKShapeNode(circleOfRadius: 10)
    private let seamHorizontal = SKShapeNode()
    private let seamVertical = SKShapeNode()

    override init() {
        super.init()
        name = "ball"
        buildNode()
    }

    required init?(coder aDecoder: NSCoder) {
        nil
    }

    func apply(_ presentation: CourtBallPresentation, animated: Bool, reducedMotion: Bool) {
        isHidden = presentation.state == .attached || presentation.state == .dribbling
        let targetScale: CGFloat = presentation.state == .shooting ? 0.82 : 1
        if animated && !reducedMotion {
            run(.group([
                .scale(to: targetScale, duration: 0.18),
                .rotate(byAngle: .pi / 2, duration: 0.18)
            ]))
        } else {
            setScale(targetScale)
        }

        switch presentation.state {
        case .dribbling:
            ball.run(.repeatForever(.sequence([.moveBy(x: 0, y: -5, duration: 0.22), .moveBy(x: 0, y: 5, duration: 0.22)])), withKey: "dribble")
        default:
            removeAction(forKey: "dribble")
        }
    }

    private func buildNode() {
        ball.fillColor = UIColor(red: 0.95, green: 0.43, blue: 0.10, alpha: 1)
        ball.strokeColor = UIColor(red: 0.24, green: 0.09, blue: 0.03, alpha: 1)
        ball.lineWidth = 1.5
        ball.zPosition = 2
        addChild(ball)

        let horizontal = UIBezierPath()
        horizontal.move(to: CGPoint(x: -9, y: 0))
        horizontal.addQuadCurve(to: CGPoint(x: 9, y: 0), controlPoint: CGPoint(x: 0, y: 4))
        seamHorizontal.path = horizontal.cgPath
        seamHorizontal.strokeColor = UIColor(red: 0.25, green: 0.10, blue: 0.03, alpha: 1)
        seamHorizontal.lineWidth = 1
        seamHorizontal.zPosition = 3
        addChild(seamHorizontal)

        let vertical = UIBezierPath()
        vertical.move(to: CGPoint(x: 0, y: -9))
        vertical.addQuadCurve(to: CGPoint(x: 0, y: 9), controlPoint: CGPoint(x: 4, y: 0))
        seamVertical.path = vertical.cgPath
        seamVertical.strokeColor = UIColor(red: 0.25, green: 0.10, blue: 0.03, alpha: 1)
        seamVertical.lineWidth = 1
        seamVertical.zPosition = 3
        addChild(seamVertical)
    }
}
