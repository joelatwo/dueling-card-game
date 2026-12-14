# Deficiency Audit & Roadmap

**Target:** a roguelike card game that combines three influences:

| Influence | What we take from it |
|---|---|
| **Duel for Cardia** | The duel itself: simultaneous face-down plays, a visible row of past skirmishes, the *loser's* card ability triggering, and abilities that rewrite past or future skirmishes. |
| **Slay the Spire** | The run: branching node maps, choose-1-of-3 card rewards, shops (Blitz-style free picks), rest sites, elites, events, passive run relics, permadeath, ascension-style difficulty. |
| **Pokémon TCG (Game Boy)** | The world and its feel: themed regions with trainers and a master/leader, dialogue before duels, booster packs as rewards, a card album/collection, deck building between fights. |

> Use your own names, art and terminology for everything (e.g. "Warden" rather than "Gym Leader"). Borrow mechanics and structure, not identity.

---

## Part 1 — Deficiencies

### 1A. Bugs in the current code (blocking)

| # | Where | Problem | Effect |
|---|---|---|---|
| 1 | `battle.gd` | `player_score` / `npc_score` are never incremented. `_recalculate()` counts `player_wins`/`npc_wins` into locals and discards them. | **The duel never ends** except when a hand is empty. |
| 2 | `battle.gd` `_recalculate()` | Every recalculation calls `award_point()` on every past winning card, but only removes points from losers. | Point tokens **pile up** on old cards every turn. |
| 3 | `battle.gd` `_compare_cards()` | Points are awarded here *and* again in `_recalculate()`. Player-win path skips `CONFIRM_ACTIVATE_ABILITY`; NPC-win path goes through it. | Double counting; inconsistent flow. |
| 4 | `card_ui.gd` `activate_ability()` | Calls `get_meta("AbilityFunctionList")` but that meta is never set; `deck.json` spells the key `abilityFuncitonList` and it's always `[]`. | **Runtime error** whenever a card loses a skirmish. No ability actually works. |
| 5 | `battle.gd` `_player_plays_card()` | `player_card_selected = true` is hardcoded. | "Play" button is enabled with no card placed; pressing it makes the **player lose instantly**. |
| 6 | `card_released_state.gd` | `played` is never set to `true`, so a played card returns to `BASE` and can be dragged again. | Cards already in the skirmish row can be re-dropped; possible duplication between hand and row. |
| 7 | `deck.gd`, `card_back.gd` | Methods named `onready()` instead of `_ready()`. | Never called; deck count label not updated by them. |
| 8 | `deck.json` | `imagePath` points to `res://assets/card_images/` which doesn't exist; all `name` fields empty; `ability: "*"` unused. | Missing art/names; dead fields. |
| 9 | `battle.gd` | `_award_point()`, `_activate_ability()`, `_check_end_condition()` are dead or near-dead code; win check is duplicated in `_recalculate()`. | Confusing control flow. |
| 10 | Hand/Deck/SkirmishDisplay | Nodes are `remove_child`'d and re-added every refresh; cards in the deck are orphaned `CardUI` nodes never freed. | Orphan-node leaks, flicker, lost drag state. |
| 11 | `scenes/card/` | `card_pool.gd.uid` and `card_resource.gd.uid` exist with no `.gd` file. | Stale files. |
| 12 | `battle.gd` | `const DeckLoader = preload(...)` shadows the global `class_name DeckLoader`. | Godot warning; fragile. |

### 1B. Architectural deficiencies

- **No separation of data, rules and view.** `CardUI` (a `Control`) *is* the card: it holds power, name and ability and is stored in decks and hands. Rules code reads labels and nodes. This makes abilities, AI, saving and testing all hard.
- **Scores are mutable counters, not derived state.** In a game where cards rewrite the past, the score should always be recomputed from skirmish history. Bugs 1–3 come from this.
- **No ability engine.** Abilities are strings that call methods by name. There are no triggers (on reveal, on lose, delayed), no targeting, no resolution order and no persistent modifiers.
- **Scene lookup by hardcoded path** (`root_scene.get_node("Game/...")`) ties `battle.gd` to one scene layout.
- **No game/scene flow manager.** Nothing above the battle: no title screen, run state, map, or save system.
- **No tests.** Rules logic can't be run headless.

### 1C. Missing features against each influence

**Duel for Cardia (duel core)**
- Plays aren't truly simultaneous or hidden. The NPC picks after the player locks in; there's no face-down then reveal step.
- The loser-activates-ability rule is half-wired and crashes (bug 4).
- No past/future manipulation abilities, delayed effects, or per-skirmish modifiers.
- No visual "timeline" emphasis: skirmishes show, but there's no indication of effective vs. base power or of changed results.
- No duel start/end screens, no restart, no result reporting back to a run.
- NPC AI = "play leftmost card".
- Tie rule, empty-deck rule, and ability resolution order are undecided.

**Slay the Spire (run structure)**
- No run concept at all: no starter deck, no run state, no permadeath loop.
- No branching node map, rewards screen, shop, rest site, events, elites, relics, or ascension.
- The design doc lists shops/events/rest sites as **out of scope**. Those are central to the Slay the Spire feel, so they should move into scope (Part 3).

**Pokémon TCG GB (world & collection)**
- No regions, trainers, leaders, dialogue, or encounter intros.
- No booster packs, pack-opening, card album, or deck editor.
- Only one shared deck file, used by both player and NPC.

**Content & presentation**
- 10 placeholder cards, no names, no art.
- Debug visuals still on cards (state label, colored rects per drag state).
- No audio wired up (assets exist), no animations for reveal/score, no menus, no settings.

---

## Part 2 — Design decisions to lock in now

These are open "TBD" items in `plan.md`. Each one is resolved here so implementation isn't blocked. Change them later after playtesting.

| Question | Decision | Why |
|---|---|---|
| Tie | **No point, and neither card's ability triggers.** ✅ decided | Clean and readable; makes "Win ties" / "This skirmish is a tie" cards strong. |
| Who triggers abilities | The **loser's** card ability triggers (Cardia-style). Some cards carry a "**Win:**" keyword as an exception. | Comeback mechanic; makes low cards valuable. |
| Resolution order | Reveal → static modifiers → compare → loser ability (none on a tie) → recompute *entire* history → check win. | Deterministic; past-manipulation just works. |
| Empty deck | **A side that runs out of cards (has to draw from an empty deck) loses the duel.** ✅ decided. Applies to the player too, so it's symmetric. | Gives a real "mill" win path; cards like "My opponent mills 3" become win conditions. |
| Win threshold | 3 points default; abilities may modify it per duel. | Matches current design. |
| Deck size | Starter 10; min 10, max 15 in-run. | Matches doc; tune later. |
| Hand info | Both hands visible (as doc says). NPC AI must **not** read the player's face-down choice. | Open-information strategy without the AI cheating. |
| Duel loss | Costs a heart; run ends at 0 (permadeath per run). | Matches Slay the Spire. |
| Run health | **3 Hearts.** ✅ decided. Losing a duel costs 1 heart; 0 hearts = run over. Rest sites and some relics/events restore hearts (never above the max, which relics can raise). | One loss ending a 16-duel run is too punishing. `heart.png` / `player_heart.png` already exist in assets. |

---

## Part 3 — Target game structure

```
Title ─► New Run ─► Region select (world map, any order; difficulty scales with # cleared)
                         │
                         ▼
              Region map (Slay the Spire-style branching nodes, ~8–10 floors)
              Generated rooms: Trainer duel · Elite duel · Event · Shop · Rest · Leader (top)
                         │
                         ▼ (defeat Leader → region relic + rare pack)
              4 regions cleared ─► Final Boss ─► Victory ─► Ascension +1
```

- **Trainer node:** dialogue intro (GB-style text box) → duel → reward screen: **choose 1 of 3 cards** (or skip) or a small booster. There is no gold.
- **Elite node:** harder trainer → also drops a **relic**.
- **Shop (Blitz-style):** no currency. The merchant lays out a spread of offers (cards, a relic, a pack, card removal, card upgrade, +1 heart) and you take **N free picks** (start with 3). Stock is generated per visit from the region pool. Relics or events can change N or reroll the stock. Inspired by the Merchant in Slay the Spire 2's Blitz mode.
- **Rest:** restore 1 heart *or* upgrade a card (+1 power or better ability).
- **Event:** text choice with risk/reward (time-themed: "a cracked hourglass…").
- **Relics ("Chronomancies"):** passive run modifiers, e.g. "First skirmish each duel: your card +1", "Win ties", "Start each duel with 6 cards".
- **Card album:** every card seen across all runs is recorded (meta-collection, GB-style), and can unlock cards into reward pools.

---

## Part 4 — Technical architecture (target)

```
autoload/
  SignalBus.gd        global events
  GameState.gd        current run: deck, hearts, relics, map, seed
  SceneRouter.gd      change_scene + transitions
  SaveManager.gd      run save + meta (album, ascension)
data/
  cards/*.tres        CardData resources
  abilities/*.tres    AbilityData / Effect resources
  trainers/*.tres     TrainerData (name, portrait, dialogue, deck list, AI profile)
  regions/*.tres      RegionData (card pool, trainers, leader, map params)
  relics/*.tres
core/  (pure logic, no Nodes — unit-testable)
  DuelState.gd        decks, hands, skirmish history, modifiers, threshold
  Skirmish.gd         player_card, npc_card, modifiers -> derived result
  DuelRules.gd        play, reveal, resolve, recompute, win check
  EffectResolver.gd   runs triggers in order, produces events for the view
  NpcAI.gd            chooses a card from DuelState (no peeking)
  MapGenerator.gd     seeded node map per region
scenes/
  duel/   DuelScene, CardView, HandView, SkirmishRowView, DeckView
  run/    WorldMap, RegionMap, RewardScreen, Shop, Rest, Event, DeckEditor, PackOpening
  ui/     DialogueBox, TitleScreen, ResultScreen, Album
tests/    gdUnit4 or GUT tests for core/
```

**Key rules:**
1. `CardData` (Resource) = static definition. `CardInstance` (RefCounted) = a copy in a run/duel with upgrades and temp modifiers. `CardView` only *displays* a `CardInstance`.
2. The duel model emits events (`card_revealed`, `power_changed`, `skirmish_result_changed`, `ability_triggered`, `duel_ended`). The view queues and animates them. The model never waits on animations.
3. **Score = recomputed from history every time** (`DuelRules.compute_scores(state)`). Never `+= 1`.
4. All randomness goes through one seeded RNG in `GameState` so runs are reproducible.

**Ability model (data-driven):**
```gdscript
# AbilityData.tres
trigger: ON_LOSE | ON_WIN | ON_REVEAL | ON_TIE | DELAYED(n) | STATIC
target:  SELF | OPPONENT_CARD | SKIRMISH_PREV | SKIRMISH_NEXT | ANY_SKIRMISH(choose) | PLAYER | OPPONENT
effects: [ ModifyPower(+2), SetResult(WIN), Draw(1), Mill(3), SetThreshold(+1), InvertCompare, ... ]
```
Each `Effect` is a small class with `apply(state, ctx)`. Write ~15 effect primitives once, then compose hundreds of cards in data with no new code.

**Card JSON/Resource schema:**
```json
{ "id": "echo_scribe", "name": "Echo Scribe", "power": 3, "rarity": "common",
  "region": "past", "art": "res://assets/cards/echo_scribe.png",
  "abilities": [{ "trigger": "on_lose", "target": "skirmish_prev",
                  "effects": [{ "type": "modify_power", "side": "self", "amount": 3 }] }],
  "text": "Lose: Your card in the previous skirmish gets +3." }
```

---

## Part 5 — Phased plan

Each phase ends with something playable. Rough effort is for one part-time developer.

### Phase 0 — Stabilize (≈1 week)
- [ ] Fix bugs 1–12 above (or delete code that Phase 1 replaces).
- [ ] Commit or discard the in-progress changes to `card_abilities.gd` / `deck.json`.
- [ ] Remove debug coloring/state labels from cards behind a `DEBUG` flag.
- [ ] Add a "Duel Over: You Win / You Lose — Restart" panel.

**Done when:** a full duel plays to 3 points with no errors and can be restarted.

### Phase 1 — Core refactor (≈2 weeks)
- [ ] Create `CardData`, `CardInstance`, `DuelState`, `Skirmish`, `DuelRules` as pure logic.
- [ ] Convert `deck.json` into `CardData` resources (or keep JSON with the new schema + loader).
- [ ] Rewrite `battle.gd` as `DuelScene` that only calls `DuelRules` and renders events.
- [ ] Separate `CardView` from data. Hand/row views reuse nodes instead of remove/re-add.
- [ ] Add gdUnit4 (or GUT) and write tests: compare, tie (no point, no ability), recompute, win threshold, empty-deck loss for either side.
- [ ] Separate player and NPC deck files.

**Done when:** tests pass headless, and the duel is identical to Phase 0 but driven by the model.

### Phase 2 — The real duel (≈2 weeks)
- [ ] True simultaneous play: player places face-down, NPC commits face-down, **reveal animation** flips both.
- [ ] Turn flow + phase banner (Play → Reveal → Resolve → Draw).
- [ ] Effective vs. base power display; highlight skirmishes whose result changed.
- [ ] Point tokens rendered from derived results (fixes bug 2 by design).
- [ ] NPC AI v1: rule-based scoring (play lowest card that still wins; else dump lowest). Profiles: `random`, `greedy`, `tactical`.
- [ ] Hook up existing SFX (slash/block/axe) and music.

**Done when:** a duel feels like a game: hidden choice, dramatic reveal, readable history.

### Phase 3 — Ability engine + first card set (≈3–4 weeks)
- [ ] Implement trigger system and resolution order from Part 2.
- [ ] Implement effect primitives: `modify_power`, `set_power`, `swap_power`, `set_result`, `void_skirmish`, `draw`, `discard`, `mill`, `return_to_hand`, `copy_ability`, `negate_next_ability`, `modify_threshold`, `invert_compare`, `delayed(n, effect)`, `win_ties`.
- [ ] Targeting UI for "choose a skirmish/card" (use the existing `AIMING` card state).
- [ ] Ability text auto-generated from data (avoids text/logic mismatch).
- [ ] Design and implement **~30 cards**: 10 neutral starters + 20 for Region 1 (The Echoing Past). Use the brainstorm list in `card_abilities.gd` as the source.
- [ ] AI v2: simulate each candidate card through `DuelRules` (cheap because it's pure) and pick the best.
- [ ] Headless "bot vs bot" simulation script to find broken cards.

**Done when:** a duel with Region 1 cards produces real past-rewriting turnarounds, and the AI uses them competently.

### Phase 4 — Run loop: vertical slice (≈3–4 weeks)
- [ ] `GameState` autoload, `SceneRouter`, seeded RNG.
- [ ] Title screen → New Run → starter deck.
- [ ] `MapGenerator`: branching node map for **one region** (Trainer / Elite / Rest / Shop / Event / Leader).
- [ ] Reward screen: choose 1 of 3 cards (or skip).
- [ ] Deck editor / deck view between nodes (enforce 10–15).
- [ ] Blitz-style shop (N free picks from a generated spread), Rest (restore a heart or upgrade a card), 3 events.
- [ ] 5 relics.
- [ ] Hearts display (3 max) and run-over / victory screens.
- [ ] Save/continue run.

**Milestone — Vertical Slice:** one region, start to finish, ~20–30 minutes, replayable with different maps and rewards. **Playtest heavily here before building more content.**

### Phase 5 — World & Game Boy feel (≈2–3 weeks)
- [ ] World map with 4 region nodes (order free; difficulty scales with regions cleared).
- [ ] Trainer data: name, pixel portrait, pre-/post-duel dialogue, deck list, AI profile.
- [ ] Dialogue box (typewriter text, pixel font `pixel_rpg.ttf` already in assets).
- [ ] Duel intro screen ("Trainer X wants to duel!" style, with your own wording).
- [ ] Booster pack opening animation as a reward (rare card reveal).
- [ ] Card **Album**: persistent record of every card discovered.
- [ ] Optional: small walkable town hub per region instead of a menu (GB flavor). Keep the node map for paths.

### Phase 6 — Content expansion (≈6–8 weeks)
- [ ] Regions 2–4 (Future, Fracture, Inverted): ~20 cards each, 3 trainers + 1 elite + 1 leader each, 3–4 events each, region relics.
- [ ] Leaders with signature mechanics (e.g. Inverted Age leader: low-wins rule for the whole duel).
- [ ] Final Boss: multi-phase duel that combines all four mechanics.
- [ ] ~25 relics total, ~15 events total.
- [ ] Card upgrades for every card.
- [ ] Balance pass using bot simulations + playtests.

### Phase 7 — Meta-progression & polish (≈4 weeks)
- [ ] Ascension levels (stacking difficulty modifiers).
- [ ] Unlocks: new cards enter pools after milestones; album completion rewards.
- [ ] Multiple starter decks / villain characters (Slay the Spire-style characters).
- [ ] Art pass (card frames, per-region palettes), VFX, screen shake, card juice.
- [ ] Settings (audio, text speed), controller support, tutorial duel.
- [ ] Export builds and a store page (if desired).

---

## Part 6 — Suggested order of the next 5 sessions

1. Fix bugs 1, 4, 5 (scores, ability crash, play button) → duel ends correctly.
2. Add end-of-duel panel + restart; clean debug visuals; commit.
3. Create `CardData` / `DuelState` / `DuelRules` and move compare + recompute + scoring into them.
4. Install gdUnit4; write the first 6 rules tests.
5. Point `battle.gd` at the new model; delete the dead methods.

---

## Part 7 — Updates needed to `plan.md`

- Move **shops, rest sites, events, relics** from "Out of Scope" into MVP. They are the core of the Slay the Spire half.
- Replace "free-roam within region" with "branching node map per region (+ optional town hub)". Free-roam and node maps conflict.
- Replace "lose a duel → run ends" with the 3-hearts rule.
- Record the tie rule (no point, no ability) and the empty-deck loss rule.
- Remove gold; describe the shop as free picks.
- Record the Part 2 decisions in place of the TBD list.
- Shrink MVP to **1 region vertical slice** before committing to 4.
