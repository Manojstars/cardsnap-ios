# CardSnap — Visiting Card Scanner (iOS)

Scan a business card → review the fields → save to Apple Contacts. On-device only: no account, no server, no per-scan cost.

## Why this can win
- **Unlimited free scans.** Apple Vision OCR runs on the phone, so a scan costs ₹0. CamCard caps free at ~100 scans then charges $49.99/yr; Covve has no free plan ($119/yr); ABBYY gives 10 free recognitions ($29.99/yr). CardSnap's free tier can be genuinely unlimited for scan + save.
- **Private by design.** Card photos and contacts never leave the device in v1 — a real DPDP/GDPR story, not a policy page.
- **India-ready.** +91 / 10-digit mobile parsing, 6-digit PIN address hints, GSTIN detection, WhatsApp follow-up button, "visiting card" store keywords.
- **CRM-ready.** CSV export shaped for MY-CRM / HubSpot-style import; vCard share for everyone else.

## Pricing (assistant proposal — Manu to adjust)
- **Free:** unlimited scan, save to Contacts, history, vCard share
- **Premium ₹299/mo · ₹1,999/yr ($4.99 / $29.99):** batch scan (stack mode), CRM sync, follow-up sequences, Excel export, team sharing
- Store billing only (App Store IAP) per Go-Live Compliance Standard.

## Tech
- SwiftUI, iOS 17+, iPhone + iPad
- Capture: VisionKit `VNDocumentCameraViewController` (edge detect + deskew) + PhotosPicker import
- OCR: Vision `VNRecognizeTextRequest` (.accurate, language correction) + `VNDetectBarcodesRequest` for QR/vCard codes
- Parser: pure-Swift `CardParser` (regex + layout heuristics, per-field confidence) — unit-tested
- Contacts: `CNContactStore` + `CNSaveRequest`; duplicate check before save. No Contacts notes entitlement (notes stay in app history) — avoids an Apple approval gate.
- History: local JSON + card photos in app sandbox; delete-all in Settings

## Build
This repo uses XcodeGen so the project is reproducible from a clean checkout:
```bash
brew install xcodegen
python3 tools/make_icon.py   # generates the app icon PNG (not committed)
xcodegen generate
open CardSnap.xcodeproj
```
CI (`.github/workflows/ios-ci.yml`) generates the project on a macOS runner, builds for Simulator, and runs parser tests. A local pass is not claimed until that clean CI run is green (clean-CI rule).

## Status
- v1 source complete in this folder; **not yet compiled** — first proof is the macOS CI run after push to GitHub.
- Bundle ID `com.manu.cardsnap` is a placeholder; lock the final ID before first App Store upload (it cannot change after).
- Before "live": full Go-Live Compliance gate — see `docs/COMPLIANCE.md`.
