# Data file schemas (assets/data/)

All files: JSON, snake_case keys, loaded with `DataLoader.load_json(path)`
(returns null if missing/invalid; JSON numbers load as floats). Each file has a
top-level `schema_version` (int); bump it on a breaking schema change.

Big values (costs, damage, gold) are decimal STRINGS of digits so they stay
exact beyond int64 and parse with `BigNumber.from_string`. Decimal factors are
decimal strings such as "1.1" for `BigNumber.multiply_decimal`.

STATUS: all files hold PROVISIONAL balance, calibrated in stories 003 to 005
against the brief's hypotheses; measurements and gaps are in `balance_notes.md`.
`Combat` (`src/core/combat.gd`) reads the curves and builds one `Companion`
(`src/core/companion.gd`) per roster entry. `Combat.from_data` rejects a file with
the wrong `schema_version` or an invalid value and the main screen then shows the
error instead of the game. `BossFight.from_data` (`src/core/boss_fight.gd`) does the
same for `boss_curves.json`.

## companions_roster.json

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | Currently 2 (2 added cost, cadence and tiers). `Combat` refuses any other value. |
| `companions` | array of object | yes | One entry per companion (8 in the MVP), in display order. |
| `companions[].id` | string | yes | Unique stable id; the key used in `GameState.companion_levels`. Renaming one orphans the saved level. |
| `companions[].name` | string | yes | Display name (French). |
| `companions[].color` | hex colour string (`"#rrggbb"`) | no | Colour of the companion's sphere and balls on the main screen (story 009, display only). Read by `CompanionOrbs`, not by `Combat`: absent or invalid gives a neutral grey and never breaks the load. |
| `companions[].base_cost` | digit string (gold) | yes | Gold cost of level 1. |
| `companions[].base_damage` | digit string (damage per attack) | yes | Damage at level 1, before tiers. |
| `companions[].cost_growth` | decimal string (unitless factor) | no | Per-level cost multiplier. Default when absent: `cost_growth` of core_curves.json. |
| `companions[].attack_interval_seconds` | number (seconds, >= 0.001) | yes | Time between two automatic attacks; resolution 1 ms in the power formula. |
| `companions[].click_share` | decimal string from `"0"` to `"1"` included (unitless fraction of this companion's damage per second) | no, but all or none | Part of this companion's damage per second added to a click (story 015, `design/economy-rework.md` "Clic"). Read with schema 2, no version bump. Every companion must have it or none: a mix makes `Combat` refuse the roster. When all have it, the click uses the formula below and `click_companion_power_factor` is no longer required (and ignored if present). Absent everywhere: the former factor formula. Values in file since story 023, in roster order: "0.4", "0.34", "0.3", "0.26", "0.22", "0.18", "0.13", "0.08" (why: `balance_notes.md`, "Active play value"). |
| `companions[].tiers` | array of object | yes | Level tiers, may be empty. |
| `companions[].tiers[].level` | integer >= 2, strictly increasing | yes | Level at which the tier applies. |
| `companions[].tiers[].damage_multiplier` | decimal string (unitless factor > 0) | yes | Multiplies the companion's damage from that level on; tiers stack by product. |
| `awakening` | object | no | Companion awakening (story 016, `design/economy-rework.md` "Éveil"), read by `AwakeningRules` with schema 2, no version bump. Absent: no threshold, levels are free. The real file has the block since story 017, which brings the "Éveiller" button (without it the player would stay blocked at the first threshold); `real_data_test.gd` pins it. Present: every key below is required, and an invalid block makes `Combat` refuse the roster. |
| `awakening.thresholds` | array of integers from 1 to 100000, strictly increasing, at most 100 (levels) | yes | Levels at which every companion stops: it can buy no level past the next threshold it has not awakened until the player pays the awakening, in order. Design value: `[200, 300, ..., 1000]`. Past the last one, levels are free again. |
| `awakening.self_multiplier` | decimal string (unitless factor > 0) | yes | Multiplies the damage of the awakened companion, once per awakening. Design value: `"3.4"`. |
| `awakening.squad_multiplier` | decimal string (unitless factor > 0) | yes | Multiplies the damage of EVERY companion, once per counted awakening of any companion. Design value: `"2.10"`. |
| `awakening.squad_until_threshold` | integer >= 0 (level) | yes | Only awakenings at a threshold <= this level count for the squad multiplier. Design value: `600` (thresholds 200 to 600). |
| `awakening.cost_level_multiplier` | decimal string (unitless factor > 0) | yes | Awakening cost = `floor(this * cost_of_level(threshold))` in gold. Design value: `"10"`. |

Formulas (exact BigNumber, level L >= 1, level 0 = not bought, deals 0):

- Cost of level L: `floor(base_cost * cost_growth^(L-1))`.
- Damage per attack at level L: `floor(base_damage * L * product of damage_multiplier
  of every tier with tier.level <= L)`. One floor, after the whole product.
- With an `awakening` block, damage per attack at level L, with `a` awakenings of the companion
  and `A` counted awakenings of the squad (sum over companions of their awakenings at thresholds
  <= `squad_until_threshold`): `floor(base_damage * L * tiers * self_multiplier^a *
  squad_multiplier^A)`, still one floor. Saved in `GameState.companion_awakenings` (id -> count).
- Damage per second at level L: `floor(damage per attack / attack_interval_seconds)`.
- Companion power (click formula input): sum of the damage PER SECOND of the bought
  companions. Per second rather than per attack because companions attack at
  different intervals: it measures what they really add to the fight, so a fast
  weak companion and a slow strong one with the same output feed the click equally.
  `click_companion_power_factor` is therefore a share of DPS.
- Click with `click_share` on every companion: `click_damage_base + floor(sum over bought
  companions of click_share_i * dps_i)`, where `dps_i` is the companion's damage per second
  above (already floored, no talents). ONE floor over the whole sum, exact: the shares are
  brought to a common power of ten, summed, divided once. Example: two companions of 1 dps with
  shares "0.5" and "0.5" add 1, not 0. A roster with no companion has no share and keeps the
  factor formula.

## core_curves.json

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | Currently 3 (2 added the combat keys below; 3 added the `offline_*` keys). `Combat` reads 2 and 3 and refuses any other value, because 3 only added keys it does not read; `OfflineIncome` requires 3, so the game stops on a version 2 file. |
| `cost_growth` | decimal string (unitless factor) | only if a companion has no own `cost_growth` | Default per-level cost multiplier (1.08 = +8% per level). Value in file: "1.08". |
| `enemy_hp_base` | digit string (HP) | yes | HP of the stage-1 enemy. Value in file: "36" (story 023; "24" in story 020). |
| `enemy_hp_growth` | decimal string (unitless factor >= 1 recommended) | exactly one of `enemy_hp_growth` and `enemy_hp_segments` | Per-stage HP multiplier. HP(stage) = floor(`enemy_hp_base` * growth^(stage-1)), exact, never below 1. It is one segment from stage 1 (see `enemy_hp_segments`). Not set in the file since story 020 (it was "1.325"); the test fixtures still use it. |
| `enemy_hp_segments` | array of object, not empty | exactly one of `enemy_hp_growth` and `enemy_hp_segments` | HP growth by stages (story 015, `design/economy-rework.md` "PV par paliers"). Read with schema 2 or 3, no version bump. Both keys together, or neither, make `Combat` refuse the file. Value in file since story 023: 1.3159 from stage 1, 1.3424 from 100, then, unchanged since story 020, 1.38 from 150, 1.40 from 190, 1.27 from 205, 1.6 from 211 (why: `balance_notes.md`, "Economy calibration" and "Active play value"). |
| `enemy_hp_segments[].from_stage` | integer, first entry 1, strictly increasing, at most 100000 | yes | First stage of the segment. The cap (`Combat.MAX_SEGMENT_FROM_STAGE`) is a load-time safety bound, not balance: each anchor is computed at load. |
| `enemy_hp_segments[].growth` | decimal string (unitless factor) | yes | Per-stage HP multiplier of the segment. |
| `gold_per_kill_base` | digit string (gold) | yes | Gold for killing the stage-1 enemy. Default in file: "3". |
| `gold_per_kill_growth` | decimal string (unitless factor) | yes | Per-stage gold multiplier. Gold(stage) = floor(`gold_per_kill_base` * growth^(stage-1)), exact. Value in file: "1.28". |
| `click_damage_base` | digit string (damage per click) | yes | Click damage before any companion share. Default in file: "1". |
| `click_companion_power_factor` | decimal string (unitless fraction of companion power) | only if no companion has a `click_share` | Share of total companion power (damage per second) added to a click: click = base + floor(power * factor). "0.1" = 10%. Companion power is 0 until companions are bought. Not set in the file since story 023 (every companion has a `click_share`); it was "0.1". The test fixtures still use it. |
| `autosave_interval_seconds` | number (seconds, > 0) | no | Period of the main screen autosave. If missing or not a positive number the code uses 10 (constant `FALLBACK_AUTOSAVE_SECONDS` in `src/ui/main_screen.gd`). Value in file: 5. |
| `offline_efficiency` | decimal string (unitless fraction) | yes | Share of what the companions would earn by farming the current stage that an absence pays. See the formula below. Value in file: "0.1". |
| `offline_max_hours` | number (hours, > 0) | yes | Cap of the absence time counted (brief: 12 h). Value in file: 12. |
| `offline_min_seconds` | number (seconds, >= 0) | yes | An absence shorter than this earns nothing and shows no message, so that reloading the page does not open it each time. Set it to 0 to see the message on any return. Value in file: 60. |
| `balance_version` | integer >= 0 | no, default 0 | Current version of the balance (stories 020 and 023, read by `BalanceNotice`, not by `Combat`). When it differs from `PermanentState.balance_seen`, a player whose stage record is above the `min_stage` of that version's entry in `balance_notices` sees its message once, after the return message and the talent tree message; a record at or under it is recorded as seen without a message. Only the entry of the current version is shown: a player who missed an older version reads the newest text only. 0 or absent: never a message. Raise it by 1 at the next rebalance a player would notice, and add its entry. A present value that is not an integer >= 0 stops the game with an error. Value in file: 2. Saved field: `balance_seen` (int, default 0) in the permanent save, added in version 7; an older save has 0. |
| `balance_notices` | array of object | required when `balance_version` > 0 (it must hold the entry of that version) | One entry per balance version (story 023). Every entry is checked at load. In file: version 1 (story 020, `min_stage` 150, high stages tougher) and version 2 (story 023, `min_stage` 10, the click counts more early and some monsters are tougher). |
| `balance_notices[].version` | integer >= 1, distinct | yes | The balance version the entry belongs to. |
| `balance_notices[].min_stage` | integer >= 0 | yes | The message is for stage records strictly above this stage. 10 = the first boss was beaten. |
| `balance_notices[].title` | non-empty string | yes | Title of the message window, in French; shown through `tr()`. |
| `balance_notices[].text` | non-empty string | yes | Text of the message, in French; shown through `tr()`. A non-breaking space goes before the colon so that it never starts a line. |

Offline gold (`OfflineIncome`, `src/core/offline_income.gd`), granted once at startup:

- Counted seconds = min(now - `GameState.last_saved_unix`, cap), cap = `offline_max_hours` * 3600, or the
  `offline_cap_hours` talent ("Longue veille", story 019) when higher.
- Gold = floor(companion power * counted seconds * Gold(stage) / HP(stage) *
  `offline_efficiency` * talent factor), exact. Stage is `GameState.stage`; Gold and HP are
  those of the normal enemy of that stage, even on a boss stage. Companion power is the
  bare sum; the talent factor comes from the `offline_gold` talents only. Only gold changes.
- No gain when the saved time is unknown, when the elapsed time is zero or negative
  (clock moved back), when it is below `offline_min_seconds`, or with no companion.

Saved field: `last_saved_unix` (int, Unix seconds, default 0 = unknown) in the game save,
stamped by `SaveManager` on every game save and cleared by `GameState.reset()`. The game
save has no version number: an older save has no such key, loads with 0, stays valid and
earns nothing on its first return. A negative, non-numeric or absurd value also gives 0.

Enemy HP with segments `{from_stage f_k, growth g_k}` (the scalar is the single segment
`{1, enemy_hp_growth}`): `HP(s) = max(1, floor(A_k * g_k^(s - f_k)))` for the last segment k with
`f_k <= s`, where `A_1 = enemy_hp_base` and `A_(k+1) = floor(A_k * g_k^(f_(k+1) - f_k))`. The
anchors `A_k` are computed once when the file is loaded, exact. Junction: `HP(f_(k+1))` is still
reached with `g_k` (it equals `A_(k+1)`), and `HP(f_(k+1) + 1)` is the first value with
`g_(k+1)`, so the curve never jumps or drops at a junction. Example, base 10, segments
`{1, "2"}` and `{4, "3"}`: HP(4) = 80, HP(5) = 240.

Growth factors are applied exactly as floor(base * numerator^n / 10^(scale*n)) by
`GrowthCurve` (`src/core/growth_curve.gd`), not by repeated truncation, so the
value at stage N does not depend on the earlier stages' rounding. Companion
levels are read from `GameState.companion_levels`; ids absent from the roster are
ignored.

## boss_curves.json

All keys are required. An invalid or missing file stops the game on the main screen
error, like the two files above.

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | Currently 3 (2 replaced `boss_hp_base` and `boss_hp_growth` by `boss_hp_multiplier`; 3 added `auto_challenge_margin`). `BossFight` refuses any other value. |
| `boss_every_stages` | integer >= 2 | yes | A stage S is a boss stage when `S % boss_every_stages == 0`. Must be >= 2 so that a fallback can never reach a stage below 1 or another boss stage. Value in file: 10. |
| `timer_seconds` | number (seconds, > 0) | yes | Length of the countdown of one boss fight; it starts when the fight begins. The `boss_timer` talent ("Sursis", story 019) adds to it. Value in file: 30. |
| `boss_hp_multiplier` | decimal string (unitless factor) | yes | Boss HP(S) = floor(enemy HP of stage S * `boss_hp_multiplier`), exact (`multiply_decimal`), never below 1. Value in file: "20". |
| `boss_gold_base` | digit string (gold) | yes | Base of the boss gold curve. Boss gold(S) = floor(`boss_gold_base` * `boss_gold_growth`^(S-1)), exact. Replaces the normal kill gold on a boss stage. Value in file: "15". |
| `boss_gold_growth` | decimal string (unitless factor) | yes | Per-stage multiplier of boss gold. Value in file: "1.30". |
| `auto_challenge_margin` | decimal string (unitless factor >= 1 recommended) | yes | Safety margin of "Défi automatique": the estimated damage must cover boss HP * this factor. Without it, a narrow estimate fails attempt after attempt. Value in file: "1.2". |

Retry rule (story 004, implemented by `FloorManager`): FARM MODE AND CHALLENGE. When
the countdown runs out the player falls back to the previous stage (boss at stage 10
-> stage 9) in farm mode: a kill grants gold and respawns an enemy of the same stage,
with no stage advance, for as long as the player wants. The "Défier le boss" button,
shown only in farm mode, leaves it and starts the boss of the next stage at full HP
with a full countdown; failing again returns to farm mode. The "Abandonner le boss"
button, shown only during a boss fight, counts as a failed fight. With the "Défi automatique"
setting (off by default) a kill in farm mode does the same by itself, but only when
the estimated damage covers the boss: (companion damage per second + measured click
damage per second) * `timer_seconds` >= boss HP * `auto_challenge_margin`. Otherwise
the player keeps farming.

Saved fields: `farming` (bool, default false) in the game save, kept across a reload
and cleared by `GameState.reset()`; in the permanent save (since version 3), `auto_challenge`
(bool, default false), a preference that survives run resets, and `boss_hint_shown`
(bool, default false), set when the message of the first failed boss is shown, so it
appears only once per player. Older saves load with these at false. If a loaded save says farming but the next stage is not a boss
stage (the boss data changed), `FloorManager` clears the flag. Nothing about a
running fight is saved: loading a save on a boss stage starts the boss at full HP with
a fresh countdown.

A stage counts as reached (`GameState.max_stage_reached`, the score) as soon as its
fight begins, boss included; a fallback never lowers it.

## skills.json

Loaded by `SkillManager` (`src/core/skill_manager.gd`), one `Skill`
(`src/core/skill.gd`) per entry. An invalid or missing file stops the game on the main
screen error, like the files above.

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | Currently 1. `SkillManager` refuses any other value. |
| `skills` | array of object | yes | Exactly one skill per effect (3 in the MVP), in display order. |
| `skills[].id` | string | yes | Unique stable id; the key used in `GameState.skill_timers`. Renaming one drops its saved timers. |
| `skills[].name` | string | yes | Display name (French). |
| `skills[].effect` | string | yes | `burst`, `damage_multiplier` or `gold_multiplier`. |
| `skills[].dps_seconds` | decimal string (seconds, > 0) | `burst` only | Seconds of damage dealt at once, see the formula below. Value in file: "6". |
| `skills[].multiplier` | decimal string (unitless factor > 1) | the two buffs only | `damage_multiplier`: factor on all damage dealt. `gold_multiplier`: factor on the gold of kills. Values in file: "1.5" and "1.5". |
| `skills[].duration_seconds` | number (seconds, > 0) | the two buffs only | How long the effect lasts. Values in file: 15 and 20. |
| `skills[].cooldown_seconds` | number (seconds, > 0, >= duration) | yes | Time from activation until the skill is ready again; it includes the duration. Values in file: 60, 90 and 120. |

Effects (exact BigNumber, applied by `FloorManager`):

- Burst damage = floor((companion power + click damage) * `dps_seconds`), dealt at once,
  both terms with their talents. The click term keeps it useful before the first companion,
  and companion power makes it scale up to the bosses. It is multiplied by the damage buff
  when that runs.
- The damage buff applies to clicks, companion attacks and the burst, and always adds at
  least 1 damage per hit: floor(1 * 1.5) would leave the smallest hits untouched. The
  gold bonus applies to the gold of normal kills and boss kills.
- While the damage buff runs, the DPS line, its tooltip and the click damage on screen
  show the buffed values. The DPS of each companion in the panel stays buff-free.
- Offline gold (`OfflineIncome`) uses neither buff. `FloorManager.can_beat_next_boss`
  ignores both too: "Défi automatique" does not count on a temporary buff.

Cooldown modifier: `SkillManager.set_cooldown_modifier(factor)` scales every cooldown
started afterwards, for the talents of story 006. Default 1.0, never below the duration.
Not saved. No talent uses it for now (story 006). Story 018 talents act per skill instead, through
`skill_unlock` and `skill_mod` (see talents.json schema 2): `SkillManager.effective_amount`,
`effective_duration` and `effective_cooldown` give the values in use.

Time: timers count game time fed to `SkillManager.tick`, cut to 5 s per call
(`MAX_TICK_SECONDS`, same bound as the companions and the boss countdown), so skills stop
when the game stops:

- Tab in the background: a hidden tab runs no frames (measured in story 004b), so
  cooldowns and running buffs are PAUSED, with no catch-up. On return, the first frame
  credits at most 5 s. This return itself was reasoned from the code, not measured in a
  browser.
- "Bon retour !" panel: `_process` stops ticking and skill presses are ignored until it
  is closed.
- Absence: no recharge. A cooldown resumes where it stopped.

Saved field: `skill_timers` in the game save (object, default empty), id ->
`{"cooldown_left", "active_left"}` in seconds, only for skills that are not ready. So
reloading the page does not refill the skills and a running buff survives it. An older
save has no such key and loads with every skill ready. A malformed entry is dropped,
unknown ids are ignored, and values are cut to the current data. As saves happen every
`autosave_interval_seconds`, a reload can lose up to that much of a timer in either
direction. The game save has no version number, so none was bumped.

## talents.json

Loaded by `TalentTree` (`src/core/talent_tree.gd`). An invalid or missing file stops the
game on the main screen error, like the files above.

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | 1 (the flat format below, the real file until story 019) or 2 (the tiered format, see "Schema 2" below; the real file since story 019). `TalentTree` refuses any other value; the version picks the reader. |
| `stages_per_point` | integer >= 1 | schema 1 only | One talent point every this many stages reached. Value in file: 5 (brief). |
| `branches` | array of object | yes | Branches in display order (3 in the MVP), one column each. |
| `branches[].id` | string | yes | Unique stable id. |
| `branches[].name` | string | yes | Display name (French). |
| `nodes` | array of object | yes | The nodes (15 in the MVP). |
| `nodes[].id` | string | yes | Unique stable id; the key used in `PermanentState.talents`. Renaming one drops the purchase and gives its points back. |
| `nodes[].branch` | string | yes | Id of its branch. |
| `nodes[].name` | string | yes | Display name (French). |
| `nodes[].cost` | integer >= 1 (talent points) | yes | Points it costs. |
| `nodes[].requires` | array of string | no, default [] | Ids of the nodes to buy first, ALL of them. They must come earlier in the file and in the same branch, so no cycle is possible. The longest chain above a node gives its row on screen. |
| `nodes[].effect.stat` | string | yes | `click_damage` (damage of a click), `companion_damage` (damage of the companions' attacks), `gold` (gold of every kill, boss kills included) or `offline_gold` (gold of an absence). |
| `nodes[].effect.percent` | integer >= 1 (percent) | yes | Bonus added to that stat. |

Points (`TalentTree`):

- Earned = floor(`PermanentState.best_stage_record` / `stages_per_point`). A stage counts as
  reached as soon as its fight begins, like the score.
- Spent = sum of the current `cost` of the bought nodes. It is derived, not stored: a
  retuned cost applies to old saves at once, and a reset gives back exactly what is spent.
- Available = max(earned - spent, 0). If a retuned cost puts spent above earned, nothing can
  be bought until a reset.
- A node can be bought when all its `requires` are bought and available >= `cost`.
- The reset is free, possible at any time, and removes every bought node.

Effects (exact BigNumber, applied by `FloorManager`, offline gold by `OfflineIncome`):

- The percentages of a stat add up: two nodes of +10% give +20%, not +21%.
- Value with talents = floor(value * (1 + sum of percentages / 100)), and at least value + 1,
  the same minimum as the damage buff: a bonus must not round to nothing on a small value.
- Click: applied to the whole click damage (base + companion share). The share itself stays
  based on the companions' power WITHOUT their talents.
- Companions: applied to each attack, to the DPS of the companion panel and to the DPS line.
- Gold: applied to the gold of a kill, before the gold bonus of the skills.
- Skill buffs multiply the result: damage = floor(floor(base * talents) * buff). The talent
  and buff minimums of +1 stack on the smallest hits.
- `FloorManager.can_beat_next_boss` counts the talents, as they are permanent.
- The burst of "Gros coup" (`SkillManager.burst_damage`) reads the click damage and the
  companion power from `FloorManager`, so it gets both talents.
- `OfflineIncome` gets `offline_gold` only, multiplied into the formula above; `gold` does
  not apply to an absence. Its factor has no minimum of +1.

Saved fields, in the permanent save (version 4): `talents` (id -> rank, 1 for a bought node;
ids unknown to the data are kept and ignored) and `best_stage_record` (int, default 0), the
highest `GameState.max_stage_reached` ever seen, never lowered. The record is needed because
`GameState.reset()` sets `max_stage_reached` back to 1 while the talents survive: without it
the available points would go negative. An older save has no record and starts from the
`max_stage_reached` of the game save at the first query. The field `talent_points` is still
read and written so older saves keep their value, but nothing uses it since version 4.

### Schema 2 (story 018, `design/talent-tree-v2.md`)

A schema 1 file reads as a schema 2 tree with one open-ended band, one tier open at 0, no
exclusive group, `tree_version` 0 (no versioning: nothing is ever refunded) and one `stat` effect
per node, so the real file keeps working unchanged. Schema 2 replaces `stages_per_point` and
`nodes[].effect` by:

| Key | Type | Required | Meaning |
|---|---|---|---|
| `tree_version` | integer >= 1 | yes | Raise it when the tree changes so much that old purchases make no sense: every point is handed back once (see "Version" below). |
| `stage_point_bands` | array of object | yes | `{"up_to": stage, "stages_per_point": n}` in increasing `up_to`, the last band without `up_to`. Design values: `[{"up_to": 100, "stages_per_point": 5}, {"stages_per_point": 20}]`, 20 points at stage 100, 25 at 200. |
| `tier_thresholds` | array of integer | yes | Points spent in a branch that open each tier, increasing, the first one 0. Design values: `[0, 2, 4, 8, 12]`. |
| `reset_cooldown_seconds` | integer >= 0 (seconds) | no, default 3600 | Real-time wait between two resets. |
| `nodes[].tier` | integer, 1 to the number of thresholds | yes | Tier of the node. |
| `nodes[].exclusive_group` | non-empty string | no | At most one node of a group is bought (the summits). |
| `nodes[].effects` | non-empty array of object | yes | Each `{"type": ..., keys}`; types and keys below. |

Effects (every key required; "factor" is a decimal string > 0, "int" a whole number >= 1):

| `type` | Keys | Applied (stories 018 and 019) |
|---|---|---|
| `stat` | `stat`, `percent` (int) | percentages of one stat add up; stats below |
| `skill_unlock` | `skill` (skills.json id) | the skill is locked until a node unlocking it is bought |
| `skill_mod` | `skill`, `field` (`amount`, `duration_seconds` or `cooldown_seconds`), `value` (factor for `amount`, number > 0 otherwise) | replaces the skills.json value; last bought node in file order wins |
| `skill_passive` | `skill`, `multiplier` (factor) | the skill is passive: its effect runs all the time at `multiplier`, it cannot be activated and has no timer, a running one stops; its `skill_mod` are ignored ("Instinct de meute" cancels "Frénésie durable" and "ardente"). `SkillManager.is_passive` |
| `rhythm` | `clicks` (int), `dps_seconds` (factor), `min_gap_seconds` (number >= 0) | every `clicks` player clicks, a free burst of `dps_seconds` seconds of damage (formula of "Gros coup"), never twice within `min_gap_seconds` of game time; a full count waits for the gap and fires on the first click after it. The last bought rhythm in file order wins (Virtuose replaces Rythme). The count and the gap are NOT saved. `FloorManager.set_rhythm` |
| `boss_timer` | `seconds` (number > 0) | added to every boss countdown that begins afterwards; counted by "Défi automatique". `BossFight.set_bonus_seconds` |
| `offline_cap_hours` | `hours` (number > 0) | the offline cap becomes the higher of this and `offline_max_hours`. `OfflineIncome.set_talent_cap_hours` |
| `synergy` | `percent_per_companion`, `level`, `max_percent` (ints) | every companion gets min(percent x companions at `level` or above, max) percent, recomputed live. `FloorManager.synergy_percent` |
| `champion` | `percent` (int) | the companion with the highest damage per second now (awakenings in, talents out; first in roster order on a tie) gets that percent more; it follows level and awakening changes. `FloorManager.strongest_companion_id` |
| `loot_shift` | `from`, `to` (rarity ids), `weight` (int) | moves `weight` from one rarity to the other in every boss tier, never more than `from` has (a weight of 0 stays 0, nothing goes negative, the sum is unchanged). `LootTable.set_weight_shifts`, only with an inventory |

Stats of a `stat` effect (schema 1 and 2): `click_damage`, `companion_damage`, `gold`, `offline_gold` (as schema 1),
and since story 019 `boss_damage` and `crit_chance` (summed with the items of the same stat, see items.json),
plus four talent-only stats:

| Stat | Effect |
|---|---|
| `click_share` | The share of the companions in a click (the part above `click_damage_base`) times 1 + percent / 100: 70 gives x1.7 ("Frappe alliée", 50 before story 023). The base is untouched. |
| `attack_speed` | The attack timers of the companions run 1 + percent / 100 times faster, and their dps shown and counted is raised by the same factor ("Cadence"). |
| `cost_discount` | Each companion level costs floor(cost x (100 - percent) / 100), at least 1, level by level, so "Max" and single purchases agree and "Max" still stops at the awakening threshold. Awakening costs are NOT discounted: no node touches them (spec Règles, confirmed by Amaury for story 019) ("Négociation"). |
| `farm_gold` | The gold of a kill in farm mode is multiplied by 1 + percent / 100, after `gold` and before the gold bonus of the skills ("Moisson"). |

Order of the companion factors: floor(dps x companion talents), then x synergy, then x champion (strongest only),
then x attack speed for a per-second value, each step at least +1 like the other talents. Offline gold keeps the
bare companion power: none of them applies to an absence. `crit_chance` needs the inventory, which holds the
critical-hit base (`crit` of items.json): with no inventory no click is critical.

The real file (story 019) is the tree of `design/talent-tree-v2.md`: 30 nodes in 3 branches, tiers 1 to 5,
`tree_version` 1, design bands and thresholds, one exclusive group per branch on tier 5 (`click_top`,
`companions_top`, `economy_top`); `damage_buff` and `gold_bonus` are unlocked by `frenzy_unlock` and
`gold_unlock`. Its points cost 69 in total, for 25 points at stage 200.

Rules (`TalentTree`):

- Earned = sum over the bands of floor(stages of the best stage inside the band / its `stages_per_point`).
- A node of tier t can be bought when the points spent in its branch (current costs) reach
  `tier_thresholds[t - 1]`. A tier that closes again after a retuned cost takes nothing away.
- A node is refused when another node of its `exclusive_group` is bought. A save holding two of
  them counts the first in file order; the other gives its points back.
- Skills: a skill that some node unlocks is locked until such a node is bought; the lock is
  derived from the bought nodes, never saved, and checked by `SkillManager` (through
  `ModifierHub`), which refuses to activate it, ignores its saved timers and stops it when it
  becomes locked. Restored and running timers are cut to the values with the `skill_mod`.
- Reset (`TalentTree.try_reset`): refused during a boss fight, and for `reset_cooldown_seconds`
  after the last reset unless the spent points exceed the earned ones. A last reset dated in the
  future (clock set back) is pulled back to now, so the wait is never longer than one cooldown.
- Version: when `tree_version` differs from `PermanentState.talent_tree_seen`,
  `TalentTree.apply_tree_version` (called after the offline absence is paid) empties
  `PermanentState.talents`, old ids included, and lifts the reset wait; the message stays due
  and buying is refused until `acknowledge_version`, which records the version. A save that
  never passed stage 1 and bought nothing is acknowledged silently.

Saved fields, in the permanent save (version 6): `talent_tree_seen` (int, default 0: the
`tree_version` the player acknowledged) and `talent_reset_unix` (int, Unix seconds of the last
reset, default 0). A save of version 5 or older has neither: it reads 0 and 0, so the first
versioned tree refunds it once, and its reset is free. Negative, non-numeric or absurd values
read as 0.

## items.json

Loaded by `LootTable` (`src/core/loot_table.gd`), through `Inventory.from_data`
(`src/core/inventory.gd`). All keys are required unless stated. All values are provisional
(see `balance_notes.md`).

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema_version` | int | yes | Currently 1. `LootTable` refuses any other value. |
| `worse_item_rule` | non-empty string | yes | The "worse item" rule in words, kept next to the data. Documentation: the code applies the rule below, it does not read this text. |
| `inventory_capacity` | integer >= 1 (items) | yes | Size of the bag. Equipped items are not counted. |
| `crit.base_chance_percent` | integer, 0..`max_chance_percent` | yes | Chance of a critical hit without items. |
| `crit.base_bonus_percent` | integer >= 0 | yes | Damage added by a critical hit without items: 100 deals double. |
| `crit.max_chance_percent` | integer, 0..100 | yes | Ceiling of the chance, items included. |
| `stats` | array of object | yes | All nine stats, each once, in any order. |
| `stats[].id` | string | yes | One of the nine ids below. |
| `stats[].name` | string | yes | Display name (French). |
| `stats[].ranges` | object | yes | Rarity id -> `[min, max]`, whole percentages, 1 <= min <= max. Every rarity is required. Used for primary and secondary stats alike. |
| `rarities` | array of object | yes | LEAST RARE FIRST: this order is the rank the "worse item" rule compares. |
| `rarities[].id` | string | yes | Unique stable id, saved in each item. |
| `rarities[].name` | string | yes | Display name (French). |
| `rarities[].secondary_stats` | integer >= 0 | yes | Secondary stats of an item of this rarity, at most 8. |
| `rarities[].sell_kills` | integer >= 0 (normal kills) | yes | Sale price, see below. |
| `types` | array of object | yes | The slots. One item is worn per type. |
| `types[].id` | string | yes | Unique stable id, saved in each item. |
| `types[].name` | string | yes | Display name. |
| `types[].primary_stat` | stat id | yes | Stat every item of this type has. |
| `types[].drop_weight` | integer >= 1 | yes | Weight in the draw of the type. |
| `boss_loot` | array of object | yes | Loot tiers, `from_stage` strictly increasing. |
| `boss_loot[].from_stage` | integer >= 1 | yes | The tier applies to the bosses of this stage and above, until the next tier. A boss below the first tier drops nothing. |
| `boss_loot[].drop_percent` | integer, 0..100 | yes | Chance that the boss drops an item. |
| `boss_loot[].rarity_weights` | object | yes | Rarity id -> integer >= 0. A missing rarity weighs 0; the sum must be above 0. |

Stats. Percentages are whole numbers, like the talents.

| Id | Applies to | Where |
|---|---|---|
| `click_damage` | Click damage (base + companion share). Also a talent stat. | `FloorManager.click_damage` |
| `companion_damage` | Each companion attack and the DPS shown. Also a talent stat. | `FloorManager.companion_damage` |
| `global_damage` | Every hit: click, companion attack, "Gros coup". | `FloorManager.buffed_damage` |
| `boss_damage` | Every hit while a boss fight runs. Also a talent stat (story 019). | `FloorManager.buffed_damage` |
| `crit_chance` | Added to `crit.base_chance_percent`, capped by `crit.max_chance_percent`. Also a talent stat (story 019). | `ModifierHub` |
| `crit_damage` | Added to `crit.base_bonus_percent`. | `ModifierHub` |
| `gold` | Gold of every kill, boss kills included. Also a talent stat. | `FloorManager.apply_damage` |
| `boss_gold` | Gold of a boss kill only. | `FloorManager.apply_damage` |
| `offline_gold` | Gold of an absence. Also a talent stat. | `OfflineIncome` |

Formulas (exact BigNumber):

- The percentages of ONE stat add up, across items and talents: +10% from a talent and +10%
  from an item give +20%, not +21%. `ModifierHub` makes the sum and pushes one factor per stat.
  It is the only caller allowed to push them; `TalentTree.apply_to` must not run next to it.
- DIFFERENT stats multiply. Each step is floor(value * factor), and at least value + 1 when the
  factor is above 1, the same minimum as the talents and the damage buff:

      hit  = click or companion damage (with click_damage or companion_damage)
      hit  = hit * global_damage, then * boss_damage during a boss fight, then * the damage buff
      hit  = hit * (1 + crit bonus / 100) when a click is critical
      gold = kill gold * gold, then * boss_gold on a boss kill, then * the gold bonus of the skills

- "Gros coup" reads click and companion damage, then goes through `apply_damage`: it gets
  `global_damage` and `boss_damage`, and is never critical.
- Critical hit: rolled once per click, in `FloorManager.click` only. Companion attacks and
  "Gros coup" are never critical. The dice are injected (`set_crit_roll`, a `Callable` returning
  a float in [0, 1)); without them no click is ever critical.
- `FloorManager.can_beat_next_boss` counts `global_damage` and `boss_damage`, as they are
  permanent. It does not count critical hits, which are random.
- The damage shown on the main screen goes through `buffed_damage`, so it includes
  `global_damage` and, during a boss fight, `boss_damage`. It never includes critical hits.

Item roll (`LootTable`, dice injected): the tier gives the drop and the rarity, `drop_weight` the
type. The item has the primary stat of its type, then `secondary_stats` different stats drawn
among the 8 others. Each value is uniform in the range of (stat, rarity). Values are fixed at the
roll: retuning `ranges` never changes an item already owned.

Worse item rule (`Inventory.is_worse`), applied when an arrival puts the bag over
`inventory_capacity`, the new item included:

1. the less rare goes first (order of `rarities`);
2. at equal rarity, the smaller sum of bonuses, all stats alike (percentages added);
3. at equal sum, the oldest (smallest `uid`), so a perfect tie keeps the new item.

A new item that is itself the worst is sold at once. An equipped item is never sold. If a retuned
`inventory_capacity` is below the bag, nothing is sold at load; the next arrival sells down to it.

Sale price = `sell_kills` of the rarity * normal kill gold of the boss stage, added to
`GameState.gold`. A flat price per rarity would mean nothing past the first bosses, as gold grows
exponentially.

Equip: `Inventory.equip` swaps a bag item with the worn item of its type, so it never overflows the
bag. There is no unequip.

Saved fields, in the permanent save (version 5): `inventory` (array of items, in order of arrival)
and `equipped` (type id -> item), both survive `GameState.reset()`. An item is `{"uid", "type",
"rarity", "stats": [{"stat", "percent"}, ...]}`, the primary stat first. A save of versions 1 to 4
loads with both empty. Dropped at load: a malformed item, a repeated `uid`, an equipped item under
another type than its own. An item whose ids the data no longer knows is kept: an unknown stat gives
nothing, an unknown rarity ranks as the worst and sells for 0, an unknown type cannot be equipped.

## monster_transition.json

Loaded by `main_screen.gd` and read by `EnemyView.transition_settings` (`src/ui/enemy_view.gd`,
story 012). Presentation only: no game rule reads it and it never enters a save. All values are
hypotheses to tune by playing.

Unlike the files above, this one can never stop the game. Every key is optional: a missing file,
invalid JSON or another `schema_version` gives all the defaults, and a key that is absent, not a
number or out of range gives its own default. Nothing is reported.

| Key | Type | Default | Range | Meaning |
|---|---|---|---|---|
| `schema_version` | int | - | 1 | Currently 1. Any other value gives all the defaults. |
| `out_seconds` | float (seconds) | 0.15 | 0..2 | Fade of the enemy that dies. 0: no ghost. |
| `out_end_scale` | float (1 = full size) | 0.85 | 0.05..1 | Size the ghost shrinks to. |
| `in_seconds` | float (seconds) | 0.2 | 0..2 | Fade of the next enemy. |
| `in_start_scale` | float (1 = full size) | 0.85 | 0.05..1 | Size the next enemy grows from. |
| `boss_in_seconds` | float (seconds) | 0.45 | 0..3 | Same as `in_seconds`, for a boss. |
| `boss_in_start_scale` | float (1 = full size) | 0.5 | 0.05..1 | Same as `in_start_scale`, for a boss. |
| `boss_flash_alpha` | float, 0..1 | 0.6 | 0..1 | Opacity of the white disc that goes out during the entry of a boss. 0: none. |
| `crowded_kills_per_second` | float (kills/s) | 3 | 0.1..100 | Above this rate, the transition shortens. |
| `flash_kills_per_second` | float (kills/s) | 6 | 0.1..200 | From this rate on, there is no ghost and the entry is a bare fade of `flash_seconds`. At or below `crowded_kills_per_second`, it becomes twice that value. |
| `rate_window_seconds` | float (seconds) | 1 | 0.25..2 | Sliding window of the rate, counted in frame steps and not on the real clock. |
| `flash_seconds` | float (seconds) | 0.05 | 0..0.5 | Fade of the flash. 0: instant. |

Formulas (`EnemyView.effective_durations`), with rate = kills in the window, the new one included,
/ `rate_window_seconds`, and entry = `boss_in_seconds` on a boss, otherwise `in_seconds`:

    rate <= crowded            ghost = out_seconds             entry = entry
    crowded < rate < flash     ghost = out_seconds * factor    entry = entry * factor
                               with factor = crowded / rate
    rate >= flash              no ghost                        entry = min(flash_seconds, entry)

The rate stops rising at 64 kills in the window (`EnemyView.KILL_MEMORY`), so a
`flash_kills_per_second` above 64 / `rate_window_seconds` is never reached.

The "Effets visuels" setting, `prefers-reduced-motion`, a hidden tab and a modal screen all make the
change instant. Each change of enemy counts as a kill, a boss abandoned or lost included.

## monster_appearances.json

Loaded by `main_screen.gd` and read by `MonsterCatalog` (`src/core/monster_catalog.gd`, story 021,
`design/monster-variety.md`). Cosmetic only: no game rule reads it and it never enters a save.

Like `monster_transition.json`, it can never stop the game. A bad value takes its default, a bad
entry is dropped, and a list with no valid entry falls back to the built-in looks
(`MonsterCatalog.DEFAULT_DATA`). Each problem is printed as a console warning. A missing file, invalid
JSON or another `schema_version` gives the built-in looks.

| Key | Type | Default | Range | Meaning |
|---|---|---|---|---|
| `schema_version` | int | - | 1 | Currently 1. |
| `zone_size` | int (stages) | 10 | 1..1000 | Stages in a zone, boss included: stages 1 to 10 are the first zone. |
| `window_size` | int | 3 | 1..100 | Zone z offers the monsters z, z+1… of `monsters`, this many, modulo the list. |
| `appearance_min_seconds` | float (seconds) | 0.6 | 0..10 | Shortest time between two changes of look and name. A boss coming in or going out, and a look the zone does not offer, never wait. |
| `zone_tints` | array of `"#RRGGBB"` | one blue | at least 1 | Hue of the spotlight, one per zone in turn. |
| `monsters` | array of entries | 2 cats | at least 1 | The ordinary monsters, in the order of the zones. |
| `bosses` | array of entries | 1 boss | at least 1 | Boss of zone z = entry z modulo the list. |

An entry: `id` (lowercase letters, figures and `_`, unique in the whole file), `name` (shown under
the monster, through `tr()`), `color` (`"#RRGGBB"`, the body of the stand-in drawing; grey when
invalid), and optionally `anchor` (`[x, y]` in pixels of the image: the point placed on the center of
the monster; the center of the image by default).

The image of an entry, when it exists, is `res://assets/art/monsters/monster_<id>.png`: see
`assets/art/monsters/readme.md`. No key turns it on: an imported file in that slot is enough.
