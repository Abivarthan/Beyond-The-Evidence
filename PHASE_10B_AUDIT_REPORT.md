# THE LAST CLUE — Phase 10B M0 Project & Visual Audit Report

> **Audit Scope:** Read-only M0 audit created before any code, asset, scene, or save edits. No Android runtime metrics or APK sizes have been invented.

---

## 1. Project & Build Baseline Observed on Disk

- **Engine & Renderer:** Godot `4.7.2` Standard (GDScript), `gl_compatibility` (desktop & mobile), `Jolt Physics` (`3d/physics_engine`).
- **Project Footprint on Disk:** `1.88 MB` source/assets + `2.68 MB` `.godot/` import cache (`4.55 MB` total).
- **Version Control (`git status`):** **NOT a Git repository yet** (`.git` missing — high risk if upgrading visuals/models; initialize Git + local backup before M1).
- **Android Export Preset (`export_presets.cfg`):** **Not created yet** (`Test-Path export_presets.cfg = False`). Google Play account not created yet.
- **Measured Performance Available Today:**
  - Laptop (`Intel i3-1215U`, `8 GB RAM`, `Intel UHD Graphics`, `1656×932` Debug build): **~60–61 FPS** across Police Station interior, Main Bazaar Road, NPC Dialogue, and Dusk (`06:35 PM`).
  - **Not Yet Measured (Requires Godot Monitors & Real Android Devices):** Android FPS (`POCO M6 Pro 5G` + 4 GB phone), Android OS versions, Draw Calls, Triangle Count, Texture/RAM MB, `.aab`/`.apk` MB, Loading Time, and 30-min Thermal behavior.

---

## 2. Asset Inventory (`KEEP` / `IMPROVE` / `REPLACE` / `MISSING`)

| Asset | Current Path | Scene / Script Dependencies | Materials & Textures | Skeleton / Anim / Collision | License | Verdict |
| :--- | :--- | :--- | :--- | :--- | :--- | :---: |
| **Palette & Shared Mat** | `assets/palettes/velanur_palette.png`, `assets/materials/velanur_shared_mat.tres` | `town/modular_building.gd` | `256×256` PNG + `StandardMaterial3D` | None | Project Owned | **IMPROVE** |
| **Detective Player Rig** | `characters/player.tscn`, `characters/player.gd`, `characters/character_rig_helper.gd` | `velanur_town.tscn`, `camera_manager.gd`, `outfit_manager.gd` | Dynamic un-textured `StandardMaterial3D` (`shirt`, `trousers`, `trim`) | 6-bone `Skeleton3D`, 5 procedural clips, `CapsuleShape3D` (KEEP collider) | Project Owned | **REPLACE VISUALS** *(Keep Player root, collider, cameras & `HUD`)* |
| **12 Outfit Catalog** | `wardrobe/outfits.json`, `wardrobe/outfit_manager.gd`, `shop/outfit_shop_ui.tscn` | `save_manager.gd`, `wardrobe_spot.gd`, `boutique_spot.gd` | Color arrays only (`body_color`, `trouser_color`, `nose_color`) | Uses `apply_to_rig()` | Project Owned | **IMPROVE** *(Map all 12 existing IDs cleanly onto new Detective mesh/atlas)* |
| **NPC Kit & Crowds** | `characters/npc.tscn`, `characters/npc.gd`, `town/living_town_controller.gd` | `velanur_town.tscn`, `case_loader.gd`, `complaint_arrival_controller.gd` | Per-NPC tinted `StandardMaterial3D`; flat black bar eyes; no facial expressions | 6-bone `Skeleton3D`, `CapsuleShape3D` + `InteractZone` (`Area3D`) | Project Owned | **REPLACE VISUALS** *(Build Tier A/B/C modular kit + 6 expressions)* |
| **2D Suspect/Witness Portraits** | *None* | Needed in `dialogue_ui`, `notebook_ui`, `accusation_ui`, `news_broadcast_ui` | — | — | — | **MISSING** *(Pre-render 2D portraits from final 3D kit)* |
| **Modular Buildings & Police Station** | `town/modular_building.gd`, `town/modular_*.tscn`, `town/police_station.tscn`, `town/petrol_bunk.tscn` | `velanur_town.tscn`, `case_desk_spot.gd`, `time_skip_spot.gd`, `wardrobe_spot.gd` | Procedural `BoxMesh`es + shared window emission mat | `StaticBody3D` `BoxShape3D` (`KEEP` exact footprints & door triggers) | Project Owned | **REPLACE VISUALS** *(Keep root nodes, colliders, & interactive areas)* |
| **Case 2–10 Landmarks & Interiors** | Mapped to generic town spots (`LocationManager`) | `cases/case_002`–`case_010` | Procedural placeholders | Dynamic `CrimeSceneArea` / `CaseClueSpot` | Project Owned | **MISSING** *(Mandapam, Cold Room, Cinema, Bridge/Kiln, 4-Storey Apartments, etc.)* |
| **Town Dressing & Case Props** | `town/town_dressing.gd` (`MultiMesh`), `investigation/case_clue_spot.tscn`, `town/tv_screen.tscn` | `velanur_town.tscn`, `case_loader.gd` | Flat primitive `BoxMesh`/`CylinderMesh` | `MultiMesh` + `Area3D`/`StaticBody3D` | Project Owned | **REPLACE MESHES** *(Keep `MultiMesh` batching & `CaseClueSpot` logic)* |
| **Vehicles (Moto, Car, Auto)** | `vehicles/motorcycle.tscn`, `vehicles/car.tscn`, `vehicles/auto_rickshaw_prop.tscn` | `vehicles/arcade_vehicle.gd`, `velanur_town.tscn`, `living_town_controller.gd` | Flat `StandardMaterial3D` boxes | `CharacterBody3D` + `BoxShape3D` (drivable); `auto_rickshaw_prop` static | Project Owned | **REPLACE VISUALS** *(Keep physics & wheel spin; add Bus & Pickup Van)* |
| **UI Theme & Tamil Font** | `UI/game_theme.tres`, `UI/tamil_fallback_font.tres`, `UI/hud.tscn`, `UI/dialogue_ui.tscn`, `UI/notebook_ui.tscn` | All UI controllers | `SystemFont` fallback (`Noto Sans`, `Nirmala UI`, `Noto Sans Tamil`), `StyleBoxFlat` | Responsive safe-area `Control`s | Project Owned / SystemFont | **IMPROVE** *(Bundle real `.ttf` OFL Tamil font + refine dialogue layout + portrait slot)* |
| **Audio Clips & Manager** | `scripts/audio_manager.gd`, `audio/audio_manifest.json` | `hud.gd`, `time_manager.gd`, `doorbell_spot.gd`, `crime_scene_area.gd` | Synthesized PCM `AudioStreamWAV` clips (`music/`, `ambience/`, `sfx/` empty) | 2D `AudioStreamPlayer` buses (`Music`, `SFX`, `Voice`) | Project Owned | **IMPROVE (G2)** *(Continuous music + non-positional ambience -> replace with 3D spatial events later)* |

---

## 3. System Audit & Risk Analysis

| System | Current Implementation | Problems Found in Inspection | Dependencies & Modification Risks | Target Milestone |
| :--- | :--- | :--- | :--- | :---: |
| **Core Case, Dialogue & Save (`Phase 5–10`)** | `CaseRegistry` (50 slots, 1–10 ready, 11–50 `coming_soon`), `CaseState`, `CaseLoader`, `AccusationChecker`, `CoinManager`, `SaveManager` v2, `RewardedAdService` | `Case 1–10` validated cleanly against `CaseValidator` logic. **Risk:** Renaming NPC IDs, location IDs, outfit IDs, `CaseDeskArea`, or `CaseClueSpot` breaks saves & cases. | Must stay **100% untouched** during visual pass (`Phase 10B`). Save a real Phase 10 backup before M1. | **KEEP** |
| **Character Rig (`character_rig_helper.gd`)** | 6-bone procedural `Skeleton3D` (`Hips` `0.92`, `Spine` `+0.28`, `LeftLeg` `-0.08`, height `0.78`) | **Math root cause from screenshots:** Torso bottom (`y=0.97`) sits `0.14m` above leg tops (`y=0.83`), causing **floating detached legs**; zero hands/feet/faces; no ground blob shadow. | Used by `player.gd`, `npc.gd`, `living_town_controller.gd`, `outfit_shop_ui.gd`. Keeping `VisualBody` + `rig_data` contract avoids breaking outfits. | **Phase 10B (M1/M2)** |
| **Town Layout & `ModularBuilding`** | `velanur_town.tscn` (`MainRoadShops`, `ResidentialStreet`, `Landmarks`) + `@tool` `modular_building.gd` + `police_station.tscn` | `BodyMesh` uses flat boxes; windows are flush planes (`no depth`); interiors lack furniture/walls; **Muthu** (`case_001`) and **Shopkeeper_Murugan** (`velanur_town.tscn`) stand side-by-side at `TeaShop`. | Keep exact `StaticBody3D` collision bounds, `HomeAnchor`/`DoorAnchor`, and `PlaceholderSpot` transforms. | **Phase 10B (M1/M3/M4)** |
| **Lighting & Day/Night (`time_manager.gd`)** | Rotates `DirectionalLight3D` (`shadow_enabled = false`), tints `Environment`, toggles 2 emissive mats | Night scene (`06:35 PM` shot) washes Detective's back into near-black asphalt; streetlamps light only the bulb cube with no ground halo/pool or character contact shadows. | **Godot 4.7 Compatibility check (`docs.godotengine.org`):** Baked `LightmapGI`, simplified `Glow`, and depth/height `Fog` work; **`Decal` nodes and Volumetric Fog are NOT supported**. | **Phase 10B (M1/M4)** |
| **Tamil Font & Signage** | `tamil_fallback_font.tres` (`SystemFont`) + billboard `Label3D` above buildings/NPCs | `SystemFont` relies on OS fonts (risk on older Android ROMs); tiny sky-high `Label3D` text blurs at 10–15 m and clips inside rooms (`[Wait] - Station Bench`). | Replacing world `Label3D` hints with physical bilingual 3D facade signboards + bundling `NotoSansTamil` `.ttf` solves consistency. | **Phase 10B (M1)** |
| **Velanur Map System** | *None (`MISSING`)* | Only `LocationManager` (`_locations`) and world coordinates in `velanur_town.tscn` exist. | Purely additive `CanvasLayer` / UI system reading `LocationManager` & `Player.global_position`. | **G1 (Post-10B)** |
| **Environmental Audio (`audio_manager.gd`)** | `Music` (`calm_town`, `investigation`, `tense_scene` looping BGM), 2D ambience, 6-player SFX pool | Plays continuous synth music tracks & non-spatial loops instead of 3D distance-attenuated (`AudioStreamPlayer3D`) street/market/rain/office life. | Low risk if kept behind `AudioManager` API; preserve user volume sliders in `settings.cfg`. | **G2 (Post-10B)** |
| **Traffic AI & Player Drag Bug (`arcade_vehicle.gd`, `living_town_controller.gd`)** | Background autos move via `Vector3.move_toward()` in `_process()` with **zero collision/sensors**. Drivable `ArcadeVehicle` uses `CharacterBody3D.move_and_slide()` on Layer 1 | **Player Drag Bug root cause:** When moving `CharacterBody3D` vehicle pushes Layer-2 `Player`, `move_and_slide` friction/slide snaps `Player` along the bumper instead of halting vehicle or stumbling player out safely. Zero traffic lights/horns/stops. | **High gameplay risk** if changed mid-visual pass -> must be isolated cleanly in **G3**. | **G3 (Post-10B)** |
| **Dialogue System (`dialogue_manager.gd`, `dialogue_ui.gd`)** | Flat `questions[]` + `evidence_reactions{}` JSON, `show_dialogue` single text box | Flat question list lacks multi-tier topic folders (`People / Places / Events / Times`), follow-up chains, portrait expression triggers, and rich revisit cues. | **High case-regression risk:** Must remain 100% backward-compatible with Cases 1–10 JSONs until **G4**. | **G4 (Post-10B)** |

---

## 4. Visual Audit Scorecard (Verified Against Your 5 Screenshots)

| Visual Area | Rating | Root Cause Classification |
| :--- | :---: | :--- |
| Visual Consistency / Building Quality / Interiors | **3.5 / 10** | **Poor models + Missing assets** (`BoxMesh` walls, bare `PoliceStation` plank desk/bench, no furniture/clutter). |
| Character Quality / Detective Silhouette / NPCs | **3 / 10** | **Incorrect rig scale + Missing kit** (`0.14m` leg-to-torso detachment gap in screenshots, flat visor eyes, duplicate TeaShop silhouettes). |
| Tamil Nadu Authenticity & Environment Detail | **3.5 / 10** | **Missing assets** (No *thinnai*, Mangalore tiles, shutters, EB wires, road lanes/curbs, kolam, or bespoke Case 2–10 architecture). |
| Shop Sign & Floating Text Readability | **4 / 10** | **Camera distance + Text setup** (Sky-high billboard `Label3D` shrinks at 10–15m and clips near walls; Tamil relies on `SystemFont`). |
| Daytime / Evening / Night Lighting Balance | **4.5 / 10** | **Materials + Lighting** (`06:35 PM` back-faces merge with dark asphalt; zero ground contact shadows or lamp light pools). |
| UI, HUD & Dialogue Panel Readability | **7 / 10** | **Working well (UI layout + Portrait missing)** — HUD pills & Dialogue box have clean contrast; needs 2D portrait slot & topic UI in M2/G4. |
| Mobile Performance Architecture | **8 / 10 (Unmeasured on Android)** | `60–61 FPS` on laptop (`1656×932`); Compatibility renderer + `shadow_enabled=false` + `MultiMesh` ready — **needs Android Monitors baseline**. |
