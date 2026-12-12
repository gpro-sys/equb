# Equb Ledger

An offline-first Equb (እቁብ) management app for Android, built with Flutter. It
keeps group rosters, contribution cycles, winner draws, payouts and SMS records
entirely on the phone — no account, no server.

## Features

- **Groups and members** — create an Equb with a contribution amount, frequency
  (daily/weekly/monthly) and start date, then assign full, double or half shares.
  Half-share members are paired automatically and split the payout.
- **Cycle collection** — track who paid each cycle, mark everyone paid at once,
  and see live totals, pot size and in-hand balance.
- **Winner draw** — random draw from unused payout turns, or a manual override
  recorded with method `manual`. Double shares use two turns; half-share pairs
  use one turn together.
- **SMS receipts, reminders and notices** — use the system SMS composer or send
  directly from the app with a chosen SIM (multipart support and a configurable
  pause between messages). Templates ship in English, Amharic and Tigrinya and
  are editable in-app.
- **Contacts** — import phone numbers from the device address book.
- **Backup and export** — versioned JSON backup/restore through the Android file
  picker, plus per-Equb CSV statements.
- **Finance-native UI** — parchment/forest/gold theme with light and dark modes,
  Barlow Condensed display type and Noto Sans Ethiopic body text.
- **Three UI languages** — switch the whole interface between English, Amharic
  and Tigrinya in Settings → Appearance. Material controls, dialogs, buttons
  and dynamic labels are localized; the choice is remembered on the device.
- **Privacy** — everything stays in a local SQLite database on the device.

## Screens

| Area | What it does |
| --- | --- |
| Your Equbs | Overview cards, active/completed filters, quick totals |
| Members | Directory of people, phone numbers, participation and balances |
| Messages | SMS log, broadcast, receipt and reminder history |
| Settings | Theme, app language, SMS mode, SIM, throttle, templates, backup/restore, CSV, erase, about |
| Equb detail | Cycle collection sheet, membership list, ledger history and draw |

## Getting started

```bash
flutter pub get
flutter run
```

Tests use `sqflite_common_ffi` against the host SQLite library:

```bash
flutter analyze
flutter test
```

The app targets Android (`minSdk 24`, `arm64-v8a`). Release builds are signed
with the keystore referenced by `android/key.properties`.

## Building an APK

A manual GitHub Actions workflow is included:

**Actions → Build Release APK → Run workflow**

It analyzes, tests and uploads `app-release.apk` as a build artifact. The
workflow is `workflow_dispatch` only and does not run on every push.

## Project layout

```
lib/
  core/        money, phone and date helpers
  data/        models, SQLite schema, settings
  services/    native bridge, backup, SMS templates
  state/       AppState — single source of truth for the ledger
  screens/     home, Equbs, members, messages, detail, create, settings
  widgets/     finance widgets, SMS flow, member form, draw dialog
  theme/       colours, typography and component themes
android/
  app/src/main/kotlin/com/gprosys/equb/MainActivity.kt  native bridge
```

## Credits

Designed and developed by **CHURA LABS** — a software development company.

## License

Private project. All rights reserved.
