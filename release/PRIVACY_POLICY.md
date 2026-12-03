# Privacy Policy — THE LAST CLUE (Draft for Review & Free Hosting)

> **Before Publishing:** Read every section carefully, replace bracketed contact/URL placeholders (`[YOUR_SUPPORT_EMAIL]`, `[YOUR_DEVELOPER_NAME]`), host this document at a public `https://` URL, and verify it matches your Play Console **Data Safety** answers.

---

**Effective Date:** [YYYY-MM-DD]  
**Developer:** [YOUR_DEVELOPER_NAME]  
**Contact Email:** [YOUR_SUPPORT_EMAIL]  
**Game:** THE LAST CLUE (Android)

## 1. Overview
**THE LAST CLUE** is a single-player offline detective mystery game. We respect your privacy and do **not** require user accounts, logins, cloud profiles, or social media connections to play.

## 2. Information Stored Locally on Your Device
Your game progress (solved cases, investigation clues, notebook notes, settings, language choice, coin ledger, and cosmetic wardrobe unlocks) is stored **locally on your device** in Godot's private app storage (`user://`). We do not have access to or collect your local save files. Uninstalling the app or clearing app storage deletes these local files.

## 3. Advertising & Consent (Google AdMob + UMP)
THE LAST CLUE includes **optional rewarded video ads** (offered only if you choose to watch an ad to retry a failed accusation—never forced). These ads are served via **Google AdMob** (Google LLC) and Google's **User Messaging Platform (UMP)**.

Depending on your region (such as the European Economic Area, the UK, Switzerland, or applicable US states), the UMP consent dialog asks for your ad privacy preferences before any ad loads. Depending on your choice and Google AdMob's SDK behavior, Google AdMob may process:
- Device Advertising ID or App Set ID
- Approximate location (derived from IP address) and diagnostics/performance events (ad load/impression)
- Interaction data for fraud prevention and ad delivery

You can review or change your ad consent choices anytime from **Settings -> Ad Privacy Options** inside the game. If you are offline or decline consent where required, rewarded ads simply stay unavailable while the full game remains playable using free restarts or earned coins.

For more details, review Google's Privacy Policy: https://policies.google.com/privacy

## 4. Crash Reports & Stability Diagnostics (Google Play Android Vitals)
We do not include third-party crash trackers or behavioral analytics SDKs. Basic anonymous crash logs and ANR ("App Not Responding") diagnostics may be collected automatically by **Google Play Services / Android Vitals** in accordance with Google's device telemetry settings to help us fix stability bugs.

## 5. Voluntary Support Emails ("Report a Problem")
If you tap **Settings -> Report a Problem**, the game opens your own email app with a draft prefilled with non-personal technical context (`App Version`, `OS`, `Screen Resolution`, `Language`, and `Active Case ID`). Sending this email is **100% optional**; if you email us, your email address and message are used solely to reply to your support request.

## 6. Children's Privacy
THE LAST CLUE contains fictional murder-mystery themes and is intended for general audiences aged **13+ / Teen** (not directed at children under 13). We do not knowingly collect personal information from children.

## 7. Policy Updates
If future updates add new features (such as optional in-app purchases), this policy will be updated before the update is published on Google Play.

---

## How to Host This Privacy Policy for Free (Step-by-Step)
1. **Option 1 — GitHub Pages (Free, Clean, Permanent `https://`):**
   - Create a public GitHub repository named `the-last-clue-legal` (do NOT put game code or secrets in it!).
   - Add an `index.html` or `privacy.md` containing the text above.
   - Go to **Settings -> Pages -> Branch: main -> Save**.
   - Copy your live HTTPS URL (e.g., `https://<username>.github.io/the-last-clue-legal/`) and paste it into:
     - `res://config/ad_config.json` (`privacy_policy_url`)
     - Google Play Console -> **App content -> Privacy policy**
     - Your AdMob dashboard UMP privacy link.
2. **Option 2 — Google Sites:** Create a single free page on `sites.google.com`, paste the policy, click **Publish -> Anyone can view**, and use that `https://sites.google.com/view/...` URL.
