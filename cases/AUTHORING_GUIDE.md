# THE LAST CLUE – Case Authoring Guide (Levels 1–50)

Follow these steps in order to add a new detective case using data files only (no GDScript changes needed):

## Step 1: Copy the Blank Template
1. Duplicate `res://cases/case_template/` and rename it to `res://cases/case_001/` (up to `case_050/`).
2. Never add a `case_051/` — the campaign is strictly 50 levels.

## Step 2: Design the Public Mystery (`case_data.json`)
1. Update `case_id`, `level_number`, `title_key`, `difficulty_tier`, `category`, and `crime_location_id`.
2. Fill `victim` (using only player-visible cause of death) and `complaint`.
3. Add 3–5 `suspects` and 1+ `witnesses` with logical motives, opportunities, and alibis.
4. Add `evidence` clues: mark core clues `"relevance": "required"` and extra flavor clues `"relevance": "optional"`. **Never** require optional clues to solve the case.
5. Add `cctv_cameras`, `motives`, `accusation_methods`, `timeline`, `contradictions`, `evidence_connections`, `location_unlocks`, and `ending`.

## Step 3: Write NPC Conversations (`dialogue/*.json`)
1. Create one JSON per suspect, witness, and complainant inside `cases/case_001/dialogue/`.
2. Use translation keys (`question_key`, `answer_key`) and optional `required_flag` / `condition_flag` / `set_flag` / `grant_statement`.
3. **Data Safety Check:** Never write `killer_id`, `true_motive`, `is_guilty`, or who the killer is inside `case_data.json`, `dialogue/*.json`, or `translations.csv`.

## Step 4: Write Hidden Solution (`solution.json`)
1. Open `cases/case_001/solution.json`.
2. Set `killer_id`, `true_motive_id`, `true_method_id`, `proof_evidence_ids` (using **required** reachable clues only), `minimum_evidence_count`, and `true_timeline`.

## Step 5: Add English & Tamil Text (`translations.csv`)
1. Add every `*_key` used in `case_data.json` and `dialogue/*.json` into `cases/case_001/translations.csv` with both `en` and `ta` columns filled.

## Step 6: Register in `cases/case_registry.json`
1. Open `res://cases/case_registry.json` and update the matching slot (`level_number` 1–50) with `"case_id"`, `"title_key"`, and `"folder": "res://cases/case_001"`.

## Step 7: Run the Case Validator
1. Open `res://scenes/case_validator_tool.tscn` in Godot and press **F6**.
2. Enter `res://cases/case_001` and click **Validate Case**.
3. Fix any reported `[ERRORS]` and review fairness `[WARNINGS]` until the report shows **PASS**.

## Step 8 (Phase 6): Investigation Tools Data Hooks (Pickups, CCTV, Contradictions)
- **Physical / Search / Hidden Clue Pickups (`case_data.json -> evidence[]`)**:
  - Add `"world_position": [x, y, z]` to auto-spawn a `CaseClueSpot`.
  - Set `"discovery_method": "crime_scene_inspect"` (First-Person raycast), `"container_search"` (3rd-Person/1st-Person search spot), or `"town_inspect"`.
  - To hide an extra clue until another clue or dialogue flag unlocks it, set `"hidden_until_flag": true`, `"required_flag": "<flag_name>"`, and `"relevance": "optional"` (unless that flag is guaranteed reachable for required clues).
- **Timestamped CCTV Entries (`case_data.json -> cctv_cameras[]`)**:
  - Set `"owner_npc_id"` so talking to that NPC exposes a **View CCTV** button once `"unlock_flag"` is active.
  - Add `"entries": [{"id", "time", "still_icon_type", "quality", "observation_key", "bookmark_clue_id"}]`.
  - Supported `quality` values: `useful`, `incomplete`, `missing`, `wrong_timestamp`, `misleading`.
  - If a still entry has `"bookmark_clue_id": "clue_id"`, bookmarking it collects that evidence automatically and lets the player Present it in dialogue.
- **Evidence Reactions & Contradiction Rules**:
  - Any entry in `dialogue/*.json -> evidence_reactions` may include `"set_flag"` and `"grant_statement"`.
  - Contradiction alerts fire once automatically when all `required_clues`, `required_statements`, and `required_flags` are met. Never say a suspect is lying or guilty in alert copy—state Claim vs. Evidence neutrally.

## Step 9 (Phase 7): Balancing Rewards, Hints, Scoring & Difficulty
- **Balance Tuning (`res://cases/balance.json`):**
  - Edit `base_coins_by_tier`, `bonus_coins`, `deductions`, `scoring`, `reputation`, and `difficulties` (`easy`, `normal`, `detective`) without changing GDScript.
  - Keep `extra_proof_clues` on `detective` small (`0` or `1`); `AccusationChecker` clamps effective minimum proof to `proof_evidence_ids.size()` so no case ever becomes unsolvable.
- **Per-Case Escalating Hints (`case_data.json -> hints[]`):**
  - Add `"hints": ["CXXX_HINT_1", "CXXX_HINT_2", "CXXX_HINT_3"]` ordered from general location/camera nudges to specific investigation steps.
  - Never name the killer, motive, or method inside hint text.

## Step 10 (Phase 9): Adding Outfits, Shop Signs, Schedules & Audio
- **Add a Cosmetic Outfit (`res://wardrobe/outfits.json`):**
  - Append a new entry with `"id"`, `"name_key"`, `"desc_key"`, `"category"`, `"rarity"`, `"price_coins"`, `"always_owned": false`, `"has_cap"`, `"body_color"`, `"trouser_color"`, `"nose_color"`.
  - Add `"name_key"` and `"desc_key"` to `localization/translations.csv` (EN + TA). Outfits remain cosmetic only.
- **Shop Signs & Landmarks:**
  - Set `label_translation_key` on any `ModularBuilding` (`town/modular_building.gd`) and define the key in `localization/translations.csv`.
- **Day/Night & Schedules (`res://cases/shop_schedules.json`):**
  - Configure open/close hours and daily NPC routines without ever blocking a case's required evidence or suspects.
- **Drop-In Audio (`res://audio/audio_manifest.json`):**
  - Replace or add real `.ogg` (Music/Ambience) or `.wav` (SFX) files at the paths listed in `audio_manifest.json`. Zero GDScript edits are required; `AudioManager` automatically picks up real audio files over baked fallback clips.
