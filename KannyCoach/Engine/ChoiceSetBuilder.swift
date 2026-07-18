import Foundation

enum ChoiceSetBuilderError: Error, Equatable, Sendable {
    case expectedFiveCards(SituationID, Int)
    case duplicateCard(SituationID, TacticalCardID)
    case unknownCard(SituationID, TacticalCardID)
    case illegalCard(SituationID, TacticalCardID)
}

struct ChoiceSetBuilder: Sendable {
    static let requiredChoiceCount = 5

    func orderedCards(for situation: SituationDefinition, in content: ScenarioContent) throws -> [TacticalCardDefinition] {
        let choiceSet = situation.choiceSet
        guard choiceSet.cardIDs.count == Self.requiredChoiceCount else {
            throw ChoiceSetBuilderError.expectedFiveCards(situation.id, choiceSet.cardIDs.count)
        }

        var seen = Set<TacticalCardID>()
        var cards: [TacticalCardDefinition] = []
        for cardID in choiceSet.cardIDs {
            guard seen.insert(cardID).inserted else {
                throw ChoiceSetBuilderError.duplicateCard(situation.id, cardID)
            }
            guard let card = content.card(withID: cardID) else {
                throw ChoiceSetBuilderError.unknownCard(situation.id, cardID)
            }
            guard card.isLegal(in: situation) else {
                throw ChoiceSetBuilderError.illegalCard(situation.id, cardID)
            }
            cards.append(card)
        }
        return deterministicShuffle(cards, seed: choiceSet.displayOrderSeed)
    }

    private func deterministicShuffle(_ cards: [TacticalCardDefinition], seed: UInt64) -> [TacticalCardDefinition] {
        guard cards.count > 1 else { return cards }

        var generator = SplitMix64(seed: seed)
        var result = cards
        for index in stride(from: result.count - 1, through: 1, by: -1) {
            let swapIndex = Int(generator.next() % UInt64(index + 1))
            result.swapAt(index, swapIndex)
        }
        return result
    }
}

private struct SplitMix64: Sendable {
    private static let increment: UInt64 = 0x9E3779B97F4A7C15
    private static let multiplierOne: UInt64 = 0xBF58476D1CE4E5B9
    private static let multiplierTwo: UInt64 = 0x94D049BB133111EB

    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= Self.increment
        var value = state
        value = (value ^ (value >> 30)) &* Self.multiplierOne
        value = (value ^ (value >> 27)) &* Self.multiplierTwo
        return value ^ (value >> 31)
    }
}
