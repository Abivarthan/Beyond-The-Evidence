# THE LAST CLUE — Phase 9 Optimization & Measurement Report

> **Important Measurement Policy:** No fabricated FPS or frame-time numbers are filled in below. Structural and code optimizations listed in Section 1 were verified directly in project files; runtime measurements must be recorded on your HP i3-1215U laptop and Poco M6 Pro 5G phone using the exact steps in Section 2 & Section 3.

---

## 1. Structural & Engine Optimizations Implemented (Verified in Project Files)

| Area | Optimization Implemented | Target Impact on Low-End Android / UHD Graphics | Source File(s) |
| :--- | :--- | :--- | :--- |
| **Rendering / Shadows** | `DirectionalLight3D.shadow_enabled = false` enforced in `scenes/velanur_town.tscn` and `TimeManager.register_scene_lighting()` | Eliminates expensive real-time shadow map passes in Compatibility renderer | `scenes/velanur_town.tscn`, `scripts/time_manager.gd` |
| **Shared Palette Material** | Created single 256×256 PNG palette + shared `StandardMaterial3D` dictionary cached statically on `ModularBuilding` and `TownDressing` | Reduces shader recompiles and GPU state switches across buildings/props | `assets/palettes/velanur_palette.png`, `assets/materials/velanur_shared_mat.tres`, `town/modular_building.gd` |
| **MultiMesh Instancing** | Replaced individual prop nodes with `MultiMeshInstance3D` batches for 20 streetlamps, 20 trees, 5 benches, and night lamp bulbs | Collapses ~65 separate prop draw calls down to 5 batched draw calls | `town/town_dressing.gd` |
| **Night Lighting Without Lights** | Night lamps & shop windows toggle emission energy on 2 shared `StandardMaterial3D` instances (`lamp_bulb_mat`, `window_mat`) instead of spawning 20+ `OmniLight3D` nodes | Zero fragment-shader multi-light cost at night | `scripts/time_manager.gd`, `town/town_dressing.gd`, `town/modular_building.gd` |
| **Distance-Based Animation Culling** | NPCs pause their `AnimationPlayer` and skip bone evaluation outside `32m` (`low`) / `50m` (`medium`), polled every `0.45s` (`_cull_timer`) instead of every frame | Cuts skinning/animation CPU ticks when exploring Velanur | `characters/npc.gd` |
| **Ambient Crowd Pooling & Budget** | Fixed pool (no `instantiate()`/`queue_free()` churn during gameplay): `3` pedestrians + `2` auto-rickshaws on `low` vs `6` + `3` on `medium`, paused cleanly on modals | Eliminates GC spikes and frame hitching on 4–6 GB phones | `town/living_town_controller.gd` |
| **Visibility Distances (`visibility_range_end`)** | Applied `visibility_range_end` to character limbs (`90m`), furniture (`80m`), labels (`60m`–`100m`), buildings (`180m`), and dressing props (`130m`–`150m` on Medium, `95m`–`115m` on Low) | Prevents far buildings/labels from submitting geometry | `characters/character_rig_helper.gd`, `town/town_dressing.gd`, `town/police_station.tscn` |
| **Shop 3D Preview Power Saving** | 256×256 `SubViewport` sets `render_target_update_mode = UPDATE_DISABLED` whenever `OutfitShopUI` is closed, `msaa_3d = 0`, `UPDATE_ALWAYS` only while visible | Zero background GPU render cost during town exploration | `shop/outfit_shop_ui.tscn`, `shop/outfit_shop_ui.gd` |
| **Throttled HUD Poll & Audio Cache** | FPS readout throttled to `0.5s`; audio clips cached in `AudioManager._stream_cache` with a fixed 6-player SFX pool; `TimeManager` emits minute updates only when integer minute changes | Prevents per-frame string allocation and audio node spam | `UI/hud.gd`, `scripts/audio_manager.gd`, `scripts/time_manager.gd` |

---

## 2. How to Profile & Measure Real Performance in Godot 4.7.2

### A. Laptop Baseline (Godot Editor)
1. Open `c:\GameDev\THE_LAST_CLUE` in Godot 4.7.2.
2. Run the game (`F5`) -> Start Case 1 -> drive from Police Station -> Main Bazaar Road -> Market -> Temple -> back.
3. Click the **Debugger** bottom panel -> **Monitors** tab and record:
   - `Performance/FPS` (min / avg)
   - `Performance/Process Time` & `Physics Time` (ms)
   - `Rendering/Draw Calls` & `Rendering/Primitives`
   - `Memory/Video Mem Used` & `Memory/Static`
4. Open **Profiler** tab -> click **Start** while driving and turning the camera quickly for 10 seconds to spot any CPU frame spikes above `16.6 ms` (60 FPS) or `33.3 ms` (30 FPS).

### B. Android Phone Profiling (Poco M6 Pro 5G + Secondary Low-End Phone)
1. Enable **Developer Options** & **USB Debugging** on the phone, connect via USB.
2. In Godot top menu: **Debug -> Deploy with Remote Debug** (tick ON) and **Debug -> Small Deploy with Network Filesystem** (optional for fast iteration).
3. Tap the **Android icon** (One-Click Deploy) in the top-right toolbar.
4. Keep **Debugger -> Monitors** open in the laptop Godot editor while walking, driving, entering Crime Scene (`Sri Murugan Stores`), opening `Notebook`, and opening `Velanur Boutique`:
   - Confirm stable **30+ FPS** (`<= 33.3 ms` frame time).
   - Toggle **Settings -> Low (Battery Saver)** vs **Medium (Balanced)** and compare Draw Calls & FPS.
5. **20–30 Minute Thermal / Battery Run Checklist:**
   - Play Case 1 investigation + driving + shop preview continuously for 20–30 minutes on Poco M6 Pro 5G (unplugged).
   - Check phone back warmth, battery %, and whether FPS drops after 20 minutes (thermal throttling). If it dips below 30 FPS after 15+ min, keep **Low (Battery Saver)** as the default preset for 4 GB RAM devices.

### C. Texture VRAM Compression Check (Mobile Optimization)
1. Select `res://assets/palettes/velanur_palette.png` in FileSystem.
2. Open the **Import** dock (top-left next to Scene):
   - Set **Compress -> Mode** = `VRAM Compressed` (Android uses `ETC2` automatically).
   - Set **Mipmaps -> Generate** = `Off` (palette swatch lookup) or `On` (filter `Nearest` for crisp faceted swatches).
   - Click **Reimport**.
3. If you import external 3D `.glb` packs (Kenney / Quaternius): keep textures `256px`–`512px`, `VRAM Compressed`, and disable unused shadow casting on decorative props (`GeometryInstance3D -> Cast Shadow = Off`).

### D. Android APK Size Breakdown Check
1. **Project -> Export... -> Android** -> **Export Project...** -> save `LastClue_Phase9.apk`.
2. Right-click `.apk` -> open with 7-Zip / WinRAR or inspect via Android Studio **Build -> Analyze APK** and note sizes below:
   - Native Godot runtime libs (`libgodot_android.so`)
   - `assets/res://` (case JSONs, palette, audio, scenes)

---

## 3. Measured Results Log (Fill After Running Above Steps)

| Metric | Laptop Before (Phase 8) | Laptop After (Phase 9) | Poco M6 Pro 5G (Medium) | Poco M6 Pro 5G (Low) | Secondary Low-End Phone |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Town Idle FPS** | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Driving Main Road FPS** | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Inside Shop / Boutique Preview FPS** | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Render Draw Calls (Monitors)** | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Video RAM Used (MB)** | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **25-Min Thermal Stability (Pass/Throttle)** | N/A | N/A | _TBD_ | _TBD_ | _TBD_ |
| **Exported APK Size (MB)** | N/A | N/A | _TBD_ | _TBD_ | _TBD_ |
