import Foundation

enum ContentValidationIssue: Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case unsupportedEngineVersion(contentID: String, engineVersion: String)
    case checksumMismatch
    case duplicateID(category: String, id: String)
    case missingReference(source: String, target: String)
    case invalidChoiceSetSituation(situationID: String, choiceSetSituationID: String)
    case invalidChoiceCount(situationID: String, count: Int)
    case duplicateChoice(situationID: String, cardID: String)
    case illegalChoice(situationID: String, cardID: String)
    case ruleDoesNotMatchChoice(situationID: String, cardID: String)
    case missingRank(situationID: String, rank: Int)
    case invalidRank(situationID: String, rank: Int)
    case invalidStars(situationID: String, stars: Int)
    case missingDifficultyPattern(situationID: String, difficulty: Difficulty)
    case missingDefenseStageStarts(difficulty: Difficulty)
    case invalidDefenseStageStart(id: String, difficulty: Difficulty)
    case incompatiblePattern(situationID: String, patternID: String)
    case invalidPatternVariant(patternID: String)
    case invalidResult(source: String)
    case invalidDuration(source: String)
    case invalidInitialShotClock(situationID: String)
    case inconsistentSituationKannySpot(situationID: String, expected: TacticalSpot, actual: TacticalSpot)
    case invalidSituationBallHandler(situationID: String, role: PlayerRole)
    case inconsistentSituationAvailableRoles(situationID: String)
    case nonterminalTransitionCycle([String])
    case invalidCourtLayout(source: String, issue: DefensiveCourtLayoutIssue)
    case incompatibleTransitionPattern(source: String, patternID: String, nextSituationID: String)
}

struct ContentValidationError: Error, Equatable, Sendable {
    let issues: [ContentValidationIssue]
}

struct ContentValidator: Sendable {
    static let supportedSchemaVersion = 2

    let engineVersion: SemanticVersion

    init(engineVersion: SemanticVersion = ScenarioContent.currentEngineVersion) {
        self.engineVersion = engineVersion
    }

    func validate(_ content: ScenarioContent, payloadChecksum: String? = nil) throws {
        let issues = validationIssues(for: content, payloadChecksum: payloadChecksum)
        guard issues.isEmpty else { throw ContentValidationError(issues: issues) }
    }

    func validationIssues(for content: ScenarioContent, payloadChecksum: String? = nil) -> [ContentValidationIssue] {
        var issues: [ContentValidationIssue] = []

        if content.manifest.schemaVersion != Self.supportedSchemaVersion {
            issues.append(.unsupportedSchemaVersion(content.manifest.schemaVersion))
        }
        if !content.manifest.supports(engineVersion: engineVersion) {
            issues.append(.unsupportedEngineVersion(
                contentID: content.manifest.contentID.rawValue,
                engineVersion: engineVersion.description
            ))
        }
        if let expectedChecksum = content.manifest.payloadChecksumSHA256,
           let payloadChecksum,
           expectedChecksum.lowercased() != payloadChecksum.lowercased() {
            issues.append(.checksumMismatch)
        }

        appendDuplicateIssues(content.formations.map(\.id.rawValue), category: "formation", into: &issues)
        appendDuplicateIssues(content.cards.map(\.id.rawValue), category: "card", into: &issues)
        appendDuplicateIssues(content.defensivePatterns.map(\.id.rawValue), category: "defensive pattern", into: &issues)
        appendDuplicateIssues(content.defenseStageStarts.map(\.id), category: "defense stage start", into: &issues)
        appendDuplicateIssues(content.situations.map(\.id.rawValue), category: "situation", into: &issues)
        appendDuplicateIssues(content.timelines.map(\.id.rawValue), category: "movement timeline", into: &issues)
        appendDuplicateIssues(content.glossaryEntries.map(\.id.rawValue), category: "glossary entry", into: &issues)
        appendDuplicateIssues(content.explanationFacts.map(\.id.rawValue), category: "explanation fact", into: &issues)
        appendDuplicateIssues(content.manifest.assetIDs.map(\.rawValue), category: "asset", into: &issues)

        let formationIDs = Set(content.formations.map(\.id))
        let cardIDs = Set(content.cards.map(\.id))
        let patternIDs = Set(content.defensivePatterns.map(\.id))
        let situationIDs = Set(content.situations.map(\.id))
        let timelineIDs = Set(content.timelines.map(\.id))
        let glossaryIDs = Set(content.glossaryEntries.map(\.id))
        let explanationFactIDs = Set(content.explanationFacts.map(\.id))
        let assetIDs = Set(content.manifest.assetIDs)
        let courtLayoutValidator = DefensiveCourtLayoutValidator()

        if !situationIDs.contains(content.initialSituationID) {
            issues.append(.missingReference(source: "initialSituationID", target: content.initialSituationID.rawValue))
        }

        for formation in content.formations {
            for layoutIssue in courtLayoutValidator.formationIssues(for: formation) {
                issues.append(.invalidCourtLayout(
                    source: "formation:\(formation.id.rawValue)",
                    issue: layoutIssue
                ))
            }
        }

        for card in content.cards {
            for formationID in card.legalFormationIDs where !formationIDs.contains(formationID) {
                issues.append(.missingReference(source: "card:\(card.id.rawValue)", target: formationID.rawValue))
            }
            if !timelineIDs.contains(card.movementSequenceID) {
                issues.append(.missingReference(source: "card:\(card.id.rawValue)", target: card.movementSequenceID.rawValue))
            }
            if !glossaryIDs.contains(card.glossaryEntryID) {
                issues.append(.missingReference(source: "card:\(card.id.rawValue)", target: card.glossaryEntryID.rawValue))
            }
            if let iconAssetID = card.iconAssetID, !assetIDs.contains(iconAssetID) {
                issues.append(.missingReference(source: "card:\(card.id.rawValue)", target: iconAssetID.rawValue))
            }
            if card.baseExecutionDuration <= 0 {
                issues.append(.invalidDuration(source: "card:\(card.id.rawValue)"))
            }
        }

        for pattern in content.defensivePatterns {
            for formationID in pattern.compatibleFormationIDs where !formationIDs.contains(formationID) {
                issues.append(.missingReference(source: "pattern:\(pattern.id.rawValue)", target: formationID.rawValue))
            }
            if !glossaryIDs.contains(pattern.glossaryEntryID) {
                issues.append(.missingReference(source: "pattern:\(pattern.id.rawValue)", target: pattern.glossaryEntryID.rawValue))
            }
            if let basePatternID = pattern.basePatternID {
                let hasMeaningfulDifference = !(pattern.meaningfulDifference?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                if !patternIDs.contains(basePatternID) || !hasMeaningfulDifference {
                    issues.append(.invalidPatternVariant(patternID: pattern.id.rawValue))
                }
            }
            if let iconAssetID = pattern.iconAssetID, !assetIDs.contains(iconAssetID) {
                issues.append(.missingReference(source: "pattern:\(pattern.id.rawValue)", target: iconAssetID.rawValue))
            }
            for layoutIssue in courtLayoutValidator.definitionIssues(for: pattern) {
                issues.append(.invalidCourtLayout(
                    source: "pattern:\(pattern.id.rawValue)",
                    issue: layoutIssue
                ))
            }
            for formation in content.formations where pattern.isCompatible(with: formation.id) {
                for layoutIssue in courtLayoutValidator.validationIssues(for: pattern, in: formation) {
                    issues.append(.invalidCourtLayout(
                        source: "pattern:\(pattern.id.rawValue):\(formation.id.rawValue)",
                        issue: layoutIssue
                    ))
                }
            }
        }

        for situation in content.situations {
            validateSituation(
                situation,
                content: content,
                formationIDs: formationIDs,
                cardIDs: cardIDs,
                patternIDs: patternIDs,
                situationIDs: situationIDs,
                explanationFactIDs: explanationFactIDs,
                into: &issues
            )
        }

        for difficulty in Difficulty.allCases {
            let stageStarts = content.defenseStageStarts(for: difficulty)
            if stageStarts.isEmpty {
                issues.append(.missingDefenseStageStarts(difficulty: difficulty))
            }
            for stageStart in stageStarts {
                guard let situation = content.situation(withID: stageStart.situationID),
                      let pattern = content.defensivePattern(withID: stageStart.defensivePatternID),
                      situation.defensivePatternID(for: difficulty) == stageStart.defensivePatternID,
                      pattern.isCompatible(with: situation.formationID),
                      pattern.courtDiagram(for: situation.formationID) != nil,
                      stageStart.startingShotClock > 0 else {
                    issues.append(.invalidDefenseStageStart(
                        id: stageStart.id,
                        difficulty: difficulty
                    ))
                    continue
                }
            }
        }

        for timeline in content.timelines {
            if timeline.duration <= 0 {
                issues.append(.invalidDuration(source: "timeline:\(timeline.id.rawValue)"))
            }
            for event in timeline.events where event.duration <= 0 || event.startOffset < 0 {
                issues.append(.invalidDuration(source: "timeline event:\(event.id)"))
            }
        }

        for entry in content.glossaryEntries {
            for relatedID in entry.relatedEntryIDs where !glossaryIDs.contains(relatedID) {
                issues.append(.missingReference(source: "glossary:\(entry.id.rawValue)", target: relatedID.rawValue))
            }
            for cardID in entry.linkedOffenseCardIDs where !cardIDs.contains(cardID) {
                issues.append(.missingReference(source: "glossary:\(entry.id.rawValue)", target: cardID.rawValue))
            }
            for patternID in entry.linkedDefensePatternIDs where !patternIDs.contains(patternID) {
                issues.append(.missingReference(source: "glossary:\(entry.id.rawValue)", target: patternID.rawValue))
            }
            if let animationID = entry.animationID, !timelineIDs.contains(animationID) {
                issues.append(.missingReference(source: "glossary:\(entry.id.rawValue)", target: animationID.rawValue))
            }
        }

        for override in content.overrides {
            if !situationIDs.contains(override.situationID) {
                issues.append(.missingReference(source: "override", target: override.situationID.rawValue))
            }
            if !cardIDs.contains(override.cardID) {
                issues.append(.missingReference(source: "override", target: override.cardID.rawValue))
            }
            if let patternID = override.defensePatternID, !patternIDs.contains(patternID) {
                issues.append(.missingReference(source: "override", target: patternID.rawValue))
            }
            if override.forcedEvaluation.cardID != override.cardID {
                issues.append(.ruleDoesNotMatchChoice(
                    situationID: override.situationID.rawValue,
                    cardID: override.forcedEvaluation.cardID.rawValue
                ))
            }
            validateResult(
                override.forcedEvaluation.result,
                source: "override:\(override.situationID.rawValue):\(override.cardID.rawValue)",
                situationIDs: situationIDs,
                patternIDs: patternIDs,
                into: &issues
            )
        }

        validateDefenseTransitions(in: content, into: &issues)

        if let cycle = nonterminalTransitionCycle(in: content) {
            issues.append(.nonterminalTransitionCycle(cycle.map(\.rawValue)))
        }

        return issues
    }

    private func validateSituation(
        _ situation: SituationDefinition,
        content: ScenarioContent,
        formationIDs: Set<FormationID>,
        cardIDs: Set<TacticalCardID>,
        patternIDs: Set<DefensivePatternID>,
        situationIDs: Set<SituationID>,
        explanationFactIDs: Set<ExplanationFactID>,
        into issues: inout [ContentValidationIssue]
    ) {
        let source = "situation:\(situation.id.rawValue)"
        guard formationIDs.contains(situation.formationID),
              let formation = content.formation(withID: situation.formationID) else {
            issues.append(.missingReference(source: source, target: situation.formationID.rawValue))
            return
        }
        let formationRoles = formation.availableRoles
        if let kanny = formation.players.first(where: { $0.role == .kanny }),
           situation.kannySpot != kanny.spot {
            issues.append(.inconsistentSituationKannySpot(
                situationID: situation.id.rawValue,
                expected: kanny.spot,
                actual: situation.kannySpot
            ))
        }
        if !formationRoles.contains(situation.ballHandlerRole) {
            issues.append(.invalidSituationBallHandler(
                situationID: situation.id.rawValue,
                role: situation.ballHandlerRole
            ))
        }
        if situation.availableRoles != formationRoles {
            issues.append(.inconsistentSituationAvailableRoles(situationID: situation.id.rawValue))
        }
        if situation.choiceSet.situationID != situation.id {
            issues.append(.invalidChoiceSetSituation(
                situationID: situation.id.rawValue,
                choiceSetSituationID: situation.choiceSet.situationID.rawValue
            ))
        }
        if situation.choiceSet.cardIDs.count != ChoiceSetBuilder.requiredChoiceCount {
            issues.append(.invalidChoiceCount(situationID: situation.id.rawValue, count: situation.choiceSet.cardIDs.count))
        }
        if let startingClock = situation.startingShotClock, startingClock <= 0 {
            issues.append(.invalidInitialShotClock(situationID: situation.id.rawValue))
        }
        for difficulty in Difficulty.allCases where situation.defensivePatternID(for: difficulty) == nil {
            issues.append(.missingDifficultyPattern(situationID: situation.id.rawValue, difficulty: difficulty))
        }

        var seenChoiceIDs = Set<TacticalCardID>()
        for cardID in situation.choiceSet.cardIDs {
            guard seenChoiceIDs.insert(cardID).inserted else {
                issues.append(.duplicateChoice(situationID: situation.id.rawValue, cardID: cardID.rawValue))
                continue
            }
            guard cardIDs.contains(cardID), let card = content.card(withID: cardID) else {
                issues.append(.missingReference(source: source, target: cardID.rawValue))
                continue
            }
            if !card.isLegal(in: situation) {
                issues.append(.illegalChoice(situationID: situation.id.rawValue, cardID: cardID.rawValue))
            }
        }

        let choiceIDs = Set(situation.choiceSet.cardIDs)
        var seenRuleIDs = Set<TacticalCardID>()
        for rule in situation.cardRules {
            if !choiceIDs.contains(rule.cardID) || !seenRuleIDs.insert(rule.cardID).inserted {
                issues.append(.ruleDoesNotMatchChoice(situationID: situation.id.rawValue, cardID: rule.cardID.rawValue))
            }
            if !(1...ChoiceSetBuilder.requiredChoiceCount).contains(rule.contextualRank) {
                issues.append(.invalidRank(situationID: situation.id.rawValue, rank: rule.contextualRank))
            }
            if !(1...ChoiceSetBuilder.requiredChoiceCount).contains(rule.stars) {
                issues.append(.invalidStars(situationID: situation.id.rawValue, stars: rule.stars))
            }
            validateDescriptor(
                rule.baseResult,
                source: "\(source):\(rule.cardID.rawValue)",
                situationIDs: situationIDs,
                patternIDs: patternIDs,
                into: &issues
            )
            for override in rule.predictionMatchOverrides + rule.incompatiblePatternOverrides {
                validateDescriptor(
                    override.result,
                    source: "\(source):\(rule.cardID.rawValue)",
                    situationIDs: situationIDs,
                    patternIDs: patternIDs,
                    into: &issues
                )
                appendMissingExplanationFacts(
                    override.explanationFactIDs,
                    source: source,
                    validFactIDs: explanationFactIDs,
                    into: &issues
                )
            }
            appendMissingExplanationFacts(
                rule.explanationFactIDs,
                source: source,
                validFactIDs: explanationFactIDs,
                into: &issues
            )
        }
        for cardID in choiceIDs where !seenRuleIDs.contains(cardID) {
            issues.append(.ruleDoesNotMatchChoice(situationID: situation.id.rawValue, cardID: cardID.rawValue))
        }
        for rank in [1, 2] where !situation.cardRules.contains(where: { $0.contextualRank == rank }) {
            issues.append(.missingRank(situationID: situation.id.rawValue, rank: rank))
        }

        for defenseChoice in situation.startingDefensivePatterns {
            guard let pattern = content.defensivePattern(withID: defenseChoice.defensivePatternID) else {
                issues.append(.missingReference(source: source, target: defenseChoice.defensivePatternID.rawValue))
                continue
            }
            if !pattern.isCompatible(with: situation.formationID) {
                issues.append(.incompatiblePattern(
                    situationID: situation.id.rawValue,
                    patternID: pattern.id.rawValue
                ))
            }
        }
        appendMissingExplanationFacts(
            situation.summaryFactIDs,
            source: source,
            validFactIDs: explanationFactIDs,
            into: &issues
        )
    }

    private func validateDescriptor(
        _ descriptor: TacticalResultDescriptor,
        source: String,
        situationIDs: Set<SituationID>,
        patternIDs: Set<DefensivePatternID>,
        into issues: inout [ContentValidationIssue]
    ) {
        guard let result = try? descriptor.materialize() else {
            issues.append(.invalidResult(source: source))
            return
        }
        validateResult(result, source: source, situationIDs: situationIDs, patternIDs: patternIDs, into: &issues)
    }

    private func validateResult(
        _ result: TacticalResult,
        source: String,
        situationIDs: Set<SituationID>,
        patternIDs: Set<DefensivePatternID>,
        into issues: inout [ContentValidationIssue]
    ) {
        if let nextSituationID = result.nextSituationID, !situationIDs.contains(nextSituationID) {
            issues.append(.missingReference(source: source, target: nextSituationID.rawValue))
        }
        if let patternID = result.nextDefensePatternID, !patternIDs.contains(patternID) {
            issues.append(.missingReference(source: source, target: patternID.rawValue))
        }
    }

    private func appendMissingExplanationFacts(
        _ factIDs: [ExplanationFactID],
        source: String,
        validFactIDs: Set<ExplanationFactID>,
        into issues: inout [ContentValidationIssue]
    ) {
        for factID in factIDs where !validFactIDs.contains(factID) {
            issues.append(.missingReference(source: source, target: factID.rawValue))
        }
    }

    private func validateDefenseTransitions(
        in content: ScenarioContent,
        into issues: inout [ContentValidationIssue]
    ) {
        for situation in content.situations {
            for rule in situation.cardRules {
                let descriptors = [rule.baseResult]
                    + rule.predictionMatchOverrides.map(\.result)
                    + rule.incompatiblePatternOverrides.map(\.result)
                for descriptor in descriptors {
                    guard let result = try? descriptor.materialize() else { continue }
                    validateDefenseTransition(
                        result,
                        source: "situation:\(situation.id.rawValue):\(rule.cardID.rawValue)",
                        content: content,
                        into: &issues
                    )
                }
            }
        }

        for override in content.overrides {
            validateDefenseTransition(
                override.forcedEvaluation.result,
                source: "override:\(override.situationID.rawValue):\(override.cardID.rawValue)",
                content: content,
                into: &issues
            )
        }
    }

    private func validateDefenseTransition(
        _ result: TacticalResult,
        source: String,
        content: ScenarioContent,
        into issues: inout [ContentValidationIssue]
    ) {
        guard let patternID = result.nextDefensePatternID,
              let nextSituationID = result.nextSituationID,
              let nextSituation = content.situation(withID: nextSituationID),
              let pattern = content.defensivePattern(withID: patternID) else {
            return
        }

        guard pattern.isCompatible(with: nextSituation.formationID) else {
            issues.append(.incompatibleTransitionPattern(
                source: source,
                patternID: patternID.rawValue,
                nextSituationID: nextSituationID.rawValue
            ))
            return
        }
        guard pattern.courtDiagram(for: nextSituation.formationID) != nil else {
            issues.append(.invalidCourtLayout(
                source: "\(source):\(patternID.rawValue):\(nextSituationID.rawValue)",
                issue: .missingDiagram(nextSituation.formationID)
            ))
            return
        }
    }

    private func appendDuplicateIssues(
        _ values: [String],
        category: String,
        into issues: inout [ContentValidationIssue]
    ) {
        var seen = Set<String>()
        for value in values where !seen.insert(value).inserted {
            issues.append(.duplicateID(category: category, id: value))
        }
    }

    private func nonterminalTransitionCycle(in content: ScenarioContent) -> [SituationID]? {
        // Duplicate IDs are reported by validation above. Build this graph
        // defensively so malformed input cannot crash the validator itself.
        var graph = [SituationID: Set<SituationID>]()
        for situation in content.situations {
            graph[situation.id, default: []] = []
        }
        for situation in content.situations {
            let descriptors = situation.cardRules.flatMap { rule in
                [rule.baseResult]
                    + rule.predictionMatchOverrides.map(\.result)
                    + rule.incompatiblePatternOverrides.map(\.result)
            }
            for descriptor in descriptors {
                if let result = try? descriptor.materialize(), let nextSituationID = result.nextSituationID {
                    graph[situation.id, default: []].insert(nextSituationID)
                }
            }
        }
        for override in content.overrides {
            if let nextSituationID = override.forcedEvaluation.result.nextSituationID {
                graph[override.situationID, default: []].insert(nextSituationID)
            }
        }

        var visited = Set<SituationID>()
        var active = Set<SituationID>()
        var path: [SituationID] = []

        func visit(_ situationID: SituationID) -> [SituationID]? {
            if active.contains(situationID) {
                guard let startIndex = path.firstIndex(of: situationID) else { return [situationID] }
                return Array(path[startIndex...])
            }
            if visited.contains(situationID) { return nil }

            visited.insert(situationID)
            active.insert(situationID)
            path.append(situationID)
            for nextSituationID in graph[situationID, default: []].sorted(by: { $0.rawValue < $1.rawValue }) {
                if let cycle = visit(nextSituationID) { return cycle }
            }
            _ = path.popLast()
            active.remove(situationID)
            return nil
        }

        for situationID in graph.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            if let cycle = visit(situationID) { return cycle }
        }
        return nil
    }
}
