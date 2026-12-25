# Changelog

All notable changes to **Cirrus EMS** (`com.cirrusgroup.ems`) are recorded here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

> [!NOTE]
> **Draft — not yet published.** Items under `Unreleased` are already shipped as in-place APK patches of `1.0.0`
> on the download portal. They will be grouped under a new version (e.g. `1.0.1`) only when a release is approved.
> When releasing: rename `Unreleased` to the new version + date, bump `pubspec.yaml` `version`,
> and update `versionName` / `releaseDate` / `releaseNotes` in `atten_install/public/downloads/version.json`.

## [1.0.2-hotfix.1] - 2026-12-25 (Build 2019)

### Fixed
- **Office Report (`OfficeReportScreen`)**: Automatically detects today's recorded `Leave` check-out from the server (`GET /app-attendance/my-scans` / `GET /attendance/today`) when opened from the Quick Drawer or after an app update, so the submit button unlocks properly instead of staying stuck on `UNLOCKS AFTER CHECK-OUT`.

## [1.0.2] - 2026-12-25 (Build 2018)

### Added
- **Lead Technician RBAC & `LeadTeamMonitorScreen`**: live team progress ring, KPI filters (`ON SITE`, Pending Report, Submitted, Returned), `Jobs`/`Crew` tabs, and paginated 5-per-page Work-Ticket cards with prominent crew names.
- **Visual-first Technician User Manual (`TechnicianManualScreen`) + 12-page Thai PDF export** with 26 real screenshots (`assets/manual/`), swipeable large preview, and zoom viewer.
- **2-stage overnight auto-cutoff** (`05:00` BKK auto check-out as `in_progress` → `07:00` BKK overdue report auto-submit) running both in-app and via Android background alarm (`NewJobPollReceiver`).
- **Report Details & Fullscreen Photo Viewer (`TechnicianReportDetailScreen`)** in `Job & Report History` with UTC+7 timestamps and pinch-to-zoom photos.
- **3-button New Job pop-up** (`View Job` / `Acknowledge` / `Later`) and **background heads-up notifications** for returned reports (`cirrus_returned_reports_v1`).
- **Multi-job `End All Jobs`** with per-job checkout photos and live checkout/photo loading pop-ups.

### Changed
- Raised technician work report photo limit to **minimum 4, maximum 50** (and returned-report revision cap to **50**), with full-duration loading pop-up covering gallery opening, reading, saving, and rendering.
- Enforced **strict forced updates** (`enforceLatestVersion = true`, `mandatory = true`, 2-min cooldown, no-cache headers, non-dismissible dialog).
- Removed the yellow mid-day attendance jump banner from the **Technician** tab (once clocked in for the morning, technicians can accept jobs normally without mid-day prompts).
- Updated `isUpcoming()` to compare exact date and `HH:mm` time in UTC+7 while sending new-job alerts immediately for both current and upcoming/project jobs.

### Fixed
- Filtered deleted, soft-deleted, cancelled, and orphaned Work Orders, Projects, and `JOB` sessions out of active jobs, `TODAY'S WORK SESSIONS`, and `Job & Report History` (while preserving jobs when lookups transiently fail).
- Hidden duplicate check-in CTA in `TechnicianJobDetailScreen` for jobs already active on site.

## [1.0.1-hotfix.6] - 2026-12-25 (Build 2017)

### Added
- Attendance Window Jump Banner on the **Technician** tab when `Lunch Out`, `Afternoon In`, or `Leave` scan windows are open and unrecorded, with a **Go to Scan** button that jumps to the **Attendance** tab without closing active jobs.
- Dedicated `TechnicianReturnedReportsScreen` (**View All Returned Reports**) to review feedback, refresh, and edit/resubmit multiple returned (`needs_revision`) reports without checking in again.

### Fixed
- Locked attendance photos (`Check-in`, `Check-out`, and the 4 daily attendance scan photos) in **Edit Returned Report** with a lock badge so technicians cannot accidentally delete them while revising a returned report.

### Changed
- Renamed the active-job circular button on the **Technician** tab from `CHECK OUT` to **END JOB** (`จบงาน`) to clearly separate job completion from office attendance clock-out.

## [1.0.1-hotfix.5] - 2026-12-25 (Build 2016)

### Changed
- Removed `Take a Break` from the active Technician shift UI so active jobs focus on **Check Out** (while keeping the legacy paused-session fallback for server-side breaks).
- Enabled one-tap **Check In & Start** on the Technician tab: posts office attendance (`POST /app-attendance/events`) **only** when the technician has not yet clocked in today; subsequent job starts and job check-outs never post off-window scans.
- Displayed and attached all 4 daily attendance scan photos (`Morning In`, `Lunch Out`, `Afternoon In`, `Leave`) in `TechnicianReportScreen` (loaded independently via `GET /app-attendance/my-scans`).

## [1.0.1-hotfix.4] - 2026-12-24 (Build 2015)

### Fixed
- Decoupled technician job check-in/check-out from `/app-attendance/events` so field shifts no longer pollute HR `Attendance overview` with off-window `NOT COUNTED` scans.
- Removed the duplicate `SCAN · ...` (`CHECK OUT`) shortcut from the separated **Technician** workbench tab so **Attendance** owns the 4 daily scan windows exclusively.

## [1.0.1-hotfix.3] - 2026-12-24 (Build 2014)

### Changed
- Updated technician work report photo limits to **minimum 4, maximum 20** (excluding auto-attached check-in/check-out photos); expanded returned-report revision photo cap to **20**.

## [1.0.1-hotfix.2] - 2026-12-24 (Build 2013)

### Added
- Added a prominent **Report Returned (`Needs Revision`)** alert card at the top of the **Technician** tab showing job code, reviewer feedback, `"No need to check in again"` reminder, and a direct **Edit Returned Report** button opening the existing report editor.

## [1.0.1-hotfix] - 2026-12-24 (Build 2012)

### Fixed
- Prevented duplicate technician check-in on jobs with returned reports (`Needs Revision`), submitted `scheduled_job` reports, or `under_qc` status; added clear "Do not check in again" guidance and direct **Edit returned report** action on both job list cards and job detail screen.
- Grouped **Scheduled Today** jobs above older in-progress/scheduled jobs (Bangkok UTC+7 date).
- Added `getLastKnownPosition()` fallback (within 24h) in `LocationService` when high-accuracy GPS times out during Check Out, and preserved check-out coordinates on local session state.

### Changed
- Split Technician workbench into its own **Technician** navigation tab (5 tabs total for Technician accounts; opens on Technician tab by default) while keeping **Attendance** dedicated to the 4 scan windows.
- Added red due-indicator dots on **Attendance** (only while a scan window is open and not yet scanned; clears when done or expired) and **Technician** (when selectable jobs, pending reports, or returned reports exist).
- Upgraded `In Progress` / `Completed` selection in Check Out and End Shift sheets to prominent side-by-side cards.

## [Unreleased]

### Added
- **Build 2007 (`1.0.0+7`):** Auto-detect and stop timer when an active technician job is cancelled or deleted on the web, with `JOB CANCELLED` alert.
- **Build 2007:** Encrypted Remember Password (`SecureTokenStore` + `AutofillGroup`) on Login screen.
- **Build 2007:** Power Saver Mode (`disableAnimations`) in Settings with 3-second transition loader and confirmation toast.
- **Build 2007:** Silent 5-second auto-retry and app-resume reconnect on `SplashScreen` during temporary API outages.
- **Build 2007:** One-time `DynamicIslandToast` alerts on Leave screen when a leave request is approved or rejected.
- **Build 2007:** Refreshed `Job & Report History` UI with summary strip, status accent bar, and `IBMPlexSansThai` typography.
- **Build 2007:** Extracted technician data models into `lib/models/technician_models.dart` (re-exported from `technician_service.dart`).
- **Build 2007:** Office Daily Report screen kept in codebase and gated as **Coming Soon / Not available yet** until backend support is finalized.
- Show backend nickname (`userProfile.nickname`) in the drawer, Switch Account, Work Orders and Leave Approval; Profile shows `Full name (Nickname)` with a Nickname row.
- Half-day leave: Morning / Afternoon (0.5 day) options in leave requests, drafts, approvals and the leave PDF.
- Trial-period disclaimer on Pay Estimate and Pay Simulator.
- Check-in and check-out photos shown in technician work reports.
- Pop-up of assigned jobs when the app opens or returns to the foreground.

### Fixed
- Attendance no longer gets stuck on **Retry** when the server reports `selfieStorageKey does not reference an uploaded file`; the app re-uploads the saved photo once, or clears the pending check-in so a new photo can be taken.
- A successfully sent leave request no longer looks failed when the history refresh fails afterward.
- Report and leave submissions with an uncertain result are held per account and not resent automatically, preventing duplicates.
- Report submit button locks immediately to prevent double submission from one device.
- Leave history load failures show a retry state and block submission until history is verified (drafts still save).

### Changed
- `GET /work-assignments?teamMemberId=` → `?userId=` to match the updated EMS backend contract.
- Auth tokens are no longer written to plain SharedPreferences when secure storage fails.
- Removed the backdated Check-Out confirmation dialog from Attendance.

## [1.0.0] - 2026-12-04

### Added
- Initial release: photo + GPS attendance with four daily windows, monthly history, technician mode (Job Codes, check-in/out, breaks, mandatory work reports), pay estimate and Pay Simulator, leave requests with PDF, 3 themes, and 3 languages (English, ไทย, Bahasa Melayu).
