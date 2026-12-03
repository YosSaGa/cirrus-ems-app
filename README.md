<div align="center">
  <img src="lib/assets/cirrus_group_logo.png" alt="Cirrus Group" width="200" />
  <h1>Cirrus EMS Mobile</h1>
  <p><strong>Employee Attendance &amp; Field Operations Client · Cirrus Marine Group</strong></p>
  <p>
    <img src="https://img.shields.io/badge/Flutter-3.50.0-102D40?style=flat-square&logo=flutter&logoColor=32D5C0" alt="Flutter 3.50.0" />
    <img src="https://img.shields.io/badge/Dart-3.14.0-102D40?style=flat-square&logo=dart&logoColor=32D5C0" alt="Dart 3.14.0" />
    <img src="https://img.shields.io/badge/Android-com.cirrusgroup.ems-32D5C0?style=flat-square&logo=android&logoColor=102D40" alt="Android" />
    <img src="https://img.shields.io/badge/UI-EN%20%7C%20TH%20%7C%20MY-102D40?style=flat-square" alt="Languages EN TH MY" />
  </p>
</div>

---

## Capabilities

| Module | Highlights |
| :--- | :--- |
| **Attendance** | Photo + GPS check-in/out, next-day Office/no-job Leave Check-Out confirmation, `23:00` cutoff, offline retry queue, and monthly scan history. |
| **Technician** | Job Code picker, weekly schedule, continuous 4-phase shift card + Hero report transition, `1h/day` break quota, `>=1` photo reports, `10s` revision polling, and Android report reminders. |
| **Pay & Leave** | Salary-based pay estimates (`Base ÷ 30 ÷ 8`), Pay Simulator, HR payroll/deduction controls, backend leave submission, and bilingual (`TH`/`EN`) PDF export. |
| **Reliability & UX** | `GET`/`HEAD` auto-retry HTTP client, server-offline & error diagnostics, secure token storage, account switching, 3 themes (`Default` / `White` / `Obsidian Black`), and `EN` / `TH` / `MY`. |

## Quick Start & Build

Configure `.env` in the project root:

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusmarine.site/api/v1/ems
```

```sh
flutter pub get && flutter analyze --no-fatal-infos lib/ && flutter test
flutter run
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols -t lib/main.dart
```

## Docs & Notes

- **Docs:** [TASK_STATUS.md](TASK_STATUS.md) · [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) · [DESIGN.md](DESIGN.md) · [AGENTS.md](AGENTS.md)
- **Scope:** Pay estimates use current monthly salary (`fallback: 300 THB / 8h`) with no client-side leave balance; returned-report polling runs in foreground; forgot-checkout badges are device-local and Android alarms follow OS scheduling.

<div align="center">
  <sub>© Cirrus Marine Group</sub>
</div>
