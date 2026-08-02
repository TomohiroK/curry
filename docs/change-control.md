# Kanny Coach Change-Control and Gameplay Contract

## Purpose

This document is the authoritative contract for user-visible game behavior. It
prevents a rendering or usability fix from silently changing game selection,
formation, transition, or scoring behavior.

`AGENTS.md` defines the implementation guardrails. This document records the
product behavior that those guardrails protect.

## Required change declaration

Before implementation begins, record the following in the task update and in
the relevant section of this document when behavior changes:

1. **Change** — the exact before/after user-visible behavior.
2. **Scope** — specific specification, code, data, and test files expected to
   change.
3. **Protected behavior** — named behavior that will not change.
4. **Verification** — the regression tests and direct simulator path that
   prove both the change and the protected behavior.

If investigation finds a different issue, do not fold it into the active
change. Create a new declaration first.

## Synchronization rule

| Change class | Required synchronized artifacts |
|---|---|
| User-visible game rule, scenario data, transition, or random-selection behavior | This contract, implementation/data, focused regression tests, simulator path |
| User-visible presentation of an existing game state | This contract's relevant presentation rule, view code, focused regression/UI tests, simulator path |
| Internal refactor or test-only change | Declaration that behavior is unchanged, code/tests, regression evidence |

No behavior change is complete if its documented rule, implementation, and
tests describe different behavior.

## Game-state ownership

### Fixed gameplay specification

| 区分 | 固定する仕様 |
|---|---|
| 開始局面 | 難易度ごとの登録済み候補から毎回ランダムに選ぶ。重複は確率的に起こり得るため、意図的な除外はしない。 |
| 局面データ | 開始候補は「オフェンス配置・カニー位置・ボールマン・守備配置」の組で決まる。描画側はこの組を変更しない。 |
| カニー位置 | カニーの位置を表示都合で固定しない。選ばれた局面の位置を、ゲーム・事前ハイライト・振り返りで同じように使う。 |
| 選択後の遷移 | 選択結果で定義された次の局面・守備だけへ進める。振り返りUIの変更で遷移ロジックを変えない。 |
| 振り返り | 選択時の局面から再生する。開始抽選、守備、オフェンス配置、カニー位置を再生成・置換しない。 |
| パターン拡張 | 50パターン×5位置のような増加は、作戦データ・平面図・遷移を揃える独立作業として扱う。UI修正に便乗して仮の固定配置を追加しない。 |

### Stage starts

- A new stage uses one registered `DefenseStageStart` for the selected
  difficulty.
- Its offensive formation, Kanny position, ball-handler position, defensive
  pattern, and starting clock are one atomic game-state input.
- Random selection chooses among registered candidates. Rendering must not
  replace a drawn candidate with a fixed initial formation or an easier
  fallback.
- Any change to randomness, candidate exclusion, weighting, no-repeat rules,
  or the candidate pool is a game-rule change and requires an explicit
  declaration.

### Offensive choice-set diversity

- Every registered start candidate for one difficulty must expose its own
  authored five-card offensive choice set. A deterministic display shuffle is
  not a substitute for different tactical options.
- A card added to a situation must be legal for that formation and have one
  complete authored evaluation rule. The choice-set data and card-rule data
  must always have the same five card IDs.
- This rule does not alter random start selection, the candidate's formation,
  Kanny position, ball handler, defensive pattern, starting clock, or the
  authored result types and situation-transition graph.

### Situation transitions

- A card evaluation determines the next situation and defense through authored
  transition data.
- A presentation layer may display that transition but may not alter it.
- A terminal result ends at the result recorded by the evaluation; it must not
  be converted into another outcome solely for presentation.

### Possession review

- Selecting a card captures `ReviewRecord.snapshot`.
- Replay starts from that saved snapshot: its formation, Kanny position,
  ball-handler position, defensive pattern, and clock.
- Replay then shows the selected card's movement and the recorded action
  result. A non-terminal action may show its authored next situation; this is
  not a new random stage draw.
- The review renderer is display-only. It must not call stage-start selection,
  mutate live game state, regenerate a formation, or substitute another
  defender pattern.
- On entering review and when the replay control is used, playback must show
  every recorded action in order: start court, movement, then resolved court.
  Manual action navigation becomes available after that full first pass; it is
  not required to discover later actions.

## Current presentation rule: review tactical board

- The review uses a top-down half-court tactical board, distinct from the live
  three-dimensional court.
- Kanny is the only character illustration. Offensive teammates, defenders,
  and the ball are circular tactical markers.
- The board replays initial snapshot, selected action, and recorded resolved
  result. It draws player movement between the saved start and resolved state.
- A made shot ends with the ball at the hoop. A failed terminal action ends at
  the recorded final ball state and explicitly states that the possession
  ended.
- The court is sized before any review controls. It keeps the 50:47
  half-court proportion and uses the largest available review area; controls
  may overlay the board but must not reduce its frame.
- During the automatic full replay, show only a compact action indicator. Show
  manual navigation, replay, and continue controls only after the final
  recorded action resolves. Do not show a persistent outcome banner,
  action-tab row, start caption, or retry button around the board.

## Mandatory handoff evidence

Every completed implementation must report:

1. the declared change and protected behavior;
2. specification files changed and why;
3. implementation/data files changed and why;
4. focused tests, broader tests, and simulator evidence;
5. remaining limitations or intentionally deferred work.

## Change record: random start and replay alignment

### Declared change

- Remove intentional exclusion of the previous defense from a new stage's
  random draw.
- Prove that constructing review presentations does not request a new stage
  draw and that the replay starts at the saved snapshot's Kanny position.

### Protected behavior

- Registered stage candidates, authored card transitions, court diagrams, and
  the live three-dimensional court remain unchanged.
- The top-down review board remains a display-only projection of the saved
  game state.

### Verification

- A deterministic injected draw of the same index twice may produce the same
  registered start candidate (`DefenseStageStartTests`).
- Review construction does not consume another stage-start draw and uses the
  saved snapshot for its opening position, ball handler, and defenders
  (`PresentationFlowTests`).
- The simulator verifies both the repeated legal stage draw and the
  one-page top-down review replay (`GameLoopUITests`).

## Change record: board-first review layout

### Declared change

- Allocate the review screen to the correctly proportioned top-down court
  before placing any controls, so the tactical board is the primary visible
  object.
- Replace persistent card tabs, outcome banner, start caption, and large
  footer buttons with compact overlaid replay controls. Show "続ける" only
  after the selected action reaches its recorded result.

### Protected behavior

- The saved snapshot, playback phases, movement markers, result states, and
  game-state transition remain unchanged.

### Verification

- `GameLoopUITests` asserts that the board consumes at least 78% of the review
  height, action navigation and replay remain available, and the next
  situation can still be opened after resolution.

## Change record: offensive choice-set diversity

### Declared change

- Replace the repeated late-game five-card hand with distinct, formation-legal
  combinations of the existing nine offensive tactics for all eleven
  registered start situations.
- Keep one complete authored rule for each displayed tactic so the player sees
  a genuine tactical choice, not a visual reorder of the same hand.

### Protected behavior

- Stage-start randomization, the eleven registered candidates per difficulty,
  their offensive/defensive court layouts, Kanny and ball-handler positions,
  starting clocks, result types, and authored transition destinations remain
  unchanged.

### Verification

- `DefenseStageStartTests` loads every registered candidate for every
  difficulty, builds the real five-card hand, and requires every hand to be
  distinct.
- Core content validation and the existing transition-coverage tests verify
  that each displayed tactic remains legal and has an authored result.
- `GameLoopUITests` launches two different registered starts in the simulator
  and verifies that the player is shown different five-card hands.

## Change record: automatic full review replay

### Declared change

- Start a review by automatically playing every saved action in sequence:
  initial court, movement, then resolved court.
- Make the replay control restart that complete sequence. Manual previous and
  next controls become available only after the first pass reaches its final
  result.

### Protected behavior

- The replay continues to use only `ReviewRecord.snapshot` and its recorded
  action states. It does not redraw a stage start, alter any formation or
  position, change authored transitions, or change the live game.
- The top-down half-court remains the primary visible element, with controls
  overlaid rather than consuming court area.

### Verification

- `GameLoopUITests` waits for action 2 to appear without a user tap, then
  verifies that the completed pass exposes manual navigation, replay, and
  continue controls.
