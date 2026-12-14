# CardSnap — Design Brief (Master Prompt §1–2)

**Product in one sentence:** CardSnap scans a paper business / visiting card with the iPhone camera, reads it on-device, and saves a clean contact in under 10 seconds — for founders, salespeople, and event networkers who come home with a stack of cards.

**Store title (proposal):** `Visiting Card Scanner: CardSnap` — "visiting card" is the India search term; "business card scanner" is the global one. Subtitle: `Scan cards. Save contacts.`

**Single primary action per screen**
- Home: **Scan a card**
- Scanner: capture (system document camera)
- Review: **Save contact**
- Success: **Scan next card** (secondary: Call / WhatsApp / Email)
- History: **Export for CRM**

**Emotional tone:** precise, calm, trustworthy. It handles people's phone numbers — it must feel like a good desk tool, not a game.

**Palette direction (derived for this build):** paper-and-ink. Warm paper neutrals, deep ink navy for text/structure, one amber "stamp" accent for the primary action and confidence highlights. Scanner screen gets a dark variant (camera UI reads better dark) sharing the same token family.
- Ink: OKLCH 0.24 0.04 255 · Paper: OKLCH 0.98 0.01 85 · Amber: OKLCH 0.72 0.15 70 · Teal success: OKLCH 0.62 0.12 175 · Error: OKLCH 0.55 0.19 25
- Light + dark themes, body contrast ≥ 4.5:1 (ink on paper ≈ 12:1; white on amber-darkened button ≥ 4.5:1 — button uses amber 0.55 step in light mode).

**Typography:** SF Pro (system) is deliberate here — native iOS trust + Dynamic Type + accessibility. Display: SF Pro Rounded semibold for numbers/titles; body: SF Pro. Scale 12/14/16/20/28/40. (Master Prompt says no default system fonts unless asked — for a native iOS utility, HIG + Dynamic Type outweigh a custom face; flagged as least-sure decision #1.)

**Three references for craft:** Apple Notes scan (capture feel), Things 3 (calm hierarchy, one primary action), Covve (review-screen field confidence — borrowed concept, own execution).

**Must NOT look like:** generic SaaS dashboard, gradient-blob landing page, emoji-icon UI.

**Audience / devices:** iPhone-first (iOS 17+), India + global English cards in v1; iPad layout = two-column history/review (required by compliance gate).

**Screens & states (§3)** — every screen ships Empty / Loading (named steps) / Success / Error (what + why + next step) / Partial:
1. Home/History — empty state with sample-card demo button
2. Scanner — permission-denied state with Settings deep link; Photos import fallback
3. Processing — steps: Reading text → Finding phone & email → Checking duplicates
4. Review — low-confidence fields amber-underlined; raw OCR expandable; no-name partial state still saveable
5. Duplicate warning — Update existing / Save as new / Cancel
6. Success — Call, WhatsApp, Email, Share vCard, Follow-up reminder
7. History detail — card photo, fields, re-export, delete
8. Settings — default country code, keep photo toggle, delete all history, privacy

**Feature depth (§6):** QR/vCard code on card parsed directly (more accurate than OCR); GSTIN detection (India cards); duplicate detection by phone/email; vCard + CRM CSV export (matches MY-CRM columns); follow-up local notification; batch scan + CRM sync = Premium (later); undo delete (5s); works fully offline.

**Copy voice (§7):** short, active. "Scan a card", "Save contact", "We could not read a phone number. Add it below or retake the photo."
