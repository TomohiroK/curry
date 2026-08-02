import SpriteKit
import UIKit

@MainActor
final class PlayerNode: SKNode {
    private let selectionNode = SKShapeNode(ellipseOf: CGSize(width: 58, height: 20))
    private let spotlightGlowNode = SKShapeNode(ellipseOf: CGSize(width: 116, height: 54))
    private let spotlightRingNode = SKShapeNode(ellipseOf: CGSize(width: 88, height: 38))
    private let spotlightBadgeNode = SKShapeNode(rectOf: CGSize(width: 94, height: 24), cornerRadius: 12)
    private let spotlightLabelNode = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let releaseFlashNode = SKShapeNode(circleOfRadius: 24)
    private let spriteNode = SKSpriteNode()
    private let labelConnectorNode = SKShapeNode()
    private let labelConnectorEndpointNode = SKShapeNode(circleOfRadius: 2.5)
    private let namePlateNode = SKShapeNode()
    private let rolePlateNode = SKShapeNode()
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

    func apply(
        _ presentation: CourtPlayerPresentation,
        animated: Bool,
        reducedMotion: Bool,
        isSpotlightTarget: Bool = false,
        dimsForSpotlight: Bool = false,
        labelMode: CourtPlayerLabelMode = .hidden,
        labelPlacement: CourtPlayerLabelPlacement = .below
    ) {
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

        let showsIdentityLabels = labelMode != .hidden
        let showsDetailedLabels = labelMode == .detailed
        let labelAccent = labelAccent(for: presentation)
        let labelPositions = CourtLabelLayout.positions(for: labelPlacement)
        nameNode.text = courtLabelName(for: presentation)
        nameNode.fontColor = labelAccent
        nameNode.fontSize = presentation.isKanny || presentation.isBallHandler ? 15 : 12
        roleNode.text = presentation.roleLabel
        roleNode.fontColor = UIColor.white.withAlphaComponent(0.96)
        roleNode.fontSize = presentation.isKanny || presentation.isBallHandler ? 11 : 9
        nameNode.position = labelPositions.name
        roleNode.position = labelPositions.role

        nameNode.isHidden = !showsIdentityLabels
        roleNode.isHidden = !showsDetailedLabels
        namePlateNode.isHidden = !showsIdentityLabels
        rolePlateNode.isHidden = !showsDetailedLabels
        if showsIdentityLabels {
            let metrics = CourtLabelLayout.plateMetrics(for: presentation)
            configureLabelPlate(
                namePlateNode,
                at: nameNode.position,
                accent: labelAccent,
                size: metrics.nameSize
            )
        }
        if showsDetailedLabels {
            let metrics = CourtLabelLayout.plateMetrics(for: presentation)
            configureLabelPlate(
                rolePlateNode,
                at: roleNode.position,
                accent: labelAccent,
                size: metrics.roleSize
            )
        }
        configureLabelConnector(
            presentation: presentation,
            placement: labelPlacement,
            accent: labelAccent,
            isVisible: showsIdentityLabels && labelPlacement.isDetached
        )
        selectionNode.isHidden = !presentation.isKanny || (dimsForSpotlight && !isSpotlightTarget)
        configureSpotlight(
            for: presentation,
            isSpotlightTarget: isSpotlightTarget,
            dimsForSpotlight: dimsForSpotlight,
            reducedMotion: reducedMotion,
            showsBadge: !showsIdentityLabels
        )
    }

    func playMadeThreeRelease(_ variant: MadeThreeVariant, reducedMotion: Bool) {
        spriteNode.removeAction(forKey: "made-three-release")
        releaseFlashNode.removeAllActions()
        spriteNode.position = .zero

        guard !reducedMotion else {
            releaseFlashNode.isHidden = true
            return
        }

        let originalXScale = spriteNode.xScale
        let originalYScale = spriteNode.yScale
        let facingDirection: CGFloat = originalXScale < 0 ? -1 : 1

        let preparation: SKAction
        let release: SKAction
        let recovery: SKAction

        switch variant {
        case .quickRelease:
            preparation = .group([
                .moveBy(x: 0, y: -3, duration: 0.08),
                .scaleY(to: originalYScale * 0.94, duration: 0.08)
            ])
            release = .group([
                .moveBy(x: facingDirection * 3, y: 13, duration: 0.16),
                .scaleY(to: originalYScale * 1.07, duration: 0.16)
            ])
            recovery = .group([
                .moveBy(x: facingDirection * -3, y: -10, duration: 0.18),
                .scaleY(to: originalYScale, duration: 0.18)
            ])
        case .sideStep:
            preparation = .group([
                .moveBy(x: facingDirection * 8, y: -2, duration: 0.13),
                .scaleY(to: originalYScale * 0.94, duration: 0.13)
            ])
            release = .group([
                .moveBy(x: facingDirection * 5, y: 15, duration: 0.18),
                .scaleY(to: originalYScale * 1.08, duration: 0.18)
            ])
            recovery = .group([
                .moveBy(x: facingDirection * -13, y: -13, duration: 0.20),
                .scaleY(to: originalYScale, duration: 0.20)
            ])
        case .highArc:
            preparation = .group([
                .moveBy(x: 0, y: -7, duration: 0.13),
                .scaleY(to: originalYScale * 0.88, duration: 0.13)
            ])
            release = .group([
                .moveBy(x: facingDirection * 4, y: 22, duration: 0.22),
                .scaleY(to: originalYScale * 1.13, duration: 0.22)
            ])
            recovery = .group([
                .moveBy(x: facingDirection * -4, y: -15, duration: 0.24),
                .scaleY(to: originalYScale, duration: 0.24)
            ])
        }

        let flash = SKAction.run { [weak self] in
            self?.playReleaseFlash()
        }
        let reset = SKAction.run { [weak self] in
            guard let self else { return }
            self.spriteNode.position = .zero
            self.spriteNode.xScale = originalXScale
            self.spriteNode.yScale = originalYScale
        }
        spriteNode.run(.sequence([preparation, flash, release, recovery, reset]), withKey: "made-three-release")
    }

    private func buildNode() {
        selectionNode.strokeColor = UIColor(red: 1.0, green: 0.74, blue: 0.07, alpha: 1)
        selectionNode.fillColor = UIColor(red: 1.0, green: 0.74, blue: 0.07, alpha: 0.16)
        selectionNode.lineWidth = 3
        selectionNode.zPosition = 1
        addChild(selectionNode)

        spotlightGlowNode.strokeColor = .clear
        spotlightGlowNode.zPosition = 0
        spotlightGlowNode.isHidden = true
        addChild(spotlightGlowNode)

        spotlightRingNode.lineWidth = 4
        spotlightRingNode.zPosition = 1.5
        spotlightRingNode.isHidden = true
        addChild(spotlightRingNode)

        spotlightBadgeNode.fillColor = UIColor.black.withAlphaComponent(0.80)
        spotlightBadgeNode.lineWidth = 1.5
        spotlightBadgeNode.position = CGPoint(x: 0, y: 47)
        spotlightBadgeNode.zPosition = 4.5
        spotlightBadgeNode.isHidden = true
        addChild(spotlightBadgeNode)

        spotlightLabelNode.fontSize = 12
        spotlightLabelNode.horizontalAlignmentMode = .center
        spotlightLabelNode.verticalAlignmentMode = .center
        spotlightLabelNode.position = CGPoint(x: 0, y: 47)
        spotlightLabelNode.zPosition = 5
        spotlightLabelNode.isHidden = true
        addChild(spotlightLabelNode)

        releaseFlashNode.fillColor = UIColor(red: 1.0, green: 0.78, blue: 0.10, alpha: 0.72)
        releaseFlashNode.strokeColor = UIColor.white.withAlphaComponent(0.92)
        releaseFlashNode.lineWidth = 2
        releaseFlashNode.position = CGPoint(x: 0, y: 27)
        releaseFlashNode.zPosition = 1.8
        releaseFlashNode.isHidden = true
        addChild(releaseFlashNode)

        spriteNode.anchorPoint = CGPoint(x: 0.5, y: 0.12)
        spriteNode.zPosition = 2
        addChild(spriteNode)

        labelConnectorNode.lineWidth = 1.25
        labelConnectorNode.zPosition = 3.1
        labelConnectorNode.isHidden = true
        addChild(labelConnectorNode)

        labelConnectorEndpointNode.zPosition = 3.2
        labelConnectorEndpointNode.isHidden = true
        addChild(labelConnectorEndpointNode)

        namePlateNode.zPosition = 3.5
        addChild(namePlateNode)

        rolePlateNode.zPosition = 3.5
        addChild(rolePlateNode)

        nameNode.horizontalAlignmentMode = .center
        nameNode.verticalAlignmentMode = .center
        nameNode.position = CGPoint(x: 0, y: CourtLabelLayout.offenseNameY)
        nameNode.zPosition = 4
        addChild(nameNode)

        roleNode.fontSize = 7
        roleNode.fontColor = UIColor.white.withAlphaComponent(0.82)
        roleNode.horizontalAlignmentMode = .center
        roleNode.verticalAlignmentMode = .center
        roleNode.position = CGPoint(x: 0, y: CourtLabelLayout.offenseRoleY)
        roleNode.zPosition = 4
        addChild(roleNode)
    }

    private func playReleaseFlash() {
        releaseFlashNode.isHidden = false
        releaseFlashNode.alpha = 0.92
        releaseFlashNode.setScale(0.42)
        releaseFlashNode.run(
            .sequence([
                .group([
                    .scale(to: 1.28, duration: 0.16),
                    .fadeAlpha(to: 0.24, duration: 0.16)
                ]),
                .fadeOut(withDuration: 0.12),
                .run { [weak releaseFlashNode] in
                    releaseFlashNode?.isHidden = true
                }
            ]),
            withKey: "made-three-release-flash"
        )
    }

    private func configureLabelPlate(
        _ plate: SKShapeNode,
        at position: CGPoint,
        accent: UIColor,
        size: CGSize
    ) {
        let rect = CGRect(
            x: -size.width / 2,
            y: -size.height / 2,
            width: size.width,
            height: size.height
        )

        plate.path = UIBezierPath(roundedRect: rect, cornerRadius: size.height / 2).cgPath
        plate.position = position
        plate.fillColor = UIColor.black.withAlphaComponent(0.80)
        plate.strokeColor = accent.withAlphaComponent(0.86)
        plate.lineWidth = 1.25
    }

    private func configureLabelConnector(
        presentation: CourtPlayerPresentation,
        placement: CourtPlayerLabelPlacement,
        accent: UIColor,
        isVisible: Bool
    ) {
        guard isVisible,
              let connector = CourtLabelLayout.detachedConnector(
                for: presentation,
                placement: placement,
                at: .zero,
                scale: 1
              ) else {
            labelConnectorNode.isHidden = true
            labelConnectorEndpointNode.isHidden = true
            return
        }

        let path = CGMutablePath()
        path.move(to: connector.start)
        path.addLine(to: connector.end)
        labelConnectorNode.path = path
        labelConnectorNode.strokeColor = accent.withAlphaComponent(0.76)
        labelConnectorNode.isHidden = false

        labelConnectorEndpointNode.fillColor = accent
        labelConnectorEndpointNode.strokeColor = UIColor.black.withAlphaComponent(0.64)
        labelConnectorEndpointNode.lineWidth = 1
        labelConnectorEndpointNode.position = connector.end
        labelConnectorEndpointNode.isHidden = false
    }

    private func resizeSprite(for presentation: CourtPlayerPresentation) {
        spriteNode.size = CourtPlayerRenderMetrics.spriteSize(for: presentation)
    }

    private func configureSpotlight(
        for presentation: CourtPlayerPresentation,
        isSpotlightTarget: Bool,
        dimsForSpotlight: Bool,
        reducedMotion: Bool,
        showsBadge: Bool
    ) {
        let accent = presentation.isKanny
            ? UIColor(red: 1.0, green: 0.76, blue: 0.08, alpha: 1)
            : UIColor(red: 0.08, green: 0.62, blue: 1.0, alpha: 1)

        let targetAlpha: CGFloat = dimsForSpotlight && !isSpotlightTarget ? 0.28 : 1
        if reducedMotion {
            alpha = targetAlpha
        } else {
            run(.fadeAlpha(to: targetAlpha, duration: 0.16), withKey: "spotlight-dim")
        }

        spotlightGlowNode.isHidden = !isSpotlightTarget
        spotlightRingNode.isHidden = !isSpotlightTarget
        spotlightBadgeNode.isHidden = !isSpotlightTarget || !showsBadge
        spotlightLabelNode.isHidden = !isSpotlightTarget || !showsBadge

        guard isSpotlightTarget else {
            spotlightGlowNode.removeAction(forKey: "spotlight-pulse")
            spotlightRingNode.removeAction(forKey: "spotlight-pulse")
            return
        }

        spotlightGlowNode.fillColor = accent.withAlphaComponent(0.34)
        spotlightRingNode.strokeColor = accent
        spotlightRingNode.fillColor = accent.withAlphaComponent(0.08)
        spotlightBadgeNode.strokeColor = accent
        spotlightLabelNode.text = presentation.isKanny ? "カニー" : "ボールマン"
        spotlightLabelNode.fontColor = accent

        guard !reducedMotion else { return }
        let pulse = SKAction.sequence([
            .group([
                .scale(to: 1.15, duration: 0.52),
                .fadeAlpha(to: 0.72, duration: 0.52)
            ]),
            .group([
                .scale(to: 0.90, duration: 0.52),
                .fadeAlpha(to: 1, duration: 0.52)
            ])
        ])
        spotlightGlowNode.run(.repeatForever(pulse), withKey: "spotlight-pulse")
        spotlightRingNode.run(.repeatForever(pulse), withKey: "spotlight-pulse")
    }

    private func courtLabelName(for presentation: CourtPlayerPresentation) -> String {
        if presentation.isKanny {
            return "カニー"
        }
        if presentation.isBallHandler {
            return "ボールマン"
        }
        return presentation.displayName
    }

    private func labelAccent(for presentation: CourtPlayerPresentation) -> UIColor {
        if presentation.isKanny {
            return UIColor(red: 1.0, green: 0.76, blue: 0.08, alpha: 1)
        }
        if presentation.isBallHandler {
            return UIColor(red: 0.08, green: 0.62, blue: 1.0, alpha: 1)
        }
        if presentation.team == .defense {
            return UIColor(red: 1.0, green: 0.32, blue: 0.28, alpha: 1)
        }
        return UIColor.white.withAlphaComponent(0.92)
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
