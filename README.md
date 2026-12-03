<div align="center">
  <img src="docs/assets/readme-hero.svg" alt="Cirrus EMS Mobile" width="100%" />

  <br />

  <p>
    <img src="https://img.shields.io/badge/Package-com.cirrusgroup.ems-102D40?style=flat-square&logo=android&logoColor=32D5C0" alt="Package" />
    <img src="https://img.shields.io/badge/Flutter-3.50.0-102D40?style=flat-square&logo=flutter&logoColor=32D5C0" alt="Flutter 3.50.0" />
    <img src="https://img.shields.io/badge/Dart-3.14.0-102D40?style=flat-square&logo=dart&logoColor=32D5C0" alt="Dart 3.14.0" />
    <img src="https://img.shields.io/badge/Tests-261%20passing-187647?style=flat-square" alt="Tests 261 passing" />
  </p>

  <p>
    <a href="#core-modules">Modules</a> ·
    <a href="#architecture--quick-start">Architecture</a> ·
    <a href="#architecture--quick-start">Quick Start</a> ·
    <a href="#documentation">Documentation</a>
  </p>
</div>

| 4 Core Modules | 3 UI Languages | 3 Theme Modes | 261 Automated Tests |
| :---: | :---: | :---: | :---: |
| Attendance · Tech · Pay · Leave | English · ไทย · Bahasa Melayu | Default · Pure White · Obsidian | `flutter test` verified |

---

## Core Modules

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>01 · Smart Attendance</h3>
      Photo + GPS verification across scan windows, Office &amp; no-job next-day Leave Check-Out enforcement, <code>23:00</code> cutoff guard, offline retry queue, and monthly scan history.
    </td>
    <td width="50%" valign="top">
      <h3>02 · Field Technician Flow</h3>
      Job Code picker, weekly schedule, continuous 4-phase shift card with Hero report transition, <code>1h/day</code> break quota, <code>&gt;=1</code> photo reports, <code>10s</code> revision polling, and Android report reminders.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>03 · Pay &amp; Leave Suite</h3>
      Monthly salary pay estimates (<code>Base ÷ 30 ÷ 8</code>), client-side Pay Simulator, HR payroll &amp; deduction controls, backend leave submission, and bilingual (<code>TH</code>/<code>EN</code>) PDF export.
    </td>
    <td width="50%" valign="top">
      <h3>04 · Hardened &amp; Multilingual</h3>
      Resilient HTTP client (<code>GET</code>/<code>HEAD</code> auto-retry), server-offline &amp; error diagnostics, encrypted token store, account switching, 3 themes, and real-time language switching.
    </td>
  </tr>
</table>

## Architecture &amp; Quick Start

<details open>
  <summary><strong>System Architecture Flow</strong></summary>

```mermaid
flowchart LR
  UI["App Shell (4 Tabs)"] --> SVC["Resilient HTTP + Auth"]
  SVC --> API["EMS Backend API"]
  UI --> LOCAL["Secure Storage & Offline Queue"]
  UI --> NATIVE["Android Alarms & Live Timer"]
```

</details>

<details>
  <summary><strong>Environment Setup, Verification &amp; Release Build</strong></summary>

1. Configure `.env` in the project root:

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusmarine.site/api/v1/ems
```

2. Verify, run, and build Release split APKs:

```sh
flutter pub get && flutter analyze --no-fatal-infos lib/ && flutter test
flutter run
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols -t lib/main.dart
```

</details>

## Documentation

| Document | Focus |
| :--- | :--- |
| [TASK_STATUS.md](TASK_STATUS.md) | Daily 2-hour engineering logs, verification results, and current limits. |
| [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) | Directory map, screens, services, widgets, and test suites. |
| [DESIGN.md](DESIGN.md) | Visual tokens (`Navy / Off-White / Teal`), motion specs, and UI rules. |
| [AGENTS.md](AGENTS.md) | Development workflow, build commands, and project constraints. |

> [!NOTE]
> Pay estimates use the authenticated user's current monthly salary (`fallback: 300 THB / 8h`) with no client-side leave balance. Returned-report polling runs in foreground, forgot-checkout history badges are device-local, and Android report-reminder alarms follow OS scheduling.

<div align="center">
  <sub>© Cirrus Marine Group — Internal Workforce Operations</sub>
</div>
