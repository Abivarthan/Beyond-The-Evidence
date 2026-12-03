# THE LAST CLUE — Google Play, Release Keystore, AdMob & Operations Runbook

> **CRITICAL RULE:** NEVER place `.keystore`, `.jks`, keystore passwords, or private `.gdkey` files inside the Git repository or screenshots. Store actual secrets only inside `release/secrets/` (ignored by `.gitignore`) AND in 2 separate offline backups (e.g., encrypted password manager + USB drive / encrypted cloud).

---

## 1. Verified Technical Targets (Google Play & Godot 4.7.2)
- **Target API Level:** **Android 16 (API 36)** (required for new apps on Google Play since Aug 31, 2026).
- **Minimum SDK:** **Android 7.0 (API 24)** (matches Poing Studios AdMob plugin minimum).
- **Architectures:** `arm64-v8a` enabled (64-bit mandatory on Google Play; Godot 4.7 NDK r28b satisfies the Feb 1, 2027 **16 KB memory page size** mandate).
- **Package Format:** Signed **Android App Bundle (`.aab`)**, target compressed download `< 200 MB`.
- **Personal Account Rule (`support.google.com`):** Must run a **Closed Test** with **>= 12 testers continuously opted in for 14 consecutive days** before Production access unlocks. *(Recruit 16–20 testers to survive dropouts!)*

---

## 2. Step-by-Step: Keystore Creation & Release Export Preset (Godot 4.7.2)

### A. Create Upload Keystore (Run ONCE — Back Up Immediately!)
1. Open Windows Command Prompt / PowerShell outside your Git commits (inside `c:\GameDev\THE_LAST_CLUE\release\secrets\` or `C:\Users\<you>\Keys\`):
   ```powershell
   keytool -genkeypair -v -keystore release\secrets\the_last_clue_upload.keystore -alias lastclue_key -keyalg RSA -keysize 2048 -validity 10000
   ```
   *(Enter strong passwords and store both passwords + alias + SHA-1/SHA-256 fingerprint in two safe places—e.g. Bitwarden + a labeled USB drive!)*
2. **Play App Signing & Lost Key Recovery:** When creating your app on Google Play Console, choose **Use Google-generated key (Play App Signing)**. Your local `.keystore` is only the **upload key**. If you ever lose the upload key, you can request an upload key reset through Play Console Support (`Setup -> App integrity -> Request key upgrade/reset`) without losing existing players.

### B. Install Poing AdMob Plugin & Android Build Template
1. Open Godot 4.7.2 -> click **AssetLib** tab (top bar).
2. Search **`AdMob Poing`** -> install **`godot-admob-plugin`** into `res://addons/admob/`.
3. Go to **Project -> Project Settings -> Plugins** -> enable **AdMob**.
4. Configure **Project -> Project Settings -> AdMob** (or `addons/admob` config):
   - During Closed Testing & Dev: use Google's official Android **Test App ID** `ca-app-pub-3940256099942544~3347511713` and Test Rewarded Unit `ca-app-pub-3940256099942544/5224354917`.
   - Keep `res://config/ad_config.json -> "test_mode": true` until final Production release!
   - **NEVER click your own live ads.** Even after switching to live Ad Unit IDs in `config/ad_config.json`, register your own Poco M6 Pro 5G's Advertising ID as an AdMob **Test Device** in the AdMob console!
5. Click **Project -> Install Android Build Template** (if not installed yet).

### C. Configure Godot Android Release Export Preset
1. **Project -> Export -> Add -> Android**.
2. Exact settings:
   - **Runnable:** ON (`true`).
   - **Export Format:** `Export AAB` (for Google Play upload) / `Export APK` (only for local USB test installs).
   - **Use Gradle Build:** ON (`true`).
   - **Architectures:** `arm64-v8a` ON (enable `armeabi-v7a` only if testing an older 32-bit device; `arm64-v8a` alone keeps `.aab` smallest and satisfies 64-bit devices!).
   - **Min SDK:** `24` | **Target SDK:** `36`.
   - **Package -> Unique Name:** e.g., `com.<yourstudio>.thelastclue` (immutable once uploaded!).
   - **Version -> Code:** `1` (increment `+1` on every `.aab` upload: `2`, `3`...), **Name:** `1.0.0`.
   - **Launcher Icons:** Main `192+ px`, Adaptive Foreground + Background.
   - **Screen -> Orientation:** `Sensor Landscape`, **Immersive Mode:** ON.
   - **Permissions Audit (Check ONLY What Is Needed):**
     - `ACCESS_NETWORK_STATE`: ON (AdMob / online check)
     - `INTERNET`: ON (AdMob & UMP consent only; game logic & saves are offline)
     - **Keep ALL others OFF** (`CAMERA`, `RECORD_AUDIO`, `ACCESS_FINE_LOCATION`, `READ_CONTACTS`, `READ_EXTERNAL_STORAGE` = **OFF**).
   - **Keystore -> Release:** Point to your upload keystore file + alias + password (**do NOT save passwords in `export_presets.cfg` if committing that file—enter at export time or keep `export_credentials.cfg` ignored**).
3. Click **Export Project...**, UNCHECK **Export With Debug** at the bottom of the save dialog, and export `LastClue_v1.0.0_rc1.aab`!

---

## 3. Google Play Console Click-by-Click Setup & Declarations

### A. Account Creation & Closed Test Setup (Day 1!)
1. Go to `play.google.com/console` -> register a **Personal** developer account (one-time $25 USD fee, PAN/Passport/Aadhaar verification per Play requirements).
2. Click **Create app**:
   - App name: `THE LAST CLUE: Velanur` | Default language: `English` | **Game** | **Free**.
3. Go to **Testing -> Internal testing** first: upload your signed debug-free `.aab` to verify installation on your own phone within minutes (does NOT count toward the 14-day clock).
4. **Start Closed Testing Immediately:**
   - **Testing -> Closed testing -> Manage track (Alpha)** -> **Countries/regions**: select **India + World** (or target countries).
   - **Testers**: Create an email list (collect **16–20 Gmail addresses** from classmates, friends, and Tamil Nadu community testers so >= 12 stay active for 14 continuous days!).
   - Share the **Copy link** (`Join on Android` / `Join on the web`) so every tester clicks **Become a tester** AND downloads from Google Play!
   - Tell testers to keep the app installed and submit real feedback for **at least 14 consecutive days**.

### B. App Content Declarations (Consistency Matrix)
Open **Policy -> App content** in the left sidebar and fill every item consistently:
- **Privacy Policy:** Paste your live `https://` URL (from `release/PRIVACY_POLICY.md`).
- **Ads:** **Yes, my app contains ads** (rewarded video ads via Google AdMob).
- **App Access:** **All functionality is available without special access** (no account/paywall).
- **Content Rating (IARC Questionnaire):**
  - Category: **Game** -> **Crime / Mystery / Adventure**.
  - **Violence:** Mild implied violence / non-graphic crime scenes (dead body props / head injury descriptions in text; no gore, no player-committed murder).
  - **Language:** Clean; no profanity.
  - **Simulated Gambling / Real Money:** No.
  - Expected Rating: `PEGI 12` / `ESRB Teen` / `IARC 12+`.
- **Target Audience & Content:**
  - Select **13–15, 16–17, 18+** (Do **NOT** select Under 13 / Children—murder mysteries are unsuitable for young kids and Google Families Policy restricts standard AdMob!).
  - "Could your store listing appeal to children?" -> **No** (realistic detective mystery theme).
- **Data Safety Form:**
  - Does app collect or share required user data? -> **Yes** (due to Google AdMob & Google Play Services diagnostics; game saves stay local).
  - **Collected/Shared Data Types:**
    - *App activity (App interactions)* & *Device or other IDs (Advertising ID)* — **Shared** (with Google AdMob for advertising) + **Ephemeral/Analytics** (`Android Vitals` crash logs/diagnostics -> **Collected** by Play Services).
    - Encrypted in transit (`HTTPS`): **Yes**.
    - Account deletion / Data deletion request: Not applicable for local saves (no accounts created), or mention Ad privacy reset via Settings -> Ad Privacy Options.
- **News / Financial / Government / Health Apps:** Select **No** for all (`Newspaper/TV screens inside Velanur are purely fictional game storytelling, not a real news service; no real financial/banking/government services`).

---

## 4. Production Application, Staged Rollout & Hotfix Runbook

### A. Applying for Production Access (After Day 14)
Once 12+ testers have stayed opted in for 14 days continuously:
1. Click **Apply for production** in Play Console Dashboard.
2. Answer clearly with real details from `release/QA_PLAYTEST_CASES_1_TO_10.md`:
   - *Who tested:* 15+ peers & Tamil/English mystery players on Poco M6 Pro 5G, 4 GB RAM phones, and tablets.
   - *Feedback & Fixes made:* Fixed UI Tamil wrapping on small phones, verified offline/early-close rewarded ad behavior, validated all 10 cases in 3 play orders.

### B. Staged Rollout Strategy
1. Never start at 100%! Go **Production -> Releases -> Create new release -> Upload verified `.aab`**.
2. Choose **Staged rollout**:
   - **10%** (Watch 48 hours: check **Android Vitals -> Crash rate `< 1.09%` & ANR rate `< 0.47%`**!)
   - -> **25%** (Watch 48 hours + reply politely to early reviews in English/Tamil)
   - -> **50%** (Watch 48 hours)
   - -> **100%** (Full launch!)

### C. One-Page Release Update & Hotfix Runbook (Future Updates & Phase 11 Cases 11–50)
1. **Hotfix Rule:** Never reset `SAVE_SCHEMA_VERSION` backward (`2 -> 2` for hotfixes, `3` when adding new Phase 11 fields; keep migration defaults). Always test installing the new version **OVER** the previous version on a real phone so saves remain intact!
2. **Version Bump:** Increment Android `version_code` (`1 -> 2 -> 3...`) and `app_version` (`1.0.0 -> 1.0.1` hotfix, `1.1.0` Levels 11–20 batch).
3. **Pre-Upload Gate:** Run Validator on all cases -> test **Release AAB/APK** (`Export With Debug` OFF) -> check `OS.is_debug_build()` hides all dev tools -> check AdMob live/test ID flag -> export signed `.aab` -> upload to **Closed/Production** track (`10%` rollout first if major update).
4. **Metrics to Watch (Privacy-Respecting Play Console Metrics):**
   - Crash-free users % (target > 99%) & ANR rate %
   - Closed/Production install -> Day-1 / Day-7 retention
   - Organic player reviews highlighting Cases 1–10 difficulty or Tamil wording
   - AdMob Rewarded Ad eCPM / show-rate / consent opt-in % (all aggregate in AdMob Console—no in-game tracking!).
