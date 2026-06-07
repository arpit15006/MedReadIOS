# MedRead

**An accessible medicine reader & medication manager for iOS 26.**

Point your iPhone camera at a medicine pack and MedRead reads the key fields aloud — in English, Hindi, or Gujarati — tells you in plain language what the medicine is used for (from an attributed source, with a standing "not medical advice" disclaimer), and helps you manage reminders and a medicine cabinet. Built voice-first for elderly, low-vision, blind, and low-literacy users.

> This repository contains the **Launch Slice** — a complete, polished foundation. The full product scope (caregiver sync, Watch, HealthKit, adherence history, barcode, etc.) is architected for but deliberately deferred. See [`STATUS.md`](STATUS.md) for an honest, feature-by-feature breakdown.

---

## Requirements

- **Xcode 26** (or newer) with the iOS 26 SDK
- **iOS 26.0+** device or simulator
- Swift 6

## Build & run

1. Open `MedRead.xcodeproj` in Xcode.
2. Select the **MedRead** scheme.
3. Choose a destination:
   - **A real iPhone (iOS 26)** — recommended; the camera, speech, and notifications all need a device for full testing.
   - **A simulator** — requires an installed iOS 26 simulator runtime that matches your Xcode SDK. If Xcode reports the iOS platform isn't installed, run `xcodebuild -downloadPlatform iOS` (or install it from Xcode ▸ Settings ▸ Components).
4. Build & run (⌘R). Grant camera, microphone, and notification permissions when prompted.

### Running the tests

The interpretation-engine unit tests live in the **MedReadTests** target (Swift Testing). Run them with ⌘U, or:

```bash
xcodebuild test -scheme MedRead -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

> Note: the engine is pure Foundation, so its tests can also be run on the Mac host via a SwiftPM package — useful when no simulator runtime is available. See `STATUS.md`.

## Permissions used

| Permission | Why |
|---|---|
| Camera | Read the text on medicine packs (processed on-device, never uploaded) |
| Microphone | Search your medicines by voice |
| Speech Recognition | On-device dictation for voice search |
| Notifications | Medicine reminders with actions |

## Architecture

```
MedRead/
  App/              MedReadApp, RootView, AppState, AppSettings, Services
  DesignSystem/     Colors (asset catalog), Typography, Spacing, Haptics, Components
  Core/
    Persistence/    SwiftData models (Profile, Medicine, Reminder) + container
    Interpretation/ Pure, unit-tested confidence-scored engine (the technical core)
    Knowledge/      KnowledgeProvider protocol + bundled sample provider
    Speech/         SpeechManager (TTS), VoiceSearchController (STT)
    Vision/         TextRecognizer (on-device OCR)
    Camera/         CameraController + SwiftUI preview
    Reminders/      NotificationManager (actionable local notifications)
    Localization/   AppLanguage
  Features/
    Reading/        ReadingView, ReadingViewModel, ResultView, FieldViews
    Cabinet/        CabinetView, MedicineDetailView, MedicineEditView
    Reminders/      ReminderEditView, RemindersOverviewView
    Onboarding/     OnboardingView
    Settings/       SettingsView
  Intents/          App Intents for Siri/Shortcuts
  Resources/        Sample datasets (JSON)
  en.lproj / hi.lproj / gu.lproj   Localized strings
MedReadTests/        InterpretationEngineTests
```

### Design principles

- **Accessibility wins every tie.** Native SwiftUI controls (auto-adopt iOS 26 Liquid Glass + correct a11y), VoiceOver-complete core flow, Dynamic Type to accessibility sizes, high-contrast color variants, large tap targets, haptics, audio-first output with a visual transcript.
- **Privacy by architecture.** This slice is **fully offline** — no network calls at all. Images, OCR, medicines, reminders, and health data never leave the phone (spec Tier 1).
- **No LLM-generated medical facts.** Medical text comes only from an attributed data source and always carries a "not medical advice" disclaimer. (LLM simplify/translate is a deferred, opt-in Tier-2 feature.)
- **Honest confidence.** The interpretation engine never asserts a low-confidence safety-critical field; it flags uncertainty instead.

---

## Data

### 1. Brand → active ingredient (medicine identification) — REAL DATA, shipped

- File: [`MedRead/Resources/brand_salt.json`](MedRead/Resources/brand_salt.json) — array of `{ "brand": ..., "salt": ... }`, **~201k unique Indian medicine brands** with composition.
- Built from a public India medicines CSV via [`scripts/convert_meds.py`](scripts/convert_meds.py): it extracts the clean product name, parses the (messy) composition with an ingredient-vocabulary heuristic, deduplicates by brand, and writes a compact JSON.
- Protocol: `BrandDictionary` (`Core/Interpretation/BrandDictionary.swift`); `BundledBrandDictionary` loads it lazily off the main actor. Matching is done by `BrandIndex` (exact + token + trigram/prefix fuzzy) so ~200k entries stay fast.
- **To regenerate / replace:** run `python3 scripts/convert_meds.py <path-to-csv>` to rebuild `brand_salt.json`, or implement `BrandDictionary` against your own store and inject it into `InterpretationEngine` (see `App/Services.swift`).
- **Caveats / before commercial release:** verify the **licence** of the source CSV; composition is best-effort parsed (~98% coverage, some entries have an empty `salt`); ingredient spellings follow the source. **Do not** bundle NonCommercial (e.g. CC BY-NC-SA) data in a commercial app; do not scrape websites.

### 2. Active ingredient → uses + side effects + class (the knowledge) — DERIVED DATA, shipped

- File: [`MedRead/Resources/salt_uses.json`](MedRead/Resources/salt_uses.json) — array of `{ "salt", "uses", "sideEffects": [...], "therapeuticClass", "source" }`, **~2,635 salts**. (`salt_uses_sample.json` remains as a small fallback.)
- Built by [`scripts/build_salt_uses.py`](scripts/build_salt_uses.py): joins a public India medicines **usage** CSV (250k rows, brand-keyed, has `use*`/`sideEffect*`/`Therapeutic Class`) to `brand_salt.json` on brand name, then keeps the most common uses/effects per salt with noise filtering.
- Protocol: `KnowledgeProvider` (`Core/Knowledge/KnowledgeProvider.swift`); `BundledKnowledgeProvider` loads `salt_uses.json` (falls back to the sample). Rendered by `Features/Reading/KnowledgeView.swift`.
- **To regenerate / replace:** `python3 scripts/build_salt_uses.py <usage.csv>`, or curate an offline subset from an authoritative source (openFDA `indications_and_usage`, DailyMed, MedlinePlus), or implement `KnowledgeProvider` for an opt-in online (Tier-2) source. Keep `source` attribution accurate — it's shown to the user.
- **Caveat / before commercial release:** the usage CSV is a scraped, **NonCommercial** dataset and the join is slightly noisy. Replace with a license-clean source before shipping.

### 3. Later: optional online enrichment & LLM simplify/translate (Tier-2)

Add a networked `KnowledgeProvider` that sends **only a non-identifying drug name / salt** (never images or identity), gated behind an explicit opt-in, falling back to the bundled offline data when off. An LLM may **only** simplify/translate text that already came from an authoritative source — never generate medical facts.

---

## Disclaimer

MedRead is an **accessibility, reading, and medication-management aid** — not a medical device. It does not diagnose, does not recommend whether to take a medicine, and does not generate medical facts. Always consult a doctor or pharmacist.
