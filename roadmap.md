# Deficiency Audit & Roadmap

**Target:** a roguelike card game that combines three influences:

| Influence | What we take from it |
|---|---|
| **Duel for Cardia** | The duel itself: simultaneous face-down plays, a visible row of past skirmishes, the *loser's* card ability triggering, and abilities that rewrite past or future skirmishes. |
| **Slay the Spire** | The run: choose-1-of-3 card rewards, shops (Blitz-style free picks), rest sites, elites, events, passive run relics, permadeath, ascension-style difficulty. |
| **Pokémon TCG (Game Boy)** | The world and its feel: each region is a building you walk around in, talking to NPCs; themed regions with trainers and a master/leader, dialogue before duels, booster packs as rewards, a card album/collection, deck building between fights. |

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
              Region hall (one walkable building, handheld-RPG style; layout generated per visit)
              NPCs: 3 Trainers · 1 Elite (optional) · Merchant · Rest fountain · 2 Strangers (events)
              Gate at the back opens after the 3 trainers → Warden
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
  HallGenerator.gd    seeded hall layout per region (NPC placement, gate, pathfinding)
scenes/
  duel/   DuelScene, CardView, HandView, SkirmishRowView, DeckView
  run/    WorldMap, Hall, RewardScreen, Shop, Rest, Event, DeckEditor, PackOpening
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

> **Build status (agent pass, 2026-12-13):** Phases 0–5 are implemented, and most of Phase 6 and part of Phase 7.
> The old prototype (`scenes/battle`, `scenes/card`, `scenes/deck`, `scenes/hand`, SignalBus) was **replaced** rather than patched; it is still in git history.
> See "How to run" at the end of this part.

### Phase 0 — Stabilize ✅ (by replacement)
- [x] Fix bugs 1–12 above. *Deviation: the old battle/card/deck code was deleted and rebuilt on the new core, so each bug is gone by design (derived scores, data-driven abilities, Play button only enabled with a card placed, no re-drag of played cards).*
- [x] Commit or discard the in-progress changes to `card_abilities.gd` / `deck.json`. *Their 10 cards became the starter deck in `data/cards.json` (now named: Tick, Stalemate, Second Wind, Unwinder, Steady Hand, Sap, Rally, Shift, Erosion, Silence). The brainstorm list fed the ability primitives.*
- [x] Remove debug coloring/state labels from cards.
- [x] Add a "Duel Over: You Win / You Lose" panel (Continue routes back into the run).

### Phase 1 — Core refactor ✅
- [x] `CardDef`, `CardInstance`, `DuelState`, `SkirmishRecord`, `DuelRules`, `EffectResolver` as pure logic in `core/`.
- [x] Card data as JSON with the new schema + loader (`data/*.json`, `core/game_data.gd`). *Deviation: JSON instead of `.tres` resources; easier to hand-edit and diff.*
- [x] `scenes/duel/duel.gd` only calls `DuelRules` and renders state/log.
- [x] `CardView` separate from data.
- [x] Tests: a small self-written headless runner (`tests/run_tests.gd`) instead of gdUnit4. 39 tests: rules, effects, data validation, map, run, shop, events, AI.
- [x] Separate player and NPC decks (trainer decks in `data/trainers.json`).

### Phase 2 — The real duel ✅
- [x] Simultaneous play: the player places a card face-down; the AI commits without seeing it; both cards flip (reveal animation).
- [x] Phase banner (Choose / Ready / Resolving / Duel over) + Rules overlay.
- [x] Effective power shown on every card (green buffed / red debuffed); rewritten skirmishes flash; "inverted" / "rewritten" tags.
- [x] Point tokens (star + YOU/FOE/TIE) rendered from derived results.
- [x] NPC AI with profiles `random`, `greedy`, `tactical`, `cautious` (simulates every card against every possible reply).
- [x] SFX (slash / enemy_attack / block / axe / click) and looping music.

### Phase 3 — Ability engine + card set ✅ (targeting UI deferred)
- [x] Triggers `Lose` (default), `Win`, `Reveal`; optional conditions (`won_prev`, `lost_prev`, `behind`, `ahead`); resolution order documented in `core/duel_rules.gd`.
- [x] Effect primitives: `modify_power`, `set_power`, `reset_power`, `swap_power`, `set_result`, `invert`, `draw`, `mill`, `discard`, `modify_threshold`, `win_ties`, `negate_next`, `hand_power`, `copy_opponent`, `win_duel`, `delayed`. Targets: `this`, `prev`, `next`, `best`, `all_past`, `all`.
- [ ] Targeting UI. *Deviation: "any skirmish" effects **auto-target** the skirmish that helps the owner most (`EffectResolver.best_target`). A manual targeting UI is still open.*
- [x] Ability text auto-generated from data (`core/card_text.gd`).
- [x] **74 cards**: 10 starters, 8 neutral, ~14 per region × 4, 2 boss cards.
- [x] AI simulates candidate plays through `DuelRules`.
- [x] Bot-vs-bot balance script: `tests/balance_sim.gd`.
- *Added rule:* `Reveal:` abilities trigger before the comparison (a few cards only). Lose/Win still follow the locked rule (loser triggers; ties trigger nothing).
- *Added rule:* drawing for yourself via an ability is optional (stops at an empty deck); forcing your **opponent** to draw, and the end-of-skirmish draw, can deck a side out.

### Phase 4 — Run loop: vertical slice ✅
- [x] `Game` autoload (run, meta, saving, scene flow), seeded RNG everywhere (`RngUtil`).
- [x] Title → New Run → starter deck (also Continue, Quick Duel, How to Play, Album).
- [x] ~~`MapGenerator` branching node map~~ **Replaced (2026-12-14) by `HallGenerator` + `scenes/run/hall.tscn`:** each region is one building. Walk with arrows/WASD (or click someone), talk with Space/E. 3 trainers, 1 optional elite, merchant, rest fountain and 2 strangers are placed on random slots; the Warden waits behind a gate that opens once all 3 trainers are dueled. You can't leave until the Warden is beaten. Any NPC can be used once.
- [x] Reward screen: choose 1 of 3 (or skip), with a flip-in reveal.
- [x] Deck view from the header on every run screen. Deck size enforced: min 8 for removal, max 15 (+relics).
- [x] Blitz-style shop (3 free picks from 3 cards / relic / remove / upgrade / heal), Rest (heal or upgrade), 6 events.
- [x] 10 relics.
- [x] Hearts (3), losing a duel costs 1; losing to a Warden or the boss means retrying it; run-over and victory screens.
- [x] Save/continue run (`user://run_save.json`, saved after every room).

### Phase 5 — World & handheld-RPG feel ✅ (town hub not done)
- [x] World map with 4 regions in any order; each conquered region gives every later enemy +2 upgraded cards.
- [x] Trainer data: name, title, pixel portrait, intro/defeat/victory lines, deck, AI profile.
- [x] Typewriter dialogue box.
- [x] Duel intro via dialogue + "Duel!" banner.
- [x] Reward reveal animation. *Simplified: cards flip in one by one; no separate booster object.*
- [x] Card Album (persistent across runs, `user://meta.json`).
- [ ] Walkable town hub (optional) – not done.

### Phase 6 — Content expansion (mostly ✅)
- [x] Regions 2–4 with cards, 4 trainers + 2 elites + 1 Warden each.
- [x] Wardens with signatures (Inverted Age: whole duel inverted; Future: wins ties; Past: extra hand card).
- [x] Final boss (Aeon, first to 4, 12 hand-picked rares + 2 boss cards). *Not multi-phase yet.*
- [ ] ~25 relics / ~15 events: currently 10 relics, 6 events.
- [x] Card upgrades for every card (default +1 power; some cards have custom upgrades).
- [x] First balance pass with `tests/balance_sim.gd` (see notes below). Human playtesting still needed.

### Phase 7 — Meta-progression & polish (partial)
- [x] Ascension 1–5, unlocked one at a time by winning (selector on the title screen).
- [ ] Unlocks / album rewards.
- [ ] Multiple starter decks / villains.
- [ ] Art pass. *Cards use the existing 16x16 tiles as art and the pixel font.*
- [~] Settings: music toggle only.
- [ ] Export builds.

### How to run
- **Play:** open the project in Godot 4.6 and press Play (main scene `res://scenes/run/title.tscn`).
- **Tests:** `godot --headless --path . --script res://tests/run_tests.gd` (exit code = number of failures).
- **Balance report:** `godot --headless --path . --script res://tests/balance_sim.gd -- 40 0 progress` (duels per trainer, regions cleared, model a mid-run deck).
- **Autopilot (plays a whole run through the real UI):** `godot --headless --path . -- --autopilot --seed=7`. Add `--shots=DIR` (and drop `--headless`) to save a screenshot of every screen.
- **Preview a screen:** `godot --path . -- --preview=shop` (event, shop, rest, reward, duel, map, world, run_end).

### Balance notes (tactical AI on both sides, mid-run decks, 40 duels per trainer)
Player win rate: trainers ~83%, elites ~56%, Wardens ~41%, boss ~35%. Outliers to look at: Future trainers are easy (~85–95%), and the Fracture and Inverted Wardens are hard (~20–30%). Autopilot full runs: roughly 1 in 6 wins, about half reach region 3+. Humans will play differently: tune from playtests.

---

## Part 6 — Suggested next sessions (updated after the build pass)

1. Playtest a full run by hand; note confusing moments in the duel UI.
2. Manual targeting for "any skirmish" abilities (currently auto-targeted).
3. Balance: Future region up, Fracture/Inverted Wardens down; tune using `tests/balance_sim.gd`.
4. More relics/events (target ~25 / ~15) and a multi-phase final boss.
5. Card art pass (replace tile icons) and an export preset.

---

## Part 7 — Updates needed to `plan.md`

- Move **shops, rest sites, events, relics** from "Out of Scope" into MVP. They are the core of the Slay the Spire half.
- Replace the node-based region map with "one walkable building per region, with NPCs to talk to" (done in code).
- Replace "lose a duel → run ends" with the 3-hearts rule.
- Record the tie rule (no point, no ability) and the empty-deck loss rule.
- Remove gold; describe the shop as free picks.
- Record the Part 2 decisions in place of the TBD list.
- Shrink MVP to **1 region vertical slice** before committing to 4.
