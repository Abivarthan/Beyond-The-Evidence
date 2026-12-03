# THE LAST CLUE – Phase 8 QA, Playtest & Balancing Kit (Case 1)

## 1. Outside Playtest Plan (3–5 Unassisted Players)
- **Participants:** 3 to 5 friends/testers who have never read `cases/case_001/` or seen your solution notes.
- **Hardware:** Different Android phones (including low-end devices + `Poco M6 Pro 5G`), testing both **English** and **தமிழ் (Tamil)** where applicable.
- **Rules for the Observer (You):**
  - Install the APK (built with **Debug = OFF** or debug-off HUD so Dev tools are hidden).
  - Do **not** explain where clues or suspects are. Ask testers to rely only on in-game tutorials, Muthu's complaint, Notebook hints (if enabled), and town signs.
  - Record start time, stop time, difficulty chosen, number of accusations, FPS felt/observed, and exact places they hesitated.

---

## 2. Playtester Feedback Form (Copy & Share)
| Question | Tester Answer |
| :--- | :--- |
| Phone Model & Language (`EN` / `TA`) | |
| Difficulty Chosen (`Easy` / `Normal` / `Detective`) | |
| Solved without help? (`Yes` / `No`) | |
| Total Time Taken (minutes) | |
| Where did you get stuck or confused first? | |
| Did any clue or camera feel too hard to find or read? | |
| Did any suspect or contradiction feel too obvious? | |
| Did you experience any frame drops (< 30 FPS), cutoffs on Tamil text, or crashes? | |
| Would you want to play Case 2 right away? Why / why not? | |

---

## 3. Bug Log Template
| Bug ID | Device & OS | Difficulty & Locale | Reproduction Steps | Expected Result | Actual Result | Log / Screenshot |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| BUG-001 | | | | | | |

---

## 4. Capturing Logs on Android Phones (`Poco M6 Pro 5G`)
1. Connect phone via USB with **USB Debugging** enabled.
2. Run in Windows PowerShell / Terminal:
   ```powershell
   adb logcat -s godot *:E
   ```
3. Reproduce the bug or crash -> save output to a text file (`adb logcat -d -s godot > phone_log.txt`).

---

## 5. Worked Score & Coin Reference (Case 1 — Level 1 Base `100` Coins)
*Values read from `cases/balance.json`. Optional clues (`c102`, `c107`, `c108`) are never required and never cut score.*

| Run Scenario | Difficulty | Points & Rating | Coins Paid (First Clear) | Reputation Delta |
| :--- | :--- | :--- | :--- | :--- |
| **Perfect Run** *(all required clues, extra proof, organized timeline, 0 wrong accusations)* | **Easy** (`0.85x` score/rep) | `~978` pts (**2–3★**) | `100 + 40 + 15 + 20 + 15 + 25 = 215` Coins | `+12` Rep |
| **Perfect Run** | **Normal** (`1.0x`) | `~1150` pts (**3★**) | `215` Coins | `+14` Rep |
| **Perfect Run** | **Detective** (`1.25x`, extra proof) | `~1438` pts (**3★**) | `215` Coins | `+18` Rep |
| **1 Wrong Accusation** *(then solved with min proof, incomplete timeline)* | **Easy** (`0.5x` pen) | `~621 - 75 = 546` pts (**1★**) | `-25` fine -> `+140` solve (`+115` net; `0` if replayed) | `-3` wrong + `+3` solve |
| **1 Wrong Accusation** | **Normal** (`1.0x` pen) | `~730 - 150 = 580` pts (**1★**) | `-50` fine -> `+140` solve | `-5` wrong + `+4` solve |
| **1 Wrong Accusation** *(final 2nd try solves)* | **Detective** (`1.5x` pen) | `~913 - 225 = 688` pts (**1★**) | `-75` fine -> `+140` solve | `-8` wrong + `+5` solve |
