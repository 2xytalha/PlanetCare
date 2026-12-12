<div align="center">

<img src="docs/brand/readme-banner.svg" width="100%" alt="Nurturia — Grow together, naturally">

<br>

[![iOS](https://img.shields.io/badge/iOS-17%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Native-F05138?logo=swift&logoColor=white)](https://developer.apple.com/swiftui/)
[![Release](https://img.shields.io/github/v/release/2xytalha/Nurturia?color=416B50)](https://github.com/2xytalha/Nurturia/releases/latest)
[![Build](https://github.com/2xytalha/Nurturia/actions/workflows/ios-build.yml/badge.svg)](https://github.com/2xytalha/Nurturia/actions/workflows/ios-build.yml)

[Download latest release](https://github.com/2xytalha/Nurturia/releases/latest) · [Changelog](CHANGELOG.md) · [Türkçe](README.tr.md)

</div>

## Overview

Nurturia brings your plants, care schedules and growth memories together in one calm, botanical workspace. Check what needs attention today, record care, and follow how your indoor garden changes over time.

**No accounts. No subscriptions. No ads. No analytics.** Garden data is stored on your device, and the core experience works offline.

## Your daily routine

| Screen | What you can do |
| :--- | :--- |
| Today | Review soil checks and other care tasks, pinned plants and garden activity. |
| My plants | Organize by room, search, filter, pin and favorite plants. |
| Plant details | Record watering, photos, height, notes and recurring care; manage individual reminders. |
| Calendar | See upcoming and completed care by date. |
| Settings | Change language and units, manage notifications and export or restore your garden. |

Nurturia reminds you to **check the soil**, not to water automatically. Adjust schedules to the plant and its environment; adaptive intervals use your recorded observations.

## Features

### Plant care and organization
- Editable soil-check intervals, adaptive scheduling and optional seasonal adjustment.
- Recurring fertilizing, pruning, repotting, cleaning, rotation and custom tasks.
- Grouped local notifications, per-plant reminder settings, vacation mode and temporary care pauses.
- Rooms, personal tags, favorites, pins, purchase dates and manual health observations.
- Wishlist, archive, search and bulk soil-check scheduling.
- Offline library with **172 plant entries**, care guidance and a seven-symptom inspection guide. Suggestions are educational, not a diagnosis or verified species-specific prescriptions.

### Growth journal and insights
- Watering history, measured water volumes, height measurements and editable care records.
- Camera and photo journal, monthly filtering, side-by-side photo comparisons and silent growth videos.
- Garden and individual plant statistics across 7, 30, 90 days or all time.
- Care activity charts, measured water totals, room distributions and shareable garden or plant cards.
- Local QR labels to find a matching plant; QR labels do not contain your garden records.

### Designed for iPhone
- Native SwiftUI, soft botanical cards, light/dark appearance and haptic feedback.
- Native Liquid Glass navigation on iOS 26+, older-system material fallback.
- Dark and tinted app icon assets; support depends on iOS and signing.
- Metric and US unit options, in-app language selection and Arabic right-to-left layout.
- Local JSON backups with photos, optional automatic local snapshots, CSV export and a monthly backup reminder.

## Languages

English, Turkish, German, French, Spanish, Italian, Portuguese, Russian, Japanese, Korean, Chinese and Arabic.

The app offers 12 language choices. English and Turkish are the primary languages; untranslated strings in other languages fall back to English.

## Installation (sideloading)

Nurturia supports iPhone running iOS 17 or later. Native Liquid Glass requires iOS 26 or later.

### Add the source (recommended)

In AltStore Classic or SideStore, open **Sources → +** and add the shared **2xytalha** source URL. Browse SwipeClean, Nurturia and future registered apps in one place; newly published IPA releases are added automatically to the catalog.

```text
https://raw.githubusercontent.com/2xytalha/my-webpage/main/sideload/source.json
```

[Shared source file](https://raw.githubusercontent.com/2xytalha/my-webpage/main/sideload/source.json) · [Catalog information](https://github.com/2xytalha/my-webpage/tree/main/sideload)

If you already added the old SwipeClean-only source, you can remove that source when switching; there is no need to uninstall the app. This source is for AltStore Classic and SideStore, not AltStore PAL.

### Install the IPA manually

1. Open [Releases](https://github.com/2xytalha/Nurturia/releases/latest) and download the unsigned IPA attached to the latest release.
2. Sign it using a valid certificate and compatible provisioning profile, or import it into a suitable sideloading tool such as [AltStore Classic](https://altstore.io/) or [SideStore](https://sidestore.io/).
3. Install it on your iPhone and grant notification or camera access only if you want to use those features.

The IPA is unsigned, ARM64 and built for a physical iPhone. It is not an App Store package or a simulator build. Keep the same bundle identifier and compatible signing configuration to preserve the app's local data during updates.

## Backup and migration

**Moving from PlantCare 0.x?** Nurturia 1.x uses the new bundle identifier `com.talhaates.nurturia`, so it installs separately from the older app.

1. Export a JSON backup from the old app to Files or iCloud Drive.
2. Install Nurturia 1.0.2 or newer and open its backup screen.
3. Select the JSON file. A valid real-plant backup is imported automatically into an empty garden. For a nonempty garden, choose how to restore: add new plants, restore matching records too, or confirm full replacement.
4. Verify plants, care history and photos before uninstalling the older app.

Backups include garden records and photos, not every app preference. The JSON is unencrypted (100 MB limit); store it privately. CSV is for spreadsheets, not restoration. Earlier synthetic test records are excluded by default and can be explicitly included as ordinary plants.

Manual Files/iCloud Drive export is **not automatic cloud synchronization**.

## Build from source

On macOS with Xcode 26:

```bash
git clone https://github.com/2xytalha/Nurturia.git
cd Nurturia
open PlantCare.xcodeproj
```

Choose a signing team and provisioning configuration in Xcode for device installation. The internal project and scheme retain the historical PlantCare name.

To run model tests:

```bash
swiftc PlantCare/Models.swift Tests/CoreTests.swift -o /tmp/nurturia-tests
/tmp/nurturia-tests
```

The [GitHub Actions workflow](.github/workflows/ios-build.yml) runs core tests, checks brand/privacy resources, builds against the iOS 26 SDK and packages a verified ARM64 unsigned IPA. Passing automated tests does not replace real-device testing.

## Privacy

Garden records, photos and settings remain local. No app backend, advertising or analytics service is used. External files and links are governed by their destination and system settings. You control exports and sharing.

See the [privacy policy](PRIVACY.md), [user guide](docs/USER-GUIDE.md), [care sources](docs/CARE-SOURCES.md) and [brand identity](docs/brand/README.md).

## Feedback

Open an [issue](https://github.com/2xytalha/Nurturia/issues) with your iOS version, app version and reproduction steps. Never attach private plant photos, backup files or signing credentials to a public issue.

## Developer

**Talha Ateş**

[GitHub](https://github.com/2xytalha) · [Website](https://talhaates.qd.je)

---

<div align="center">Made for iPhone. A little care, every day. 🌿</div>
