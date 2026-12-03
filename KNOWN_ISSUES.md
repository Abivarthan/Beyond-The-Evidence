# Known Issues & Untested Items

## 1. Export & Editor Setup Still Required in Godot GUI
- **Compiled `.translation` registration missing in `project.godot`:** `localization/translations.csv` has not yet been imported by Godot into `.translation` binaries and added under **Project -> Project Settings -> Localization -> Translations**. Desktop works via `LocalizationManager`'s CSV loader, but Android APK exports require registering `.translation` files (or adding `*.csv` to export filters).
- **`export_presets.cfg` missing:** No Android export preset file exists in the repository root; Android export settings must be configured/saved in Godot before building APKs.
- **Git repository not initialized:** `.git/` does not exist yet in `c:/GameDev/THE_LAST_CLUE` (only `.gitignore` and `.gitattributes`).

## 2. Features Not Yet Tested at Runtime (Require Manual Execution)
- **Phases 2, 3, and 4 runtime tests** on HP Laptop (Intel i3-1215U / Intel UHD) and Android (`Poco M6 Pro 5G`) have not been executed after the latest edits and repairs.
- **Android Tamil complex-script shaping** (`TextServerAdvanced` + `SystemFont` fallback) has not yet been visually verified on `Poco M6 Pro 5G`.
- **Android FPS measurement** (target: 30+ FPS stable while driving and during dialogue) has not yet been recorded.

## 3. Performance & Future Improvements
- **SystemFont vs. Bundled Font:** `tamil_fallback_font.tres` uses `SystemFont` fallback (`Noto Sans Tamil` / `Nirmala UI`). Bundling `NotoSansTamil-Regular.ttf` into `localization/fonts/` is recommended later for uniform typography across all Android OEMs.
- **Shopkeeper `_process` idle bob:** The 3 shopkeepers run a lightweight `sin()` bob every frame; negligible for 3 NPCs now, should be distance-culled in Phase 9 when town pedestrian counts grow.
- **Data security note:** Keeping dialogue JSONs separate from hidden case solutions keeps gameplay clean, though any local asset in a shipped build can still be inspected if a user unpacks the game archive.
