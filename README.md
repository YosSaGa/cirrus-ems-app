<div align="center">
  <img src="lib/assets/cirrus_group_logo.png" alt="Cirrus Group" width="220" />
  <h1>Cirrus EMS Mobile</h1>
  <p><strong>Employee Attendance &amp; Field Technician Operations App for Cirrus Marine Group</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.50.0-102D40?style=flat-square&logo=flutter&logoColor=32D5C0" alt="Flutter 3.50.0" />
    <img src="https://img.shields.io/badge/Dart-3.14.0-102D40?style=flat-square&logo=dart&logoColor=32D5C0" alt="Dart 3.14.0" />
    <img src="https://img.shields.io/badge/Android-com.cirrusgroup.ems-32D5C0?style=flat-square&logo=android&logoColor=102D40" alt="Android" />
    <img src="https://img.shields.io/badge/Languages-EN%20%7C%20TH%20%7C%20MY-102D40?style=flat-square" alt="Languages EN TH MY" />
  </p>

  <p>
    <a href="#overview">Overview</a> ·
    <a href="#core-capabilities">Capabilities</a> ·
    <a href="#quick-start--build">Quick Start</a> ·
    <a href="#documentation">Documentation</a> ·
    <a href="#notes--scope">Notes</a>
  </p>
</div>

---

## Overview

**Cirrus EMS Mobile** is the official cross-platform Flutter client for **Cirrus Marine Group** employees and field technicians, connected to the external EMS Backend. It streamlines daily attendance verification, field job execution, work reporting, and personal payroll/leave tracking in a single mobile workspace.

---

## Core Capabilities

| Domain | Key Features |
| :--- | :--- |
| **Attendance** | Photo + GPS check-in/out across scheduled windows, Office/no-job next-day Leave Check-Out confirmation, `23:00` cutoff enforcement, offline retry queue, and monthly scan history. |
| **Technician Operations** | Job Code picker, weekly schedule and a shift card that follows each job from selection through reporting, active `ON SITE` live chronometer notification, break quota management (`1h/day`), mandatory work reports (`>= 1` photo), and `10s` returned-report revision polling. |
| **Pay & Leave** | Monthly salary-based pay estimates (`Base ÷ 30 ÷ 8`), client-side Pay Simulator, HR payroll/deduction controls, backend leave submission, and bilingual (`TH`/`EN`) leave PDF export. |
| **Reliability & UX** | Resilient HTTP client with `GET`/`HEAD` auto-retry, server-offline & error diagnostics, secure token storage, account switching, 3 themes (`Default` / `White` / `Obsidian Black`), and `EN` / `TH` / `MY` localization. |

---

## Quick Start & Build

1. **Configure API endpoints** in the project root `.env` file:

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusmarine.site/api/v1/ems
```

2. **Install dependencies, verify, and run:**

```sh
flutter pub get
flutter analyze --no-fatal-infos lib/
flutter test
flutter run
```

3. **Build Release split APKs (Android):**

```sh
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols -t lib/main.dart
```

---

## Documentation

| Document | Purpose |
| :--- | :--- |
| [TASK_STATUS.md](TASK_STATUS.md) | Daily engineering logs, verification results, and current limitations. |
| [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) | Directory map, screens, services, widgets, and test suites. |
| [DESIGN.md](DESIGN.md) | Visual identity tokens (`Navy / Off-White / Teal`), motion patterns, and UI rules. |
| [AGENTS.md](AGENTS.md) | Development workflow, build commands, and project constraints. |

---

## Notes & Scope

- **Pay & Leave:** Pay estimates use the authenticated user's current monthly salary when configured (`fallback: 300 THB / 8h`); leave balances are not calculated client-side.
- **Technician Reporting:** Returned-report checks run while the app is open (`10s` polling); work reports require at least one photo and lock account switching/logout while active.
- **Device Behavior:** Forgot-checkout history badges are stored per user on-device, and native Android report-reminder alarms may be subject to OS battery scheduling.

<div align="center">
  <sub>© Cirrus Marine Group — Internal Workforce Operations</sub>
</div>
