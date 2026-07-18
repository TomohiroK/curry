import SpriteKit
import UIKit

@MainActor
final class PlayerNode: SKNode {
    private let selectionNode = SKShapeNode(ellipseOf: CGSize(width: 58, height: 20))
    private let spriteNode = SKSpriteNode()
    private let nameNode = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let roleNode = SKLabelNode(fontNamed: "AvenirNext-Medium")
    private var displayedAssetName: String?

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
        let assetName = artworkName(for: presentation)
        if displayedAssetName != assetName {
            displayedAssetName = assetName
            spriteNode.texture = KannyArtwork.texture(named: assetName)
            resizeSprite(for: presentation)
        }

        let isFacingLeft = switch presentation.facing {
        case .left, .upperLeft, .lowerLeft: true
        case .up, .down, .right, .upperRight, .lowerRight: false
        }
        let targetXScale = isFacingLeft ? -1.0 : 1.0
        if animated && !reducedMotion {
            spriteNode.run(.scaleX(to: targetXScale, duration: 0.18), withKey: "facing")
        } else {
            spriteNode.xScale = targetXScale
        }

        nameNode.text = presentation.isKanny ? "KANNY" : presentation.displayName
        nameNode.fontColor = presentation.isKanny
            ? UIColor(red: 1.0, green: 0.91, blue: 0.56, alpha: 1)
            : .white
        nameNode.fontSize = presentation.isKanny ? 11 : 9

        nameNode.isHidden = true
        roleNode.isHidden = true
        selectionNode.isHidden = !presentation.isKanny
    }

    private func buildNode() {
        selectionNode.strokeColor = UIColor(red: 1.0, green: 0.74, blue: 0.07, alpha: 1)
        selectionNode.fillColor = UIColor(red: 1.0, green: 0.74, blue: 0.07, alpha: 0.16)
        selectionNode.lineWidth = 3
        selectionNode.zPosition = 1
        addChild(selectionNode)

        spriteNode.anchorPoint = CGPoint(x: 0.5, y: 0.12)
        spriteNode.zPosition = 2
        addChild(spriteNode)

        nameNode.horizontalAlignmentMode = .center
        nameNode.verticalAlignmentMode = .center
        nameNode.position = CGPoint(x: 0, y: -25)
        nameNode.zPosition = 4
        addChild(nameNode)

        roleNode.fontSize = 7
        roleNode.fontColor = UIColor.white.withAlphaComponent(0.82)
        roleNode.horizontalAlignmentMode = .center
        roleNode.verticalAlignmentMode = .center
        roleNode.position = CGPoint(x: 0, y: -42)
        roleNode.zPosition = 4
        addChild(roleNode)
    }

    private func resizeSprite(for presentation: CourtPlayerPresentation) {
        guard let texture = spriteNode.texture else { return }

        let sourceSize = texture.size()
        let aspectRatio = max(sourceSize.width / max(sourceSize.height, 1), 0.2)
        // The arena court is viewed from farther back, so smaller sprites keep every matchup legible.
        let targetHeight: CGFloat = presentation.isKanny ? 68 : presentation.team == .offense ? 56 : 52
        spriteNode.size = CGSize(width: targetHeight * aspectRatio, height: targetHeight)
    }

    private func artworkName(for presentation: CourtPlayerPresentation) -> String {
        if presentation.isKanny {
            return "kanny-court-player-v1"
        }

        switch presentation.team {
        case .offense:
            return presentation.isBallHandler
                ? "offense-court-player-v1"
                : "offense-court-receiver-v1"
        case .defense:
            return "defender-court-player-v1"
        }
    }
}
