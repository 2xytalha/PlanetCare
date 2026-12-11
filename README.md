<p align="center"><img src="docs/brand/nurturia-icon.svg" width="112" alt="Nurturia heart leaf"></p>

# Nurturia 🌱

**Grow together, naturally.** A private, offline-first native SwiftUI garden companion for iPhone (iOS 17+).

- Adaptive soil-check scheduling, recurring custom care, grouped reminders, journal and photo timeline.
- 172 plant entries, category filters, favorites and health observation checklists.
- Dashboard, garden and individual plant statistics, pinned plants, tags, purchase dates and pause/resume reminders.
- QR labels, camera, photo comparison, growth video, local snapshots and portable backups.
- Turkish and English UI, plus 10 partially translated language options, Arabic RTL, metric/US units.

No ads, account, subscription or paid API. All garden records stay on the device. The build may bundle the public developer avatar; no runtime network access is needed for garden features.

## Install
Download the unsigned arm64 iPhone IPA from [Releases](https://github.com/2xytalha/PlanetCare/releases). Sign it before installing on a physical device. The old bundle identifier and storage folder are intentionally retained for existing data and QR compatibility. Back up first before changing signing identities.

## Build
Xcode 16+; native Liquid Glass is enabled when built with the iOS 26 SDK and running iOS 26 or newer, otherwise material fallback. See the GitHub Actions iPhone build. DEBUG synthetic data remains enabled for pre-release testing.

## Care guidance
See [sources and limitations](docs/CARE-SOURCES.md). General care suggestions are starting points, not definitive prescriptions or safety guarantees.

Developed by [Talha Ateş](https://github.com/2xytalha).
