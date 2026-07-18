import SpriteKit
import UIKit

@MainActor
final class PlayerNode: SKNode {
    private let shadowNode = SKShapeNode(ellipseOf: CGSize(width: 42, height: 13))
    private let bodyNode = SKShapeNode(rectOf: CGSize(width: 32, height: 36), cornerRadius: 11)
    private let headNode = SKShapeNode(circleOfRadius: 17)
    private let hairNode = SKShapeNode()
    private let nameNode = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let roleNode = SKLabelNode(fontNamed: "AvenirNext-Medium")
    private let ballMarkerNode = SKShapeNode(circleOfRadius: 4)
    private let facingNode = SKShapeNode()

    let playerID: String

    init(playerID: String) {
        self.playerID = playerID
        super.init()
        name = "player-\(playerID)"
        buildNode()
    }

    required init?(coder aDecoder: NSCoder) {
        nil
    }

    func apply(_ presentation: CourtPlayerPresentation, animated: Bool, reducedMotion: Bool) {
        nameNode.text = presentation.displayName
        roleNode.text = presentation.roleLabel
        roleNode.isHidden = presentation.roleLabel.isEmpty
        ballMarkerNode.isHidden = !presentation.isBallHandler

        let palette = palette(for: presentation)
        bodyNode.fillColor = palette.uniform
        bodyNode.strokeColor = palette.stroke
        headNode.fillColor = palette.skin
        hairNode.strokeColor = palette.hair
        hairNode.fillColor = palette.hair
        nameNode.fontColor = presentation.isKanny ? UIColor(red: 0.06, green: 0.25, blue: 0.41, alpha: 1) : .white
        nameNode.fontSize = presentation.isKanny ? 12 : 10
        nameNode.text = presentation.isKanny ? "KANNY" : presentation.displayName

        let rotation = rotation(for: presentation.facing)
        if animated && !reducedMotion {
            facingNode.run(.rotate(toAngle: rotation, duration: 0.18, shortestUnitArc: true))
        } else {
            facingNode.zRotation = rotation
        }
    }

    private func buildNode() {
        shadowNode.fillColor = UIColor.black.withAlphaComponent(0.15)
        shadowNode.strokeColor = .clear
        shadowNode.position = CGPoint(x: 0, y: -30)
        shadowNode.zPosition = 0
        addChild(shadowNode)

        bodyNode.lineWidth = 2
        bodyNode.position = CGPoint(x: 0, y: -8)
        bodyNode.zPosition = 2
        addChild(bodyNode)

        headNode.lineWidth = 2
        headNode.strokeColor = UIColor(red: 0.18, green: 0.12, blue: 0.08, alpha: 1)
        headNode.position = CGPoint(x: 0, y: 20)
        headNode.zPosition = 3
        addChild(headNode)

        let hairPath = UIBezierPath()
        hairPath.move(to: CGPoint(x: -14, y: 24))
        hairPath.addCurve(to: CGPoint(x: 14, y: 24), controlPoint1: CGPoint(x: -8, y: 40), controlPoint2: CGPoint(x: 8, y: 40))
        hairPath.addLine(to: CGPoint(x: 10, y: 28))
        hairPath.addCurve(to: CGPoint(x: -10, y: 28), controlPoint1: CGPoint(x: 5, y: 35), controlPoint2: CGPoint(x: -5, y: 35))
        hairPath.close()
        hairNode.path = hairPath.cgPath
        hairNode.lineWidth = 1
        hairNode.zPosition = 4
        addChild(hairNode)

        let legLeft = SKShapeNode(rectOf: CGSize(width: 9, height: 15), cornerRadius: 4)
        legLeft.fillColor = UIColor(red: 0.09, green: 0.18, blue: 0.25, alpha: 1)
        legLeft.strokeColor = .clear
        legLeft.position = CGPoint(x: -8, y: -30)
        legLeft.zPosition = 1
        addChild(legLeft)

        let legRight = SKShapeNode(rectOf: CGSize(width: 9, height: 15), cornerRadius: 4)
        legRight.fillColor = UIColor(red: 0.09, green: 0.18, blue: 0.25, alpha: 1)
        legRight.strokeColor = .clear
        legRight.position = CGPoint(x: 8, y: -30)
        legRight.zPosition = 1
        addChild(legRight)

        ballMarkerNode.fillColor = UIColor(red: 0.95, green: 0.45, blue: 0.12, alpha: 1)
        ballMarkerNode.strokeColor = .white
        ballMarkerNode.lineWidth = 1.5
        ballMarkerNode.position = CGPoint(x: 20, y: -4)
        ballMarkerNode.zPosition = 5
        addChild(ballMarkerNode)

        let arrow = UIBezierPath()
        arrow.move(to: CGPoint(x: 0, y: 40))
        arrow.addLine(to: CGPoint(x: -5, y: 31))
        arrow.addLine(to: CGPoint(x: 5, y: 31))
        arrow.close()
        facingNode.path = arrow.cgPath
        facingNode.fillColor = UIColor.white.withAlphaComponent(0.82)
        facingNode.strokeColor = .clear
        facingNode.position = CGPoint(x: 0, y: 0)
        facingNode.zPosition = 6
        addChild(facingNode)

        nameNode.horizontalAlignmentMode = .center
        nameNode.verticalAlignmentMode = .center
        nameNode.position = CGPoint(x: 0, y: -51)
        nameNode.zPosition = 7
        addChild(nameNode)

        roleNode.fontSize = 8
        roleNode.fontColor = UIColor.white.withAlphaComponent(0.92)
        roleNode.horizontalAlignmentMode = .center
        roleNode.verticalAlignmentMode = .center
        roleNode.position = CGPoint(x: 0, y: -63)
        roleNode.zPosition = 7
        addChild(roleNode)
    }

    private func rotation(for facing: CourtFacingDirection) -> CGFloat {
        switch facing {
        case .up: 0
        case .upperRight: -.pi / 4
        case .right: -.pi / 2
        case .lowerRight: -.pi * 3 / 4
        case .down: .pi
        case .lowerLeft: .pi * 3 / 4
        case .left: .pi / 2
        case .upperLeft: .pi / 4
        }
    }

    private func palette(for presentation: CourtPlayerPresentation) -> (uniform: UIColor, stroke: UIColor, skin: UIColor, hair: UIColor) {
        if presentation.isKanny {
            return (
                UIColor(red: 0.96, green: 0.97, blue: 0.93, alpha: 1),
                UIColor(red: 0.05, green: 0.34, blue: 0.46, alpha: 1),
                UIColor(red: 0.76, green: 0.49, blue: 0.31, alpha: 1),
                UIColor(red: 0.18, green: 0.10, blue: 0.05, alpha: 1)
            )
        }

        switch presentation.team {
        case .offense:
            return (
                UIColor(red: 0.11, green: 0.53, blue: 0.63, alpha: 1),
                UIColor(red: 0.03, green: 0.25, blue: 0.34, alpha: 1),
                UIColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1),
                UIColor(red: 0.12, green: 0.08, blue: 0.04, alpha: 1)
            )
        case .defense:
            return (
                UIColor(red: 0.89, green: 0.30, blue: 0.24, alpha: 1),
                UIColor(red: 0.45, green: 0.10, blue: 0.08, alpha: 1),
                UIColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1),
                UIColor(red: 0.11, green: 0.07, blue: 0.04, alpha: 1)
            )
        }
    }
}
