# CardSnap — Go-Live Compliance Mapping

Gate: `~/workspace/your_files/store-readiness/GO-LIVE-COMPLIANCE-STANDARD.md`. Nothing ships until every row is PASS or honestly N/A with evidence.

| # | Item | v1 status |
|---|---|---|
| 1 | Store billing for digital goods | N/A v1 (free, no purchases). Premium later = App Store IAP only, restore purchases required then. |
| 2 | Sign in with Apple | N/A v1 (no account / no third-party login). If accounts arrive: Apple + email, deletion in-app. |
| 3 | In-app account deletion | N/A (no account). Local equivalent shipped: Settings → Delete all scan history; per-card delete. |
| 4 | No wrapped website | PASS by design — native SwiftUI. |
| 5 | Reviewer demo path | PASS planned: "Try a sample card" on empty state lets a reviewer test review→save without a physical card. Reviewer notes must say so. |
| 6 | Tablet layouts | Partial: NavigationStack + Form adapt to iPad; verify two-column history on iPad simulator in CI screenshots before submission. |
| 7 | Truthful screenshots | TODO at submission: real scan/review/success screens, no mock data claims. |
| 8 | No "coming soon" screens | PASS v1 — Premium features are absent, not stubbed. |
| 9 | Privacy + support links | Drafts in `docs/`; host privacy page before submission (GitHub Pages). Support email in Settings. |
| 10 | UGC report/block | N/A — no user-generated public content, no social features. |
| 11 | Restore purchases | N/A v1 (no IAP). Required with Premium. |
| 12 | Paid features labelled | N/A v1. Required with Premium. |

**Privacy labels (App Store):** Data Not Collected (v1: no analytics, no network calls, contacts/photos stay on device). Camera + Contacts + Photo Library purpose strings are in `project.yml` and must match actual use.
**Permissions minimalism:** Contacts asked only at save/duplicate-check time, never at launch. Photo access via PhotosPicker (no full-library grant needed).
**Security/PQC:** no network in v1 → no TLS surface. Any future sync goes behind Caddy (X25519MLKEM768) per standing PQC rule; AES-256 at rest via iOS Data Protection (complete file protection for history JSON to be set at submission build).
**Accessibility:** Dynamic Type (system fonts), VoiceOver labels on icon buttons, contrast ≥ 4.5:1 in both themes, 44pt tap targets.
**Known submission blockers (Manu's steps):** Apple Developer account ($99/yr), final bundle ID + app name lock, privacy page hosting, screenshots incl. iPad, reviewer notes with sample-card path, age rating (4+ expected).
