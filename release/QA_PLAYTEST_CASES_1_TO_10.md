# THE LAST CLUE — Phase 10 QA, Device Compatibility & Playtest Kit (Cases 1–10)

> **Policy:** Never mark a case "Playtested" until real outside human players have played it and their feedback is logged in Section 4.

---

## 1. Automated & Manual Sanity Checklist (Cases 1 to 10)
Verify all 10 cases inside `res://scenes/case_validator_tool.tscn` (`F6`) AND real playthroughs:

| Case | Title | Primary New Skill / Mechanic | Solvable w/o Optional Clues | 3 Investigation Orders Tested | EN & TA UI No Clipping | Validator Pass |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: |
| **1** | The Missing Pages | Basics, CCTV dark gap, receipt lie | [x] | [ ] | [ ] | [ ] |
| **2** | The Cold Room | Cold room TOD correction (Dr. Anitha) | [ ] | [ ] | [ ] | [ ] |
| **3** | Auto Driver's Last Fare | +12 min fast-clock CCTV offset | [ ] | [ ] | [ ] | [ ] |
| **4** | The Tuition Master | Handwriting match, green light colour trick | [ ] | [ ] | [ ] | [ ] |
| **5** | A Quiet Death | Non-violent pill swap, mail slips | [ ] | [ ] | [ ] | [ ] |
| **6** | The Night Show | Film show clock & **Alibi Matrix** board | [ ] | [ ] | [ ] | [ ] |
| **7** | Festival Night | **Break Crowd Photo Map** & stunt order | [ ] | [ ] | [ ] | [ ] |
| **8** | The Confession | Disproving false confession + keypad log | [ ] | [ ] | [ ] | [ ] |
| **9** | Scooter at the Bridge | Forensic soil match & Karuppur cell tower | [ ] | [ ] | [ ] | [ ] |
| **10** | Three Deaths in Kannan Nagar | **3-Scene Case Board** + spare-key log | [ ] | [ ] | [ ] | [ ] |

---

## 2. Rewarded Ads, Consent, Save Hardening & Security Matrix

### A. Rewarded Ads & UMP Consent (Test Ads Only Until Release!)
- [ ] **No Forbidden Placement:** Confirm ads NEVER trigger during town walking, driving, dialogue, notebook browsing, or cinematics.
- [ ] **Optional Retry Only:** Run out of accusations (`0/3`) -> **Case Failed UI** offers *Watch Ad (+1 Attempt)*, *Spend Coins*, AND *Free Restart Case*.
- [ ] **Early Dismissal = Zero Reward:** Start test rewarded ad -> tap close (`X`) early -> verify **0 extra accusations** & clean message.
- [ ] **Full Ad = Single Reward:** Watch test ad to completion -> verify exactly `+1` (Normal) / `+2` (Easy) attempt added ONCE (cannot double-tap).
- [ ] **Offline Mode:** Turn Airplane Mode ON -> fail a case -> **Ad Retry** button shows unavailable (`disabled`), **Free Restart** & **Coin Resume** still play cleanly offline.
- [ ] **UMP Consent Flow:** Verify EEA debug geography test shows Google UMP dialog BEFORE ad requests; **Settings -> Ad Privacy Options** re-opens form cleanly.

### B. Save Stability & Update Survival
- [ ] **Upgrade Migration:** Install Phase 8/9 APK -> earn coins + buy outfit + finish Case 1 -> install Release build OVER it (`adb install -r`) -> confirm coins, outfits, and Case 2 unlock survive cleanly!
- [ ] **Kill Mid-Save / Phone Call / Switch App / Lock Screen:** Pause or minimize mid-dialogue and mid-boutique purchase -> resume -> state stays intact, audio pauses cleanly during calls.
- [ ] **Corrupted Primary Recovery:** Run debug crash test -> verify `.bak` backup heals `user://last_clue_save.json` cleanly with localized warning.

### C. Release Build Security Proof (AAB / Export With Debug = OFF)
- [ ] Launch Release APK/AAB -> confirm `DevCaseDebugPanel`, `ROW 2` debug buttons (`LOCK`, `CAR`, `FLAG`, `DEV`), `+1000 Coins` / `SimCrash` shop buttons, and keyboard shortcuts (`L`, `U`, `F`, `F9`) do **NOT** appear or function.
- [ ] Inspect logcat (`adb logcat -s godot`) while starting Case 1 and accusing falsely -> verify ZERO `solution.json` killer/motive/timeline strings print.

---

## 3. Android Device Compatibility Matrix (30-Min Sessions)

| Device Category | Model | RAM / OS | Screen / Aspect | Min 30 FPS? | Touch & Notch Safe? | Tamil Font Clean? | Ads & Save OK? |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| **Primary Phone** | POCO M6 Pro 5G | 6–8 GB / Android 14+ | `20:9` Punch-Hole | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Low-End Older Phone** | _[Friend/Family 4GB]_ | 4 GB / Android 7–11 (`API 24+`) | `16:9` / `19:9` | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Mid-Range Phone** | _[Other Brand]_ | 6 GB / Android 12–14 | `20:9` Rounded | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Tablet / Large Screen** | _[Tablet or Foldable]_ | Android 11+ | `16:10` / `4:3` | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Play Console Pre-Launch** | Automated Firebase Test Lab | Multiple virtual/real devices | Multiple | _Auto Report_ | _Auto Report_ | _Auto Report_ | _Auto Report_ |

*(Free cloud option: Google Play Console runs a free **Pre-Launch Report** powered by Firebase Test Lab on real devices across resolutions/Android versions every time you upload an `.aab` to Internal/Closed testing!)*

---

## 4. Outside Playtester Feedback Log (Recruit 3+ Players Per Batch)

| Tester Name / Initials | Language Used | Batch / Cases Played | Time Taken | Stuck Points / Confusing Clues? | Any Unfair Guess or Spoiler? | Fun Score (1–5) | Fix Applied & Re-Validated? |
| :--- | :---: | :--- | :---: | :--- | :--- | :---: | :---: |
| _Tester 1_ | EN / TA | _e.g., Cases 1–3_ | _min_ | | | | [ ] |
| _Tester 2_ | EN / TA | _e.g., Cases 4–7_ | _min_ | | | | [ ] |
| _Tester 3_ | EN / TA | _e.g., Cases 8–10_ | _min_ | | | | [ ] |
