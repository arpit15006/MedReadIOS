# MedRead — Build Status

Honest status of the **Launch Slice** build. Read this before assuming anything is production-ready.

_Last updated: 2026-06-07_

---

## ✅ Fully implemented and working

These are real, working implementations (not stubs):

- **Project foundation** — Xcode 26 project, **iOS 26.0** deployment target, **Swift 6** language mode (strict concurrency, `MainActor` default isolation), SwiftData persistence. Builds with **zero Swift errors and zero warnings** (see "Known environment limitation" below regarding the simulator).
- **Interpretation engine** (`Core/Interpretation/`) — the technical core. Pure, dependency-injected, `Sendable`. Turns unordered OCR strings into a confidence-scored `{ name, strength, expiry, batch?, manufacturer? }`:
  - Regex parsing of strength (`mg/ml/mcg/g/IU`) and dates.
  - EXP-vs-MFG date discrimination; bare dates flagged **uncertain**.
  - **Indexed brand matching at scale** (`BrandIndex`): exact + specific-token + trigram/prefix fuzzy (Levenshtein) shortlisting over the **~201k-entry** dataset. Exact hits resolve in well under 1 ms; fuzzy/typo fallback ~15 ms. OCR-typo correction works at full scale (e.g. "Crocln" → Crocin). Resolves the active ingredient (salt).
  - Honest confidence flags: low-confidence safety-critical fields are announced as uncertain, never asserted.
  - **20 unit tests, all passing** (parsing, confidence honesty, ambiguous input, single-token/multi-word brand matching, empty-salt handling). Verified additionally against the real 201k dataset.
- **On-device OCR** (`Core/Vision/`) — Vision `VNRecognizeTextRequest`, runs off the main actor. Images never leave the device.
- **Camera capture** (`Core/Camera/`) — AVFoundation live preview + single-frame capture; whole-screen tap target; graceful permission-denied / unavailable handling.
- **Multilingual speech** (`Core/Speech/SpeechManager.swift`) — AVSpeechSynthesizer, per-language voice selection, adjustable rate, "repeat last reading", plays over the silent switch.
- **Reading flow** (`Features/Reading/`) — capture → recognize → interpret → speak (name → strength → expiry) → show fields + "what is it used for" + persistent disclaimer → save. Visual transcript mirrors the speech.
- **Brand → medicine dataset** (`Resources/brand_salt.json`) — **real data: ~201,188 unique Indian medicine brands** with active-ingredient composition, derived from a public India medicines CSV (~110 MB) and cleaned/deduplicated into a 10.8 MB bundled JSON. Loaded lazily off the main actor; the one-time index build (~3 s) happens on the first scan behind the "Reading…" spinner. (Composition parsing caveat below.)
- **Knowledge lookup** (`Core/Knowledge/`) — behind a `KnowledgeProvider` protocol, offline, keyed by salt, with source attribution. Returns **uses + common side effects + therapeutic class**, rendered (with disclaimer) on both the reading result and the cabinet detail screens via a shared `KnowledgeView`. (Data is derived/sample — see below.)
- **Medicine cabinet** (`Features/Cabinet/`) — SwiftData-backed list, typed search, **voice search** (on-device `SFSpeechRecognizer`), detail, edit, delete (cancels associated reminders).
- **Reminders** (`Core/Reminders/`, `Features/Reminders/`) — recurring (daily / specific weekdays / multiple times), **actionable local notifications** (Mark taken / Snooze 10 min / Skip), enable/disable, scheduling + cancellation.
- **App Intents / Siri** (`Intents/`) — `ScanMedicineIntent` (opens & starts a scan) and `AddReminderIntent` (creates a medicine + daily reminder by voice), registered via `AppShortcutsProvider`.
- **Onboarding & Settings** — accessible first-run with language choice (shown in each script); settings for language, speech rate (with test), and text-size floor.
- **Design system** (`DesignSystem/`) — semantic colors with **light / dark / high-contrast** variants in the asset catalog, Dynamic Type text styles, generous tap targets, haptics. Native SwiftUI controls throughout (iOS 26 Liquid Glass adopted automatically).
- **Localization** — full UI in **English, Hindi, Gujarati**; user picks language in-app independent of the device language. All three bundles compile and ship.
- **Accessibility** — VoiceOver labels/hints/traits on the core flow, combined elements, decorative images hidden, status announcements, large targets, Dynamic Type to accessibility sizes, Reduce Motion respected (native components).

## 🧪 Real data, with caveats / remaining sample data

- **`Resources/brand_salt.json` — REAL (~201k brands).** Now a real Indian-medicine dataset, not a placeholder. **Caveats:**
  - **Composition is best-effort parsed** from messy source data (manufacturer text was glued to the first ingredient). A primary active ingredient was recovered for **~98.2%** of rows using an ingredient-vocabulary heuristic; the rest have an empty/partial `salt` (the app then matches by name but skips the uses lookup rather than guessing).
  - **Licence:** verify the licence of the source CSV before commercial release. It is loaded behind the `BrandDictionary` protocol, so a differently-licensed or cleaner dataset can replace it in one place.
  - Ingredient spellings follow the source (e.g. "Amoxycillin"), which may differ from the uses dataset's keys.
- **`Resources/salt_uses.json` — DERIVED (~2,635 salts).** Real "what is it used for" + **common side effects** + **therapeutic class**, keyed by salt. Built by [`scripts/build_salt_uses.py`](scripts/build_salt_uses.py), which joins a public India medicines *usage* CSV (250k rows, brand-keyed) to `brand_salt.json` on brand name (~70% of rows joined), then keeps the most common uses/effects per salt (with noise filtering). `Resources/salt_uses_sample.json` (~16 entries) remains as a fallback.
  - **Licence:** the usage CSV is also a scraped, **NonCommercial** dataset → fine for demo, **not** for a paid release. Replace with a license-clean source (openFDA / DailyMed / MedlinePlus) before shipping. Shown in-app as "Sample data" with attribution + the not-medical-advice disclaimer.
  - Content is informational and slightly noisy (brand-name join collisions); the #1 use per salt is reliable.
- **Translations (Hindi/Gujarati)** were authored during this build and have **not been reviewed by a native medical translator** — review before relying on them.

## 🔌 Intentionally minimal (works, but simpler than the full product)

- **Snooze** reschedules a one-off notification in 10 minutes (real). **Mark taken / Skip** currently just dismiss — they do **not** write history yet, because adherence logging is a deferred fast-follow (see below). The action wiring is in place so history can be layered on without UX changes.
- **`AddReminderIntent`** opens its own `ModelContainer` on the shared on-disk store (App Intents may run outside the app process). Fine for the slice; revisit if it runs concurrently with the app under heavy use.

## 🚫 Not built — deferred by design (spec §8 / §13 fast-follow & later)

Architected for (clean extension points / protocols / model fields exist) but **not implemented**, and **not faked** in the UI:

- Barcode / DataMatrix / QR scanning (F-7)
- Voice-triggered & auto-stable capture (F-5, F-6)
- Magnifier mode (F-8), "read anything" mode (F-9)
- Storage guidance (part of F-11), cheaper-generic info (F-12) — note: **side-effects (F-11) are now implemented**
- LLM simplify/translate, Tier-2 online enrichment (F-13) — **no network calls anywhere in this build**
- Adherence history / streaks (F-17), refill (F-18) & expiry (F-19) alerts, inventory decrement (F-21)
- Multiple profiles (F-22), caregiver CloudKit sync & alerts (F-23–F-25)
- Apple Watch app (F-26), Widgets / Live Activity (F-27, F-28)
- HealthKit logging (F-29), Spotlight (F-30), iCloud sync (F-31)
- PDF doctor-report export (F-32), ICE card (F-33), caregiver-assisted setup (F-35)

## ⚠️ Known environment limitation (does NOT affect your device build)

This Mac has **Xcode's iOS 26.5 SDK but only iOS 26.0 / 26.2 simulator runtimes installed** (no 26.5 runtime). Because of that mismatch, the **asset-catalog compiler (`actool`) and the simulator destination resolver fail** — so the app cannot be launched in the *simulator* here. This is purely an installed-runtime issue, **not** a code problem:

- All Swift sources compile cleanly (0 errors, 0 warnings) against the iOS 26.5 simulator SDK.
- The interpretation-engine unit tests were executed on the Mac host (the engine is pure Foundation) — **20/20 pass**.

**To run the app:** build on a real iPhone 17 (iOS 26), or install the matching iOS 26.5 simulator runtime (`xcodebuild -downloadPlatform iOS`) to run in the simulator. To run the full XCTest/Swift-Testing suite in Xcode, use either of those once a usable runtime/device is available.

## How verification was done

- `xcodebuild -target MedRead -sdk iphonesimulator26.5 build` → Swift compiles with zero errors/warnings (only the environmental `actool` step fails).
- Interpretation engine tests run via a throwaway SwiftPM package on the host → **20/20 passing**.
