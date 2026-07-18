# Kanny Coach UI Guardrails

## In-game focus

- The live game screen must show the current court situation as its primary content.
- Do not add persistent scoreboards, side rails, action history, replay buttons, character panels, or a card deck around the court.
- Keep only a small, non-competing menu affordance outside the court situation when navigation is required.

## Tactical selection

- Present tactical cards in one large modal/popup above the court, not in a persistent bottom rail.
- Keep the popup at least 90% of the regular landscape width and 80% of its height (96% / 86% for compact landscape) unless a new simulator comparison proves a different size is clearer.
- Make the popup headline and every card legible at a glance in landscape on both iPhone and iPad.
- After a non-terminal action resolves, reveal the next hand automatically. Never require a second "カードを開く" tap to continue.
- Use a clear, large prompt ("次のアクションを選択してください。") when the new hand becomes available.

## Outcome feedback

- Treat card-choice quality and the resulting court situation as separate signals.
- Display feedback in a large central treatment; do not rely on small side panels or bottom banners for the primary result.
- Keep the regular result treatment at least 60% of court width by 48% of court height (74% / 64% for compact landscape).
- Use consistent semantic colors: green for positive, yellow for caution, and red for negative.

## Design verification

- Before handing off a game UI change, verify the landscape simulator at the initial situation, an open tactical popup, the automatic next-hand prompt, and a resolved-action outcome.
- Reject a change if supporting chrome competes visually with the court or if the tactical choices cannot be read without zooming.
- Do not reconnect legacy HUD, side-rail, or bottom-deck views to the live `ArenaGameSurface` without revising these guardrails and supplying new visual evidence.
