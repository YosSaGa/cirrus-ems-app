<div align="center">
  <img src="docs/assets/readme-hero.svg" alt="Cirrus EMS Mobile" width="100%" />

  <br />

  <p>
    <img src="https://img.shields.io/badge/Package-com.cirrusgroup.ems-102D40?style=flat-square&logo=android&logoColor=32D5C0" alt="Package" />
    <img src="https://img.shields.io/badge/Version-1.0.1_Hotfix_(Build_2016)-0F766E?style=flat-square" alt="Version 1.0.1 Hotfix Build 2016" />
    <img src="https://img.shields.io/badge/Flutter-3.50.4-102D40?style=flat-square&logo=flutter&logoColor=32D5C0" alt="Flutter 3.50.4" />
    <img src="https://img.shields.io/badge/Dart-3.14.4-102D40?style=flat-square&logo=dart&logoColor=32D5C0" alt="Dart 3.14.4" />
    <a href="https://atten-install.vercel.app/"><img src="https://img.shields.io/badge/Download_APK-Install_Portal-32D5C0?style=flat-square&logo=googleplay&logoColor=102D40" alt="Download APK" /></a>
    <a href="https://atten-web-umber.vercel.app/"><img src="https://img.shields.io/badge/Web_App-iOS_PWA_%2F_PC-102D40?style=flat-square&logo=googlechrome&logoColor=32D5C0" alt="Web App iOS PWA and PC" /></a>
  </p>

  <p>
    <a href="https://atten-install.vercel.app/">Download</a> ·
    <a href="#core-modules">Modules</a> ·
    <a href="#field-shift-lifecycle">Shift Flow</a> ·
    <a href="#visual-theme-system">Themes</a> ·
    <a href="#system-architecture--quick-start">Architecture</a> ·
    <a href="#documentation--links">Docs</a>
  </p>
</div>

| 4 Core Modules | 3 UI Languages | 3 Theme Modes | 288 Automated Tests |
| :---: | :---: | :---: | :---: |
| Attendance · Tech · Pay · Leave | English · ไทย · Bahasa Melayu | Default · Pure White · Obsidian | `flutter test` verified |

---

## Core Modules

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>01 · Smart Attendance</h3>
      Photo + GPS verification across scan windows, <code>23:00</code> cutoff guard, offline retry queue, duplicate-action protection, and monthly scan history.
    </td>
    <td width="50%" valign="top">
      <h3>02 · Field Technician Flow</h3>
      Job Code picker, background Android &amp; cross-tab new-job pop-up alerts, continuous 4-phase shift card with Hero report transition, <code>1h/day</code> break quota, work reports with at least one work photo and available check-in/out photos, rejected-report recovery, and Android report reminders.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>03 · Pay &amp; Leave Suite</h3>
      Monthly salary pay estimates (<code>Base ÷ 30 ÷ 8</code>), client-side Pay Simulator, HR payroll &amp; deduction controls, backend leave submission, and bilingual (<code>TH</code>/<code>EN</code>) PDF export.
    </td>
    <td width="50%" valign="top">
      <h3>04 · Hardened &amp; Multilingual</h3>
      Resilient HTTP client (<code>GET</code>/<code>HEAD</code> auto-retry), server-offline &amp; error diagnostics, Keystore-encrypted token store, account switching, 3 themes, and real-time language switching.
    </td>
  </tr>
</table>

## Field Shift Lifecycle

<div align="center">
  <img src="docs/assets/readme-shift-flow.svg" alt="4-Phase Technician Shift Lifecycle" width="100%" />
</div>

## Visual Theme System

<div align="center">
  <img src="docs/assets/readme-themes.svg" alt="Cirrus EMS Theme Modes: Marine Default, Pure White, Obsidian Black" width="100%" />
</div>

## System Architecture &amp; Quick Start

<div align="center">
  <img src="docs/assets/readme-architecture.svg" alt="Cirrus EMS Mobile System Architecture" width="100%" />
</div>

<br />

<details>
  <summary><strong>Environment Setup, Verification &amp; Release Build</strong></summary>

1. Configure `.env` in the project root:

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusgroupworkspace.com/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusgroupworkspace.com/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusgroupworkspace.com/api/v1/ems
```

2. Verify, run, and build Release split-per-ABI APKs or Web (`--wasm`):

```sh
flutter pub get && flutter analyze --no-fatal-infos lib/ && flutter test
flutter run
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols -t lib/main.dart
flutter build web --release --wasm
```

</details>

## Documentation &amp; Links

| Resource | Purpose |
| :--- | :--- |
| [Android Download Portal](https://atten-install.vercel.app/) | Web install landing page for distributing Cirrus EMS Android builds. |
| [Web App & iOS PWA](https://atten-web-umber.vercel.app/) | Responsive desktop & iPhone Safari PWA deployment (`flutter build web --release --wasm`). |
| [TASK_STATUS.md](TASK_STATUS.md) | Daily 2-hour engineering logs, verification results, and current limits. |
| [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) | Directory map, screens, services, widgets, and test suites. |
| [DESIGN.md](DESIGN.md) | Visual tokens (`Navy / Off-White / Teal`), motion specs, and UI rules. |
| [AGENTS.md](AGENTS.md) | Development workflow, build commands, and project constraints. |

> [!NOTE]
> Pay estimates use the authenticated user's current monthly salary (`fallback: 300 THB / 8h`) with no client-side leave balance. Returned-report polling runs in foreground, forgot-checkout history badges are device-local, and Android background job/report-reminder alarms follow OS scheduling.

<div align="center">
  <sub>© Cirrus Marine Group — Internal Workforce Operations</sub>
</div>
