# Cirrus EMS

Flutter app for Cirrus Group employees and technicians, connected to the EMS backend.

## Features

- Attendance check-in and check-out with photos and GPS, plus scan history.
- Technician job assignments, schedules, work sessions, breaks and reports with photos.
- Returned-report notifications and editing, with foreground checks every 10 seconds.
- Pay estimates, leave requests, local drafts and PDF export.
- Account switching, role-based settings, three themes and English, Thai and Malay.
- A hidden credits screen in Settings. On Android, Back returns from other tabs to Attendance, where pressing Back opens the exit confirmation.
- After a confirmed Android exit, reopening shows the welcome screen and checks the saved session.

## Setup

Use Flutter 3.50.0 and Dart 3.14.0. Set the API URLs in the root `.env` file:

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusmarine.site/api/v1/ems
```

```sh
flutter pub get
flutter run
flutter analyze --no-fatal-infos lib/
flutter test
```

## Notes

- Pay estimates use the current monthly salary when available. Leave balances are not displayed.
- Returned-report checks run while the app is open. Work reports require at least one photo.
- Android report reminders can be delayed by the operating system. Forgot-checkout history labels are stored on the device.
- See [TASK_STATUS.md](TASK_STATUS.md) for current status, [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) for the code map, and [DESIGN.md](DESIGN.md) for UI guidance.
