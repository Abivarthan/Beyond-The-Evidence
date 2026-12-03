# THE LAST CLUE – Project Architecture (Phases 0–4)

**Engine:** Godot 4.7.2 Standard (GDScript) | **Renderer:** Compatibility (GLES3) | **3D Physics:** Jolt Physics  
**Target:** Android first (`Poco M6 Pro 5G`, Landscape, 30+ FPS), Windows PC later.

---

## 1. Folder Structure

- `characters/` — Reusable player and NPC scenes & scripts (`player.tscn`, `player.gd`, `npc.tscn`, `npc.gd`).
- `crime_scenes/` — Reusable first-person crime-scene trigger (`crime_scene_area.tscn`, `crime_scene_area.gd`).
- `dialogue/` — Data-driven JSON conversation files (`npc_*.json`) using translation keys only (no hidden killer/solution data).
- `investigation/` — Inspectable boxes, doorbell triggers, and Phase 4 placeholder markers (`interactable_box.*`, `doorbell_spot.*`, `placeholder_spot.*`).
- `localization/` — Master English (`en`) and Tamil (`ta`) translation table (`translations.csv`).
- `scenes/` — Playable levels (`velanur_town.tscn` Main Scene, `test_world.tscn` Phase 1 sandbox).
- `scripts/` — Core camera controller and global autoload managers.
- `town/` — Modular greybox buildings, Police Station, locked barriers, and town controller (`velanur_town.gd`).
- `UI/` — Safe-area HUD, mobile touch & driving controls, Dialogue UI, Language Settings, and Tamil fallback font/theme.
- `vehicles/` — Arcade vehicle controller (`arcade_vehicle.gd`), Motorcycle, Car, and Parking Spots.

---

## 2. Main Scenes & Entry Point

- **Main Scene:** `res://scenes/velanur_town.tscn` (controlled by `res://town/velanur_town.gd`).
- **Player Scene:** `res://characters/player.tscn` (instantiated inside `velanur_town.tscn` and `test_world.tscn`; owns `CameraManager` and `HUD`).
- **HUD & Modals:** `res://UI/hud.tscn` (instantiated inside `player.tscn`; contains `DialogueUI`, `SettingsOverlay`, `TouchControls`, and `DrivingTouchControls`).

---

## 3. Autoloads & Manager Responsibilities

| Autoload | Script | Responsibilities |
| :--- | :--- | :--- |
| `LocationManager` | `res://scripts/location_manager.gd` | Stores location IDs/names and locked/unlocked state; emits `location_state_changed(location_id, is_unlocked)`; provides `export_state()` / `import_state()`. |
| `VehicleManager` | `res://scripts/vehicle_manager.gd` | Stores vehicle IDs/names and unlock state (`motorcycle` unlocked, `car` locked); emits `vehicle_state_changed(vehicle_id, is_unlocked)`; provides `export_state()` / `import_state()`. |
| `LocalizationManager` | `res://scripts/localization_manager.gd` | Manages `"en"` / `"ta"` locale, persists choice in `user://settings.cfg`, loads CSV fallback if `.translation` files are not yet imported, and emits `language_changed(locale)`. |
| `DialogueManager` | `res://scripts/dialogue_manager.gd` | Loads JSON dialogue files, evaluates question unlock/repeat rules & conditional responses, stores flags & `active_case_id`, resolves per-case NPC dialogue overrides, and provides placeholder evidence & `export_state()` / `import_state()`. |

---

## 4. Key Non-Autoload Scripts

- `characters/player.gd` — Single `CharacterBody3D` controller for on-foot walk/run, vehicle attach/detach, overlapping interactable queue, and modal/dialogue locking.
- `scripts/camera_manager.gd` — Owns third-person (`SpringArm3D`) and first-person eye camera, smooth 0.5s transitions, vehicle follow camera, look sensitivity multiplier, and crime-scene locking.
- `vehicles/arcade_vehicle.gd` — `CharacterBody3D` arcade vehicle physics, wheel spin/lean, `PhysicsDirectSpaceState3D` safe exit finder, parking-spot reset, and optional `AudioStreamGenerator` engine hum.
- `characters/npc.gd` — Shopkeeper & Resident doorbell state machine (`INSIDE -> WAITING_TO_EXIT -> WALKING_OUT -> AT_DOOR -> TALKING -> WALKING_IN`) with case-override dialogue resolution.
- `UI/hud.gd` & `UI/dialogue_ui.gd` — Safe-area margins, multi-touch virtual joystick & driving buttons, localized labels, scrollable questions, and placeholder evidence list.

---

## 5. System Connections & Physics Layers

- **3D Physics Layers:** `1 = World` (ground, buildings, barriers, vehicles, NPCs), `2 = Player`, `3 = Triggers` (`CrimeSceneArea`), `4 = Interactables` (`InteractableBox`).
- **Crime Scenes vs. Vehicles:** `CrimeSceneArea` masks only Layer 2 (`Player`). Entering a vehicle disables `Player/CollisionShape3D`, preventing accidental first-person triggers while driving; exiting re-enables collision at a verified safe ground spot.
- **Signals Flow:**
  - `CrimeSceneArea` -> `CameraManager.enter_crime_scene()` / `exit_crime_scene()` -> `CameraManager.mode_changed` -> `HUD.set_camera_mode_display()`
  - `LocationManager.location_state_changed` -> `LockedAreaBarrier._refresh_state()`
  - `VehicleManager.vehicle_state_changed` -> `ArcadeVehicle._refresh_status_label()`
  - `LocalizationManager.language_changed` -> `HUD`, `DialogueUI`, `NPC`, `DoorbellSpot`, `ModularBuilding`, `LockedAreaBarrier`, `PlaceholderSpot`, `ArcadeVehicle`, `CameraManager`, `VelanurTown`

---

## 6. Phase 5–6 Investigation Additions

- **New Folders:** `cases/` (case registry, template, validator guide, 50-slot data pack), `CCTV/` (`cctv_viewer_ui.tscn/.gd`), `save_system/` (`save_hooks.gd`).
- **New Autoloads (`project.godot`):** `CaseRegistry`, `CaseState`, `CaseLoader`.
- **Phase 6 Investigation Flow:**
  - `CaseClueSpot` -> `Player.open_clue_inspection()` -> `EvidenceInspectionUI` -> `CaseState.discover_clue()` -> `CaseState` signals update `HUD`, `NotebookUI`, and contradiction alerts (`InvestigationLogic.get_detectable_contradictions()`).
  - `NPC.interact_from_player()` -> `CaseState.meet_suspect()` & `DialogueUI` -> `CaseState.get_collected_evidence_items()` for **Present Evidence** and **View CCTV** (`CCTVViewerUI`).
  - `NotebookUI` (`N` key / HUD `NOTEBOOK (N)` button) displays Overview, Met Suspects, Evidence, Filtered Statements, Interactive Timeline (`InvestigationLogic.evaluate_timeline_order()`), and Saved Connections (`InvestigationLogic.check_evidence_connection()`).

---

## 7. Phase 7 Accusation, Economy & Save Additions

- **New Autoloads (`project.godot`):** `CoinManager` (`res://scripts/coin_manager.gd`), `SaveManager` (`res://save_system/save_manager.gd`).
- **Data Config:** `res://cases/balance.json` loaded once via `BalanceConfig` (`scripts/balance_config.gd`).
- **Save Location (`user://`):** Atomic writes (`last_clue_save.tmp` -> `last_clue_save.bak` -> `last_clue_save.json`) with SHA-256 verification and mid-case resume via `CaseLoader` + `SaveHooks`.
- **Police Station Desk:** `CaseDeskArea` (`town/case_desk_spot.gd`) opens `AccusationUI` during an active case or `StartMenuUI` between cases.

---

## 8. Phase 8 Case 1, Cinematics, News & Wardrobe Additions

- **New Folders:** `wardrobe/` (`outfits.json`, `outfit_manager.gd`, `wardrobe_spot.gd`, `wardrobe_ui.tscn/.gd`).
- **Case 1 Loop:** `StartMenuUI` (`New Game`) -> `ComplaintArrivalController` (Muthu walks to Front Desk) -> `CaseRegistrationUI` (Desk) -> `CaseLoader.load_case("case_001")` -> `CinematicDirector` (`opening_complaint`, `crime_scene_discovery`, `final_confrontation`, `arrest_sequence`, `case_conclusion`) -> `CaseSolvedUI` -> `NewsBroadcastUI` + `TownTVs` + post-solve NPC remarks (`case_001_solved`).
- **Town Additions (`scenes/velanur_town.tscn`):** `PetrolBunk` (`(-60, 0, -14)`), 4 `TVScreen` props (`PoliceStationTV`, `TeaShopTV`, `MarketTV`, `ResidentialTV`), and `WardrobeArea` on `PoliceStation/WardrobeLocker`.
