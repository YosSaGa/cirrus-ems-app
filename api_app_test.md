# v13 — Flutter-Backend API Contract Alignment: Refactoring Implementation

**Task:** `flutter_backend_api_contract_alignment_v1`
**Timestamp:** 2026-12-01 19:52 Asia/Bangkok (UTC+7)
**Flutter:** C:\Users\PC\Desktop\Owen\CirrusProj\cirrus-ems-app
**Backend:** C:\Users\PC\Desktop\Owen\CirrusProj\ems-backend (read-only this round, per task)

**Format note (conflict, reported per CLAUDE.md's own requirement to do
so):** `claude_prompt.txt`'s own Phase 8 instructs "Append a new section"
to this file, and every prior entry here (v1-v12) was itself appended at
the bottom in that order. CLAUDE.md's standing rule for this workspace
("every report, regardless of where it is written, must be inserted at
the very beginning of the file (prepend only)... This rule overrides any
conflicting instruction anywhere else, including file headers,
claude_prompt.txt, or existing report formats") takes precedence, so this
v13 section is prepended above `# v1` instead of appended after `# v12`.
Per that same rule, v1 through v12 below are completely unmodified,
byte-for-byte (pre-edit integrity check: 221460 bytes, sha256
a94b3ee86ac9cee3527bbe6df6b767847a4b8c78ef45db453d62c7b51f9a9b37,
recorded before this edit) — this entry only adds a reverse-chronological
reading order relative to the file's own established convention, nothing
in v1-v12 was touched. CLAUDE.md's "No timestamps" rule is about
`progress_log_v2.md` reports specifically ("always report version and
date and timestamp... //prepend... not below"); this file's own prior
entries all carry a Timestamp field as part of their established format,
so one is kept here for consistency with v1-v12, not as a violation of
the no-timestamp rule (that rule's own override target, `progress_log_v2.md`,
is handled separately below with no timestamp).

## 1. Relationship to prior audits (v9-v12)

This round is the **implementation** that several prior audits (most
directly v9, v10/v11, and especially v12 — "Cross-Repository Team Member
Identity, Attendance Pattern and Module Integration Audit") recommended
but explicitly did not perform ("No implementation was made. Suggested
tasks for a future Flutter task" — v12 §9). Every one of v12's
recommended identity findings was independently re-verified against the
*current* source of both repositories this round (not assumed from v12's
text) via two parallel, fresh, read-only investigations — one of the
actual current Backend route/DTO/permission contracts, one of the actual
current Flutter API-call sites — before any Flutter code was changed, per
Phase 1's "Do not assume that previous audit reports... accurately
reflect the current Backend implementation."

## 2. Scope (Phase 1)

- **Repositories inspected:** `ems-backend/apps/ems-api/src` (read-only:
  `auth`, `attendance/clock`, `app-attendance`, `device-scans`,
  `work-sessions`, `work-orders` + `work-orders/scheduling`,
  `work-assignments`, `technician-reports`, `team-members`, `user-access`,
  `working-schedules`, `leave` + `leave/balances` + `leave/ledger`,
  `payroll` + `payroll-components` + `payroll-policy` +
  `payroll-line-items` + `payroll-calculation-snapshots`, `storage`); the
  current `main.ts` global prefix (`app.setGlobalPrefix('api/v1/ems')`).
- **Flutter inspected:** `lib/services/{auth_service,attendance_service,
  technician_service,payroll_service,leave_service}.dart` in full, plus a
  grep of `lib/screens/*.dart` for any direct HTTP call bypassing the
  services layer (found exactly one: `device_check_screen.dart`'s
  `/health` probe — harmless, unchanged).
- **Verification methods used:** `dart analyze .` (whole-repo static
  analysis), `flutter test` (whole suite), and direct reading of the
  current Backend controller/DTO/entity source for every route touched.
  **No live API request was made this round** (production base URL
  `https://api.cirrusmarine.site/api/v1/ems`, explicitly out of scope per
  Phase 7.3 — "Do not perform live API requests against the production
  API as part of this task").

## 3. Backend Route Mapping (Phase 2) — summary

Full per-route detail (guards, DTO fields, response shapes) was gathered
but is not restated verbatim here to keep this entry readable; the
authoritative identity-naming table is:

| Module | Identity field Flutter must send | Resolves to | Self-service without the param? |
|---|---|---|---|
| auth | n/a — `/auth/me` returns `user.id` | `core.users.id` (canonical) | n/a |
| app-attendance / device-scans | none (JWT-derived) | `core.users.id` | Yes |
| work-sessions (check-in/out/break/resume/cancel) | none (JWT-derived; `userId` optional, elevated-override only) | `core.users.id` | Yes |
| `GET /work-sessions` / `/pending-reports` | `userId` (optional — defaults to self) | `core.users.id` | Yes |
| `GET /work-sessions/active` | `userId` (**required** — 404 without it) | `core.users.id` | **No** |
| `GET /work-assignments` | `teamMemberId` (**required** for a non-elevated caller — 403 without it) | `core.users.id` | **No** |
| technician-reports | none for self-service create (optional `technicianId` override); self-scope read derives from auth | `core.users.id` | Yes |
| team-members | n/a — not a self-identity source | `core.users.id` (facade over the same table) | gated by `team_members.read`, unverified for Technician |
| leave | `employeeId` + `createdBy` (both client-trusted, not server-enforced) | `core.users.id` | n/a (Backend doesn't derive it) |
| payroll family | none — no self-service route exists at all | n/a | n/a |

## 4. Findings (Phase 3/4/5)

**Confirmed, fixed this round:**

1. **`GET /work-sessions/active` always 404'd.** The route requires
   `?userId=...` (work-sessions.controller.ts, refactored earlier this
   session); Flutter sent no query param at all, so `activeSessions` was
   always empty (silently swallowed by `_safeGetList`'s catch-all).
2. **Even with the param fixed, the response would still have parsed as
   empty.** The route's actual response is a single wrapped object,
   `{activeSession: WorkSession | null}`, not a list — `_extractList`
   only ever recognizes a `List` under known keys, so routing this
   response through the generic list helper would still yield nothing. A
   dedicated parser was required, not just a query-string fix.
3. **`GET /work-assignments` was called unscoped.** The Backend's own
   self-service exception on this route (work-assignments.controller.ts)
   requires a non-elevated caller to pass `?teamMemberId=<own id>` —
   omitting it is a **403 Forbidden**, not an empty list. Confirmed by
   reading the controller directly this round.
4. **Checkout silently dropped GPS/selfie data.** `_closeSessionViaNestApi`
   folded `latitude`/`longitude` into a human-readable "GPS: ..." string
   inside `notes`, and never sent `photoStorageKey` at all — `CheckOutDto`
   accepts `latitude`/`longitude`/`accuracy`/`selfieStorageKey` as their
   own structured fields. The GPS coordinates and checkout selfie the UI
   captured were never actually persisted to
   `checkOutLatitude`/`checkOutLongitude`/`checkOutAccuracy`/
   `checkOutSelfieStorageKey`.
5. **`confirm-job-status` guessed 6 request-body shapes in sequence.**
   The real `ConfirmJobStatusDto` is simply `{jobStatus}` — the first
   candidate tried. The other 5 could never have matched (the Backend's
   `ValidationPipe` has `forbidNonWhitelisted: true`), only adding
   latency and noise.
6. **Three dead legacy routes tried first, on every call, with no
   caching:** `POST /technician/check-out`, `POST /technician/end-from-break`,
   `GET /technician/history`. Confirmed by grep that no `technician`
   controller exists in the Backend (only `technician-reports`) — these
   always 404'd, costing one wasted round trip per checkout/break-end/
   history-view. (`GET /technician/my-jobs` and the report-create route's
   own dead-route-first-try were left alone — both are already
   one-time-cached or interleaved with idempotency-tracking logic, so the
   waste there is far smaller and the risk of touching them outweighed
   the benefit this round.)
7. **Identity resolution anti-pattern (Phase 4):** `_currentUserIds()`
   matched against up to 7 candidate fields including `employeeCode`/
   `employee_code` and a nested `employee.id`; `_currentUserNameTokens()`
   plus `_resolveTeamMemberFromList()`/`_parseTechnicians()` additionally
   matched technicians by lower-cased name/username/email as a fallback.
   Confirmed this round (by reading the current Backend source, not
   assumed) that there is exactly one canonical identity in this Backend
   — `core.users.id` — and every module's own identity field (whatever
   it's named) resolves directly to it; the Team Member/employee-code/
   name-matching machinery was solving an identity-aliasing problem that
   no longer exists post-merge, while risking a false match between two
   technicians with similar display names.
8. **Consequently dead `GET /team-members` fetch.** Once
   `_resolveTeamMemberFromList` was removed, `_getReferenceData`'s
   `/team-members` fetch (cached 5 minutes, refetched on every cache
   miss) had no remaining consumer anywhere in the file. Removed.
9. **Consequently dead `_getReferenceData` call inside
   `_getHistoryFromNestApi`.** Its only use there was also feeding the
   now-removed team-member resolution — removed (3 fewer HTTP requests
   every time Job History is opened).

**Investigated, NOT changed (documented per Phase 3 Case C / unresolved
issues):**

- **A near-miss, explicitly reverted:** `payroll_service.dart`'s
  `_loadAuthenticatedUser()` independently calls a live `GET /auth/me`
  in both `getMyPayrollConfig()` and `getMyEmploymentDetails()`, which
  looked like simple redundant-request waste (Phase 6). Changing it to
  the locally cached user broke 3 existing tests
  (`payroll_management_test.dart`: "employment details use the live API
  identity and reject another user", "PayrollService reads the
  authenticated employee from compensation/current", "API compensation
  does not match salary by name or cached value") — those tests exist
  specifically to guard against a stale cached identity leaking a
  **previous account's salary/employment data** after an account switch
  (see `earnings_trial_tab.dart`'s own "a prior account's in-memory
  salary remaining visible" comment). This is a deliberate correctness
  mechanism, not accidental redundancy — reverted, left exactly as it
  was, and documented here per Phase 6's own "Preserve necessary fallback
  mechanisms when they serve a legitimate purpose."
- **`GET /work-sessions/active` and `GET /work-orders/scheduling` use a
  strict `@RequirePermission('work_orders.read')` decorator with no
  Technician-role fallback**, unlike their sibling routes on the same
  controllers (which call `assertPermissionOrTechnician`, confirmed by
  reading work-sessions.controller.ts/scheduling.controller.ts directly).
  Whether this actually 403s for a real Technician mobile account depends
  on whether the Technician role literally holds `work_orders.read` in
  `core.role_permissions` — **not verifiable without live database
  access**, which this task and every prior round's constraints forbid.
  No Flutter-side fix exists for a permission-grant-dependent 403, and
  the Backend is read-only this round regardless — documented as an
  unresolved Backend-side risk, not fixed.
- **`/team-members` and `leave.*`/`attendance.read` self-scoping** carry
  the same unverified-grant caveat (per the Backend-route investigation)
  — documented, not fixed, same reason.
- **`leave.controller.ts`'s `POST /leave` still requires client-submitted
  `employeeId` + `createdBy`**, and nothing server-side enforces they
  match the caller. Flutter already sends both as the caller's own id —
  this is Flutter correctly complying with an existing contract that
  itself trusts the client more than Phase 4's ideal; fixing the trust
  boundary would be a Backend change, out of scope ("Do not change
  Backend source code... The Backend repository is read-only for this
  task").
- **Payroll family has no self-service "my earnings" route at all** —
  every `payroll*` endpoint is elevated/management-only. If any Flutter
  payroll-management call ever executes on a plain Technician account it
  would 403 by design; the actual self-service earnings screen uses
  `/compensation/current` and `/team-members/:id` instead, which are
  correctly scoped. No gap for self-service earnings.
- **`checkIn()`'s request already sends real structured
  `latitude`/`longitude`/`accuracy`/`selfieStorageKey` fields correctly**,
  but additionally folds a redundant "GPS: ..." string into `notes` too.
  Harmless duplication (not data loss, unlike the checkout bug above) —
  left as-is to keep this round's diff focused on genuine defects.

## 5. Changes Implemented (Phase 6/Phase 8-D)

All changes are in `lib/services/technician_service.dart` unless noted:

- `checkOut()` — removed the dead `/technician/check-out` first-try call;
  calls `_closeSessionViaNestApi` directly.
- `endFromBreak()` — removed the dead `/technician/end-from-break`
  first-try call; calls `_closeSessionViaNestApi` directly.
- `getHistory()` — removed the dead `/technician/history` first-try
  call; calls `_getHistoryFromNestApi` directly.
- `_tryGetAssignments()` — now takes `selfUserId` and requests
  `/work-assignments?teamMemberId=<selfUserId>` instead of an unscoped
  call.
- New `_getActiveSessionAsList()` — fetches `/work-sessions/active?userId=<self>`
  and correctly parses its `{activeSession: ...}` wrapper into a 0-or-1
  item list; replaces the old `_safeGetList(..., '/work-sessions/active')`
  call (which could never have worked, for either reason above) in
  `_getMyJobsFromNestApi`.
- `_closeSessionViaNestApi()` — `latitude`/`longitude`/`accuracy`/
  `selfieStorageKey` are now sent as real `CheckOutDto` fields on both
  the `/break` and `/check-out` POST, instead of being folded into a
  synthesized `notes` string; the fallback `PATCH` path also gained
  `checkOutAccuracy`/`checkOutSelfieStorageKey` for the same reason.
- `_confirmJobStatusViaNestApi()` — collapsed to a single
  `POST {jobStatus}` call; removed the other 5 guessed payload shapes
  and the retry loop around them.
- `_currentUserIds()` — candidate set narrowed to `id`/`userId`/`user_id`
  only; removed `employeeCode`/`employee_code`/nested `employee.id`.
- `_currentUserNameTokens()` — removed entirely (no remaining caller).
- `_resolveTeamMemberFromList()` — removed entirely (its id-match
  branch was already fully redundant with direct `core.users.id`
  comparisons done elsewhere; its name-match branch was the exact
  anti-pattern Phase 4 names).
- `_parseTechnicians()` — `nameTokens` parameter and its username/name/
  email matching removed; matches by id only now.
- `_getReferenceData()` — `/team-members` fetch and its `teamMembers`
  field removed from the cached reference-data bundle (no remaining
  consumer); `_cachedTeamMembers` field removed.
- `_getHistoryFromNestApi()` — removed its own now-unused
  `_getReferenceData` call entirely (3 fewer HTTP requests per history
  load).
- Both `_parseTechnicians(...)` call sites (`_getMyJobsFromNestApi`,
  `getJobDetail`) and both `_resolveTeamMemberFromList(...)` call sites
  (`_getMyJobsFromNestApi`, `_getHistoryFromNestApi`) updated/removed to
  match the above.

`lib/services/payroll_service.dart` — **no net change** (one change was
made and then reverted in the same round; see Finding 4 in §4 above).

## 6. Routes Reused (Phase 3/E)

No new Backend route was created or requested anywhere in this round
(the Backend repository was not modified at all). Every fix above
corrects Flutter to use an **existing** Backend route correctly:
`GET /work-sessions/active` (with its required param and real response
shape), `GET /work-assignments` (with its required self-service param),
`POST /work-sessions/:id/check-out` (with its full field set),
`POST /work-sessions/:id/confirm-job-status` (with its real, single
body shape), and the already-existing Nest routes behind the three
removed dead `/technician/*` legacy paths.

## 7. Unresolved Issues (Phase 3-C / Phase 8-F)

See the "Investigated, NOT changed" list in §4 above for the full list
with reasoning. In short: three permission-grant-dependent potential
403s (`work-sessions/active`, `work-orders/scheduling`, `team-members`/
`leave`/`attendance.read` self-scoping) cannot be confirmed or fixed
without live `core.role_permissions` access, which is unavailable and
out of scope; `leave.controller.ts`'s client-trusted `employeeId`/
`createdBy` is a Backend-side trust-boundary question, out of scope
since the Backend is read-only this round.

## 8. Verification Results (Phase 7)

- **Static analysis — actually run:** `dart analyze .` (whole Flutter
  repository, both before any edit as an implicit baseline via the clean
  starting state, and after every edit) — **"No issues found!"** both
  times, including the final state after the revert in §4.
- **Tests — actually run:** `flutter test` (whole suite) —
  **207 tests passed, 1 skipped, 0 failed** in the final state. An
  intermediate state (before reverting the `payroll_service.dart` change
  described in §4) had **3 failing tests**; this was caught by running
  the suite, diagnosed correctly, and reverted — not silently left
  failing or worked around.
- **Not performed, per Phase 7.3's explicit instruction:** no live
  request to the production API
  (`https://api.cirrusmarine.site/api/v1/ems`) was made; no production
  credentials were used; no production data was read or modified.
- **Not performed:** `flutter build` (not requested by Phase 7, which
  asks for analysis + tests only); a live authenticated exercise of any
  corrected endpoint (blocked by the same no-live-request rule above).

## 9. Final Assessment (Phase 8-H)

The Flutter app's Technician-facing API integration had six genuine,
independently-confirmed contract mismatches with the current Backend
(an always-404ing active-session call, a wrongly-shaped response parse
for it, an unscoped self-service call the Backend actually rejects
without a query param, silent GPS/selfie data loss on checkout, wasteful
request-shape guessing on job-status confirmation, and three uncached
dead legacy routes) plus a real identity-resolution anti-pattern
(name/email/employeeCode matching, a holdover from before `hr.team_members`
was merged into `core.users`). All were fixed this round using only
existing Backend routes, verified by static analysis and the full test
suite (207 passed), with one attempted fix caught by the test suite and
correctly reverted rather than forced through. The remaining open
questions are all permission-grant verifications that need live
database access this task does not have, and one Backend-side trust-
boundary question (`leave`'s client-submitted identity) that is out of
scope since the Backend is read-only this round. No new Backend route
was created or needed.

# v1 — Flutter App API Audit & Live Testing

**Task:** `flutter_app_api_audit_live_test`  
**Date/time:** 2026-12-01 16:06:41 Asia/Bangkok (UTC+7)  
**API base URL:** `https://api.cirrusmarine.site/api/v1/ems`  
**Result:** PARTIAL — source inventory and safe unauthenticated GET probes completed; Admin/Technician authentication and production writes were not tested.

## Scope and Method

- Inspected the Flutter source under `lib/`, especially `services/auth_service.dart`, `attendance_service.dart`, `technician_service.dart`, `payroll_service.dart`, `leave_service.dart`, `screens/device_check_screen.dart`, and the screens that invoke those services.
- Derived the endpoint inventory from actual request construction and call sites, including fallback requests. The production base URL is the code default; platform compile-time `API_BASE_URL_*` values and `.env` values can override it.
- Made **26 read-only GET requests** to the live API without credentials. Response bodies were not printed or stored; only status, content type, and top-level JSON keys were observed. One additional harmless placeholder storage-file lookup was used to avoid guessing that a file download route is public; the app does not itself issue a GET to that route.
- Did not send login attempts, writes, uploads, approvals, deletes, check-ins/check-outs, or other state-changing requests. The task names `admin` and `M` but contains no passwords. A local environment/config key-name scan found no test-account credential keys. No credentials were guessed or printed.
- Existing working-tree modifications were present before this audit in generated Flutter plugin registrants and `pubspec.lock`; they were left untouched. This task created only this report.

## Authentication, Role Gates, and Response Handling

- `AuthService` stores JWTs using `SecureTokenStore`; API clients send `Authorization: Bearer <token>` on authenticated requests. Login persists `accessToken`, `user`, `roles`, and `permissions`. Session restoration validates through `/auth/me`; web can restore through `/auth/sso` (cookie-based), while native platforms without a token show login. Logout calls the API best-effort and then clears local state.
- Attendance requests require a local token before sending. Technician requests add a bearer header when a token is present. Payroll and leave add it when available; their UI call paths normally follow login. A backend 401 response remains possible if those services are reached without a valid session.
- Client-side role/permission gates: Technician Mode accepts `Technician` or `Admin`; payroll management UI accepts HR Officer, Admin, Accountant, Owner, or selected payroll permissions; leave approval UI accepts Admin, HR Officer/HR, Owner, Manager, or selected leave permissions. These are UI decisions based on saved auth data, **not proof of server-side authorization**. Backend source was not in scope, and no authenticated calls were available to verify backend permission enforcement.
- List parsing is intentionally tolerant in several services: technician lists accept bare arrays and common `data`/`items` wrappers and follow `page`/`limit` pagination (up to five pages, usually limit 200); attendance history expects a bare array; leave accepts list/envelope variants and sorts locally by `createdAt`; payroll employee listing expects `{ "employees": [...] }`; technician history's direct route expects `{ "items": [...], "isAdmin": boolean }`.
- Error handling is service-specific. Auth restoration distinguishes 401 from 403/server/network errors; attendance parses JSON error maps and queues/retries attendance events with the same request ID; technician flows parse JSON messages and use selected 404/405 fallbacks; payroll/leave throw on non-2xx. No server-side response data beyond error-key names was captured in this unauthenticated run.

## Endpoint Inventory

All paths below are relative to the API base URL above. `JWT` means the app sends a bearer token. Server permission names are listed only where the Flutter source has a client-side gate; actual backend enforcement could not be established from this app repository. Response structures below are **Flutter expectations**, not authenticated live observations.

### Auth and device status

| Method and path | Feature / caller | Request and expected response / use | Auth / role |
|---|---|---|---|
| `POST /auth/login` | Login screen | JSON `{username, password}`; expects `{accessToken, user, roles, permissions}` and saves session. | No existing JWT; both roles. NOT TESTED (credentials absent). |
| `GET /auth/me` | Splash/session restore, payroll identity lookup, account switching | Expects user/session map with `user`, roles and permissions; confirms saved user identity. | JWT; both. |
| `GET /auth/sso` | Web session restore | Expects the same session result; browser cookie credentials are used by the web client. | Cookie-based, no bearer required by this call; web only. |
| `POST /auth/logout` | Logout | No business payload; invalidates remote session best-effort, then local token/user/roles/permissions are cleared. | JWT; both. NOT TESTED (changes session). |
| `GET /health` | Device & Connection Check screen | Expects JSON health object; screen displays service/reachability and permission/device checks. | No bearer in call. |

### Attendance and file upload

| Method and path | Feature / caller | Request and expected response / use | Auth / role |
|---|---|---|---|
| `GET /app-attendance/status` | Attendance screen; technician check-in refresh | Expects JSON map with current attendance/window state. | JWT; employee and Technician/Admin flows. |
| `GET /attendance/windows` | Attendance screen | Expects bare array or `data`/`windows`/`items` array; each row parsed as a window config. Non-2xx degrades to an empty list. | JWT sent; both. |
| `GET /attendance/today` | Attendance summary | Expects map, optionally wrapped in `data`; returns null on non-2xx. | JWT sent; both. |
| `GET /attendance?employeeId=<user.id>&from=YYYY-MM-DD&to=YYYY-MM-DD` | Monthly attendance history | Expects a **bare JSON array** of attendance records. App always supplies the signed-in user ID and date range. | JWT; both, self-scoped by app. |
| `GET /app-attendance/my-scans?from=YYYY-MM-DD&to=YYYY-MM-DD` | Monthly scan history | Expects a bare JSON array; deliberately sends no employee/user ID because the endpoint should derive identity from JWT. | JWT; both. |
| `POST /app-attendance/events` | Attendance check-in/out, retries, technician attendance event | JSON includes `clientRequestId`, optional latitude/longitude/accuracy, `selfieStorageKey`, notes. App persists request ID before sending and reuses it for retries. Expects JSON map; 201 is new event, other 2xx is treated as replay. | JWT; both. NOT TESTED (writes attendance). |
| `POST /app-attendance/pending-checkout/resolve` | Resolve missed checkout | JSON `{clientRequestId, workDate}`; result interpreted as resolved/replay/already-resolved. | JWT; employee self-service. NOT TESTED (changes attendance state). |
| `POST /storage/uploads` | Attendance and technician report photo upload | Multipart `file`, `category` (`attendance` or `technician-report`), `employeeId`; attendance adds `uploadRequestId`, report-photo upload currently omits it. Expects JSON `{storageKey: string}`. | JWT; both applicable flows. NOT TESTED (production upload). |

The app constructs `/storage/files/<encoded-key>` URLs for report photo metadata, but no Flutter `http`, `Image.network`, or `NetworkImage` call to download those files was found in this checkout. Therefore it is not counted as an app-called endpoint.

### Technician, jobs, and work sessions

| Method and path | Feature / caller | Request and expected response / use | Auth / role |
|---|---|---|---|
| `GET /projects` | Job/history enrichment fallback | Paginated list; merges project names into jobs/history. | JWT; Technician/Admin flow. |
| `GET /vessels` | Job/history enrichment fallback | Paginated list; merges vessel names. | JWT; Technician/Admin flow. |
| `GET /assets` | Job/history enrichment fallback | Paginated list; merges asset data. | JWT; Technician/Admin flow. |
| `GET /team-members` | Technician identity/name resolution and history fallback | Paginated list; app matches current user by IDs/names. | JWT; Technician/Admin flow. |
| `GET /team-members/:userId` | Pay Estimate employment details | Expects map whose `id` equals current user ID; reads department, employmentType, startDate. | JWT; signed-in user. |
| `GET /work-assignments` | Technician job list | Paginated assignment list; app derives assigned job IDs. | JWT; Technician/Admin flow. |
| `GET /work-orders` | Technician jobs/history fallback | Paginated list; app merges assignment/session data and identifies target jobs. | JWT; Technician/Admin flow. |
| `GET /work-orders/:jobId` | Job detail | Expects work-order map; merges into a previously loaded job fallback. | JWT; Technician/Admin flow. |
| `GET /work-orders/scheduling` | Scheduled Job list/history | Paginated list; app distinguishes Scheduled Job IDs from Work Order IDs. | JWT; Technician/Admin flow. |
| `GET /work-orders/scheduling/:scheduledJobId` | Scheduled Job detail/history fallback | Expects scheduled-job map merged into local detail. | JWT; Technician/Admin flow. |
| `GET /work-sessions` | Job dashboard and history fallback | Paginated sessions; app uses session ID, target IDs, user ID, checkout times and status. | JWT; Technician/Admin flow; local history filters self unless Admin. |
| `GET /work-sessions/active` | Current job state | Parsed as a list response by technician dashboard. | JWT; Technician/Admin flow. |
| `GET /technician-reports` | Report history and post-submit verification | Expects a list (scheduled-report verification specifically requires a bare array); matches `workSessionId`, `scheduledJobId`, and status. | JWT; Technician/Admin flow. |
| `GET /technician/my-jobs` | Preferred technician dashboard route | If 2xx, expected dashboard data; on 404, app falls back to the NestJS resource calls above. | JWT sent; Technician/Admin. |
| `GET /technician/history` | Preferred technician history route | Expects `{items, isAdmin}`; on 404, app reconstructs history from sessions, reports, work orders and reference data. | JWT sent; Technician/Admin. |
| `POST /work-sessions/check-in` | Technician check-in | JSON selects exactly a `workOrderId` or `scheduledJobId`, and may include coordinates, accuracy, `selfieStorageKey`, `startNow: true`, notes. Expects session or `{data: session}`. App first records an `/app-attendance/events` event. | JWT; Technician/Admin UI. NOT TESTED (creates work session and attendance event). |
| `POST /technician/check-out` | Technician check-out compatibility route | JSON `{sessionId, windowCode, jobStatus, latitude, longitude, accuracy, photoStorageKey, notes}`. On 404 only, app falls back to session endpoints. | JWT; Technician/Admin. NOT TESTED (changes session). |
| `POST /work-sessions/:sessionId/break` | Start break or mark checkout as on-break | Start-break call has no body; checkout fallback can send notes. Expects updated session map. | JWT; Technician/Admin. NOT TESTED (changes session). |
| `POST /work-sessions/:sessionId/check-out` | Checkout fallback | JSON may contain notes; expects updated session map. On 404/405, app next PATCHes session. | JWT; Technician/Admin. NOT TESTED (changes session). |
| `PATCH /work-sessions/:sessionId` | Checkout compatibility fallback | JSON includes status, checkOutAt, jobStatusAtCheckout, optional coordinates/notes. | JWT; Technician/Admin. NOT TESTED (changes session). |
| `POST /work-sessions/:sessionId/confirm-job-status` | Confirm checkout outcome | App tries candidate JSON shapes (`jobStatus`, `status`, `jobStatusAtCheckout`, boolean fields, then empty) until a 2xx; stops on 401/403/5xx. | JWT; Technician/Admin. NOT TESTED (changes job/session status). |
| `POST /technician/reports` | Older/direct report route | JSON `{sessionId, workDescription, workType, findings, recommendations, photos: string[]}`; on 404, app posts the NestJS DTO route instead. Scheduled-job flow deliberately skips this first call. | JWT expected; Technician/Admin. NOT TESTED (may create a report). |
| `POST /technician-reports` | Technician report submission fallback | JSON includes `workSessionId`, one of `workOrderId`/`scheduledJobId`, optional `technicianId`, `workDescription`, `workType`, `photos: [{url}]`, and submitted status. Expects a report, optionally under `data`; scheduled-job flow verifies the persisted report with GET before clearing its local draft. | JWT; Technician/Admin. NOT TESTED (creates report). |
| `POST /work-sessions/:sessionId/resume` | Resume work after break | No body; expects successful updated session response. | JWT; Technician/Admin. NOT TESTED (changes session). |
| `POST /technician/end-from-break` | End shift while on break | JSON `{sessionId, jobStatus}`; on 404 app falls back to session checkout/patch, status confirmation, and attendance event. | JWT; Technician/Admin. NOT TESTED (changes session). |

### Payroll and leave

| Method and path | Feature / caller | Request and expected response / use | Auth / role |
|---|---|---|---|
| `GET /compensation/current?employeeId=<user.id>` | Pay Estimate | Expects `{current: Compensation|null}`; app verifies returned employeeId matches current user and uses baseSalary only for monthly salary compensation. | JWT; signed-in employee. |
| `GET /payroll/employees` | Payroll Management | Expects `{employees: [...]}`; each profile uses employeeId, name, employment, salary/hourlyRate and items. | JWT; UI-gated HR/Admin/Accountant/Owner or payroll permissions. |
| `PATCH /payroll/employees/:employeeId/rate` | Payroll Management | Partial JSON with optional `hourlyRate` and/or `salary`; no response fields consumed. | JWT; payroll-manager UI. NOT TESTED (changes compensation). |
| `POST /payroll/employees/:employeeId/items` | Add payroll deduction/earning | JSON `{code, name, componentType, calcMode, amount, maxCap?, notes?}`; expects `PayrollAdjustmentItem` map. | JWT; payroll-manager UI. NOT TESTED (creates payroll item). |
| `PATCH /payroll/items/:itemId` | Edit payroll deduction/earning | Partial JSON for name, componentType, calcMode, amount, maxCap/null, isActive, notes; expects item map. | JWT; payroll-manager UI. NOT TESTED (changes payroll item). |
| `DELETE /payroll/items/:itemId` | Remove payroll item | No body; response body ignored. | JWT; payroll-manager UI. NOT TESTED (deletes payroll item). |
| `GET /leave?employeeId=<user.id>` or `GET /leave` | Leave screen and approval screen | Self view sends current employeeId; reviewer view omits it. Expects array or recognized envelope; fields parsed include IDs, type, start/end dates, days, reason, status, createdAt and reviewer note. Client sorts newest first. | JWT; all users for self; reviewer UI is role/permission-gated. |
| `POST /leave` | Submit leave request | JSON `{employeeId, createdBy, type, startDate, endDate, days, reason}`; dates are `YYYY-MM-DD`, days are inclusive; `personal` maps to `other`. Expects leave record directly or under `data`. | JWT; signed-in employee. NOT TESTED (creates request). |
| `POST /leave/:id/approve` | Leave approval | JSON `{payrollTreatment, reviewedBy, reviewNote?}`; response ignored. | JWT; reviewer UI only. NOT TESTED (approves business data). |
| `POST /leave/:id/reject` | Leave rejection | JSON `{reviewedBy, reviewNote?}`; response ignored. | JWT; reviewer UI only. NOT TESTED (rejects business data). |

**Inventory count:** 48 unique method/path templates observed in app request code: 26 GET routes and 22 state-changing/auth-write routes. Dynamic IDs are represented as path parameters. Internal retries/fallbacks to an already-listed route do not add another unique endpoint.

## Live Testing Results

### Safe unauthenticated GET probes

| Result | Requests | Observation |
|---|---:|---|
| PASS | 1 | `GET /health` returned HTTP 200 `application/json`, top-level keys `database`, `dbTime`, `status`, `tableCount`. Values were not copied into the report. |
| PARTIAL | 23 | All other tested bearer-protected GET requests returned HTTP 401 `application/json`. Their response keys were `error`, `errorCode`, `message`, `statusCode`; `/auth/sso` omitted `errorCode`. This verifies unauthenticated rejection only; it does not verify authorized behavior or permissions. |
| PARTIAL | 2 | `GET /technician/my-jobs` and `GET /technician/history` returned HTTP 404 JSON with `error`, `message`, `statusCode`. The Flutter source explicitly handles 404 on both by using the resource-route fallback. That fallback was not executed end-to-end without authentication. |
| FAIL | 0 | No confirmed API behavior failure can be concluded from unauthenticated requests. |

Requests covered every app-used GET route: auth/me, auth/sso, attendance status/windows/today/history/scans, reference lists, assignments, reports, work orders/details/scheduling/details, sessions/active, technician shortcut routes, team-member detail, current compensation, payroll employees, leave, and health. List probes used small page/limit query values where relevant; date/employee queries used valid-format sample values. All protected calls were rejected before pagination, query validation, filtering, sorting, or response data could be assessed.

Sanitized live-response examples (field values intentionally omitted):

```json
{"statusCode":401,"error":"[omitted]","errorCode":"[omitted]","message":"[omitted]"}
```

```json
{"statusCode":404,"error":"[omitted]","message":"[omitted]"}
```

No response values, employee records, tokens, passwords, or personally identifying data were captured in this report.

### Write endpoints

**NOT TESTED:** all 22 POST/PATCH/DELETE route templates. They create or alter sessions, attendance, reports, payroll or leave; upload files; change authentication/session state; or approve/reject requests. No non-production tenant or explicitly disposable fixture was supplied. A failed status would not prove a write had no side effect, so no validation requests were sent to production write paths.

### Admin account

**NOT TESTED.** No Admin password was present in the task text or discovered in local credential-key names. No login attempt was made. Admin-only payroll listing/mutations, all-record leave review, admin technician history, and permission behavior remain unverified live.

### Technician account

**NOT TESTED.** No Technician password was present in the task text or discovered in local credential-key names. No login attempt was made. Technician role login, assigned jobs, own attendance/session/report visibility, and denied admin-only routes remain unverified live.

## API and Flutter Compatibility Findings

### Confirmed

- The production API host is reachable and its health endpoint returned HTTP 200.
- With no bearer token, 23 protected GET routes returned 401. The app's two preferred technician shortcut routes returned 404, and its source contains explicit 404 fallback paths for both.
- The app uses a mix of expected response shapes: bare arrays for attendance history/scans, list wrappers accepted flexibly in several resources, a strict `{employees: [...]}` payroll management response, and a `{items, isAdmin}` preferred technician-history response. These assumptions are visible in Flutter parsing code, but their authenticated compatibility was not tested.
- The leave and payroll clients derive employee/reviewer IDs from the locally saved `/auth/me` user object and send those IDs in query/body fields. Backend ownership/permission enforcement cannot be inferred from client code.

### Potential / unverified

- The missing `/technician/my-jobs` and `/technician/history` handlers add requests and rely on fallback resources. If any required fallback endpoint fails or returns an unrecognized list shape, technician jobs/history can fail even though the shortcut 404 is handled.
- Attendance history decoders require bare arrays; payroll management requires the `employees` envelope; scheduled-report verification requires GET `/technician-reports` to return a bare array. An envelope/field-name difference could cause empty UI data or a report draft to remain pending. No authenticated response was available to confirm these contracts.
- Client role checks hide features but are not a security boundary. Server-side permission checks for payroll, leave approval, attendance, jobs, and reports remain unverified.
- Technician check-in sends `/app-attendance/events` before `/work-sessions/check-in`. If the attendance event succeeds but session creation fails, those two operations can be left out of sync. This is a source-level risk, not a live-observed failure.
- Technician report photo uploads omit `uploadRequestId`, while attendance photo uploads include it. Whether that difference is supported for the `technician-report` category needs server-side contract or safe test-environment verification.
- The check-out/status-confirmation retry sequence attempts multiple payload variants on selected responses. Because these are writes and no backend implementation/test fixture was supplied, side-effect/idempotency behavior is unknown.
- `GET /auth/sso` returned 401 without a browser SSO cookie in this command-line probe; this does not establish whether the web login cookie flow works in a real browser.

## Overall Summary and Remaining Work

The code-derived inventory contains **48** unique API method/path templates. Safe live testing verified one public health route and confirmed unauthenticated rejection on 23 protected GET routes. Two app shortcut GET routes return 404 but are handled by source-level fallbacks. No authenticated Admin or Technician route behavior was verified because the task did not include passwords; no production write endpoint was called.

| Final category | Count |
|---|---:|
| Successfully tested (PASS) | 1 |
| Failed (confirmed behavior defect) | 0 |
| Partially tested | 25 |
| Not tested | 22 |
| Total discovered endpoints | 48 |

To complete the requested role comparison, provide the test credentials through an existing local secret file or secure environment injection (not in this report/chat), then run read-only requests with both accounts. For write flows, use a non-production environment or disposable test fixtures and verify side effects before sending. Authenticated tests should validate list pagination/filtering, permission boundaries, response envelopes, date formats, and fallback behavior. The observed 404 routes should be rechecked through their authenticated fallback sequence. No Flutter or backend source, database, or business data was modified.

# v2 — Authenticated API Response Audit

**Task:** flutter_app_api_audit_authenticated_v2  
**Date/time:** 2026-12-01 16:18:32 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Scope and testing limitations

This update reviews Flutter response parsing for the v1 findings and performs a source-level contract comparison. It does not repeat the v1 endpoint inventory. The API host is not verified as a designated test environment, and no approved local test credentials were supplied. To avoid retrieving private employee or payroll data, no authenticated request was made. No state-changing request was made.

One permitted live request was executed: unauthenticated GET /health. It returned **HTTP 200**, application/json; charset=utf-8, with a JSON object whose top-level keys were status, database, dbTime, and tableCount. Values are omitted. This does not verify any authenticated response contract. It is consistent with the earlier v1 health result and was rechecked for this update.

## v1 findings carried forward

- **PARTIAL:** v1 found 48 unique method/path templates from application source. Its safe unauthenticated probes found the health route reachable, protected GETs rejecting missing authentication, and /technician/my-jobs plus /technician/history returning 404. These prior probes were not repeated in v2.
- **WARNING:** The Flutter client has explicit fallback logic for both technician shortcut routes. That demonstrates app behavior on 404, not that every fallback endpoint or response shape works against the live API.
- **NOT TESTED:** Admin and Technician authenticated behavior, response compatibility against private records, and backend permission enforcement remain unverified. The v1 report's role credentials were unavailable; no credentials or tokens are included here.
- **WARNING:** v1 identified strict response shape assumptions for attendance, scheduled report verification, and payroll employee listing, plus possible partial check-in/event synchronization and upload contract differences. Source inspection below refines these as parser expectations, not confirmed server mismatches.

## Response contract comparison (source review)

The expected shapes below are derived from the Flutter services and models. Unless explicitly identified as the unauthenticated health observation above, they are **not** claims about actual live responses.

| Endpoint / feature | Flutter expected shape and parsing behavior | Compatibility assessment |
|---|---|---|
| GET /technician/my-jobs — technician dashboard | Preferred response is a JSON object parsed into dashboard data, including job/session collections and optional active, break, pending-report, or unassigned sessions. Job/session model fields are predominantly camelCase; missing strings commonly default to empty strings or values such as open, active, and work_order. A 404 triggers fallback reads from work-order, attendance/session, and related resources. | **PARTIAL** — contract is source-derived. Direct route's v1 404 is confirmed from v1 only; fallback success and each fallback's authorization/shape are **NOT TESTED** in v2. Missing required identity/job fields may parse into defaults and affect UI semantics. |
| GET /technician/history — technician history | Preferred response must be an object with items as an array and boolean-like isAdmin (only literal true enables admin UI). Each item uses camelCase fields such as sessionId, checkInAt, optional checkOutAt, durationMinutes, reportId, status, and photo count; several values default if missing. On 404, the client reconstructs history from multiple resources. | **PARTIAL** — strict preferred envelope and fallback are confirmed in source. v1 observed shortcut 404; the v2 fallback requests were **NOT TESTED**. |
| GET /technician-reports — report listing/verification | List extraction accepts a bare array and recognized wrappers including data, items, reports, and other generic list keys. The scheduled-report verification path separately expects the decoded response to be a bare List, then matches report identifiers/status. | **WARNING** — the same resource is consumed through tolerant and strict parsers. An object envelope could populate one flow but fail report verification. Actual authenticated shape is **NOT TESTED**. No report was submitted. |
| GET /attendance — attendance history | Expects a bare JSON array of objects and drops non-object elements; an envelope is rejected on successful status. Query dates are formatted YYYY-MM-DD, with employee ID included for history. Error responses are parsed into attendance API exceptions using message fields. | **WARNING** — strict array assumption; live response compatibility **NOT TESTED**. No private attendance records were requested in v2. |
| GET /app-attendance/my-scans — monthly scan history | Expects a bare JSON array, sends from and to as YYYY-MM-DD, and deliberately sends no employee ID because the client expects identity to come from the authenticated session. | **WARNING** — strict array assumption; authenticated identity scoping and actual response **NOT TESTED**. |
| GET /payroll/employees — payroll management | Expects a JSON object with an employees array. Each employee parser reads camelCase employeeId, name, salary/hourlyRate, status, and optional items; absent values default or become null. | **WARNING** — envelope must be exactly employees; employee ID parser does not accept employee_id, unlike the self-compensation parser. Backend shape/access are **NOT TESTED**. No payroll data was requested. |
| GET /compensation/current?employeeId=<saved user id> — own base pay | Expects { "current": object-or-null }. Null/missing current becomes an empty configuration. For an object, client requires returned employeeId or employee_id to match the saved /auth/me user's id; otherwise it discards the result. Salary aliases include baseSalary, base_salary, or salary, but salary is only used when compensation type is salary and frequency is monthly. | **PARTIAL** — parser and ownership comparison are source-confirmed. User id versus employee ID mapping, effective-date selection, server ownership enforcement, and actual response are **NOT TESTED**. This check is a client-side guard, not proof of backend authorization. |
| GET /leave — leave requests | Accepts bare arrays or arrays under data, items, leaves, rows, or results. Leave fields accept camelCase/snake_case aliases for IDs, dates, types, and review notes. Invalid/missing dates use current-date fallbacks; invalid end-before-start is clamped to start. onlyMine sends employeeId when available and also locally filters exact employee ID. Errors extract message (including array messages). | **PARTIAL** — parser is tolerant of common envelope/field variants, but fallback dates can conceal malformed/missing server dates. Authenticated response and ownership enforcement are **NOT TESTED**. |
| GET list resources used by technician fallback — work orders, work sessions, assignments, scheduling, and reference data | Shared list parser accepts bare arrays and recognized list wrappers; paged reads request limit=200, then subsequent pages up to five, using totalPages/hasNextPage metadata when recognized or short-page termination otherwise. Non-401 errors can be suppressed by safe fallback helpers, yielding empty data. | **PARTIAL** — parsing and pagination policy are source-confirmed. Actual envelope, metadata, and role access are **NOT TESTED**. A suppressed endpoint error can look like an empty history/dashboard. |
| POST /storage/uploads — attendance/report photo upload | Multipart upload. Client requires a successful JSON response containing nonempty string storageKey; other success shapes fail locally. Technician-report flow reuses the uploader with report category and does not provide the same upload request ID used by attendance upload. | **NOT TESTED** — upload is state-changing and prohibited in this audit. Server support for the category and differing request ID behavior remains unverified. |
| API errors across reviewed services | Attendance and technician services decode JSON objects and commonly read message; leave accepts string or array message; payroll throws on non-2xx and does not expose a richer typed error parser in the reviewed method. Successful malformed JSON/object shapes can become empty/default values in several technician list helpers. | **PARTIAL** — client-side behavior is source-confirmed. Live error formats were not tested in v2. Envelope or non-JSON error bodies may degrade to generic errors or empty fallback data. |

### Dates, nulls, and entity identifiers

- Query date formatting for attendance range reads is date-only YYYY-MM-DD. Leave date parsing accepts date-only or parseable timestamp strings and converts timestamps to local time; missing/invalid values fall back to today's date. Technician session/report timestamps are parsed as ISO-compatible strings, with local conversion used for report deadlines. Backend timezone and boundary semantics were not verified.
- Null handling varies: compensation current:null intentionally maps to an empty payroll configuration; missing session/job fields may be defaulted; required collection envelopes sometimes map to an empty list rather than raising an error. A structurally valid but incomplete response can therefore appear as missing data rather than an explicit parse failure.
- Technician history reconstruction links reports to sessions using workSessionId/work_session_id variants and jobs by IDs; the source includes fallback matching paths. Exact backend entity relationship and identifier guarantees cannot be confirmed from this client-only inspection.
- User identity is read from saved auth user id for self compensation and leave filtering. Whether that value is the backend employee entity ID is an unresolved mapping question; no account data was accessed.

## Review of v1 source-level findings

| Item | v2 result |
|---|---|
| /technician/my-jobs and /technician/history shortcuts | **PARTIAL** — v1 recorded 404; source confirms 404 fallback branches. No live fallback requests made in v2. |
| Technician job/history fallback behavior | **PARTIAL** — source confirms multi-endpoint reconstruction and pagination/list wrapper tolerance. Actual combined result and permissions are **NOT TESTED**. Some non-401 fallback errors are suppressed, risking empty results. |
| Attendance history array parsing | **WARNING** — source requires a bare array; no v2 live response. |
| Monthly scan history array parsing | **WARNING** — source requires a bare array and relies on authenticated identity; no v2 live response. |
| Payroll employee response envelope | **WARNING** — source requires {employees: [...]}; employee row ID is read from camelCase only. No authenticated response. |
| Technician report verification response parsing | **WARNING** — listing helper accepts envelopes, but verification requires a top-level array. No report writes or live response. |
| Leave response envelope/date handling | **PARTIAL** — multiple list wrappers and date/name aliases accepted; missing/invalid dates silently fallback to current day. No authenticated data requested. |
| Session and job status parsing | **PARTIAL** — camelCase fields and defaults are used; status values are consumed as strings, with active/break logic comparing expected values. No live response comparison. |
| Photo upload response expectations | **NOT TESTED** — client requires {storageKey: non-empty string}; upload prohibited. |
| Error handling/API exceptions | **PARTIAL** — parsers inspect selected message fields; some fallback paths suppress non-401 errors. Actual server errors beyond v1 unauthenticated statuses were not examined. |

## Confirmed and potential compatibility issues

### Confirmed

- **PASS:** The only v2 live response obtained was the public health response: HTTP 200 JSON object with the four top-level keys listed above. No private values are recorded.
- **NOT TESTED:** No authenticated app response was obtained, so this audit confirms no new live app/backend response mismatch.
- **WARNING:** Source-level parser strictness is inconsistent for technician report listing versus verification (generic list extraction versus top-level array requirement). This is a confirmed client contract inconsistency; it is not evidence that the backend response is incompatible.
- **WARNING:** EmployeePayrollProfile.fromJson reads employeeId but not employee_id, whereas the own-compensation path accepts both. This is a confirmed parser alias difference and a potential mismatch only if payroll employee responses use snake_case.

### Potential

- **WARNING:** If the backend wraps attendance history/scans in an object, the Flutter success decoder will throw rather than extract the array.
- **WARNING:** If technician report listing returns an object envelope, the report verification flow may not detect an already-submitted report even though a separate list flow accepts that envelope.
- **WARNING:** If list fallbacks encounter non-401 endpoint errors, some code paths suppress the error and present incomplete/empty results. This needs safe fixture-based testing to establish user-visible impact.
- **WARNING:** If saved auth user.id is not the compensation/leave employee identifier expected by the server, self-pay may be returned as null or leave filtering may omit the current user. No mapping or ownership behavior was verified.
- **WARNING:** Date-only versus timestamp timezone semantics and malformed-date fallback behavior may affect leave and technician deadline displays.

## NOT TESTED

- Authenticated Admin or Technician API requests: environment/test-account status not verified and credentials were not provided via approved local secret mechanism.
- Private compensation, payroll, attendance, leave, job, session, team member, or report response data.
- All writes, uploads, attendance check-in/out, report submissions, leave creation/approval/rejection, and payroll changes.
- Live pagination/filtering/sorting envelopes, error payload variants, server permissions, self-ownership checks, response entity links, and photo storage behavior.
- All v1 live probes other than the safe health check were not repeated in v2.

## Summary and next steps

The v2 source review revisited **11 response-contract groups** and confirms how Flutter parses or defaults their responses. The only live check was public GET /health (**PASS**, HTTP 200, JSON object). Authenticated endpoint compatibility remains **NOT TESTED** because this host is not established as an authorized test environment and no locally supplied credentials were available. No confirmed live incompatibility was added. The next safe step is to run the same read-only response checks against a verified non-production environment using credentials injected through an approved local secret mechanism; write flows should remain excluded unless disposable fixtures and explicit safe testing conditions are available.



# v3 — Authenticated API Live Verification

**Task:** flutter_app_api_audit_authenticated_v3  
**Date/time:** 2026-12-01 16:22:33 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Testing scope and safety limitation

This v3 update continues the existing 48-endpoint inventory and focuses on the requested authentication and read-only response verification. The existing v1 report identifies api.cirrusmarine.site as the production API host. No separate designated test host or written verification that the supplied accounts are test-only was available. No Admin or Technician credentials were present in the task text. The project .env key names inspected for configuration were API_BASE_URL_ANDROID, API_BASE_URL_WEB, and API_BASE_URL_IOS; no credential key names were found. Environment values were not printed or recorded.

Because the target is not verified as a designated test environment and authenticated reads could expose real employee, attendance, payroll, leave, work, or report records, no login or authenticated request was sent. No state-changing request was made. The v1/v2 unauthenticated health observation is not represented as a v3 authenticated test. All response contracts below are source expectations only unless explicitly marked as live verified; none of the requested authenticated endpoint responses were obtained in v3.

## Authentication results

| Account / flow | Result | Details |
|---|---|---|
| Admin login | **NOT TESTED** | No login attempted: target environment and test-account status unverified; credentials not supplied through an approved local secret mechanism. No password or token was accessed. |
| Technician login | **NOT TESTED** | Same limitation; no login attempted. |
| Login response/token fields | **NOT TESTED** | No authentication response obtained. Flutter source review in prior sections describes the expected session fields; no live token/session behavior is asserted here. |
| GET /auth/me | **NOT TESTED** | No authenticated request made; role, permissions, user/employee ID mapping and session behavior remain unverified. |

## Admin results

**NOT TESTED:** No authenticated Admin endpoints were called. Therefore no API can be labeled accessible, denied, or compatible for the Admin role based on v3 evidence. No private records were retrieved.

## Technician results

**NOT TESTED:** No authenticated Technician endpoints were called. Therefore technician shortcut or fallback behavior, data scoping, and role-specific response compatibility remain unverified. No private records were retrieved.

## Prioritized authenticated endpoint results

All entries below are **NOT TESTED** live in v3. HTTP status, content type, returned structure, fields, pagination and role access are unavailable. No statuses or response fields are inferred.

| Method and path | Live result | Flutter expectation / parser reference |
|---|---|---|
| POST /auth/login | **NOT TESTED** | Login flow is implemented in AuthService; no live authentication response obtained. |
| GET /auth/me | **NOT TESTED** | Authenticated current-user response consumed by auth/session services; role and permission fields unverified live. |
| GET /app-attendance/status | **NOT TESTED** | Attendance status object consumed by attendance/clock UI; no authenticated response. |
| GET /attendance/windows | **NOT TESTED** | Attendance window configuration parser; no response structure or date behavior verified live. |
| GET /attendance/today | **NOT TESTED** | Today's attendance summary; no response verified. |
| GET /attendance | **NOT TESTED** | Flutter history parser requires a bare JSON array; no live envelope check. |
| GET /app-attendance/my-scans | **NOT TESTED** | Flutter monthly scan parser requires a bare JSON array and relies on authenticated identity; no live response. |
| GET /technician/my-jobs | **NOT TESTED** | Preferred dashboard response and 404 fallback not rechecked with authentication. |
| GET /technician/history | **NOT TESTED** | Preferred {items, isAdmin} parser and 404 fallback not rechecked with authentication. |
| GET /projects | **NOT TESTED** | Technician fallback's tolerant list parser; no role scope or pagination verified. |
| GET /vessels | **NOT TESTED** | Technician reference-data path; no response verified. |
| GET /assets | **NOT TESTED** | Technician reference-data path; no response verified. |
| GET /team-members | **NOT TESTED** | Technician identity/reference resolution path; no response verified. |
| GET /work-assignments | **NOT TESTED** | Optional technician fallback path; no response verified. |
| GET /work-orders | **NOT TESTED** | Technician jobs/history fallback; no live shape or pagination verified. |
| GET /work-orders/scheduling | **NOT TESTED** | Technician schedule fallback; no response verified. |
| GET /work-sessions | **NOT TESTED** | Technician job/history fallback; no session relationships verified live. |
| GET /work-sessions/active | **NOT TESTED** | Active session status; no response verified. |
| GET /technician-reports | **NOT TESTED** | List parser accepts selected wrappers, while report verification path requires a top-level array; no live shape verified. |
| GET /compensation/current?employeeId=<own user id> | **NOT TESTED** | Client expects {current: object-or-null} and checks returned employeeId/employee_id against saved user id; ownership and mapping not verified live. |
| GET /payroll/employees | **NOT TESTED** | Client expects an employees array envelope; no Admin role access or private payroll response requested. |
| GET /leave | **NOT TESTED** | Client accepts bare or selected wrapped arrays and filters by employee ID for own view; no private leave data requested. |

**Authenticated endpoint count:** 0 verified. The table lists 22 authentication/prioritized route entries that remain untested.

## Fallback verification

- **NOT TESTED:** Authenticated GET /technician/my-jobs and its resource fallback sequence.
- **NOT TESTED:** Authenticated GET /technician/history and its resource fallback sequence.
- No fallback write operation was executed.
- Source-level behavior carried forward from v1/v2: both shortcut routes have 404 fallback branches; fallback readers accept bare arrays and selected wrappers, request pages with limit 200 up to five pages, and can suppress some non-401 errors into empty results. This is code inspection, not a live fallback result.

## Write APIs

All following operations were excluded from live execution. Their source-level request behavior remains as previously documented; this report does not claim a live response contract.

| Operation | Live result | Reason |
|---|---|---|
| Attendance event submission | **NOT TESTED** | Writes attendance/business data. |
| Pending-checkout resolution | **NOT TESTED** | Can modify attendance state. |
| Storage/photo uploads | **NOT TESTED** | Uploads files and create storage records. |
| Technician check-in/check-out | **NOT TESTED** | Modifies attendance/work-session state. |
| Work-session break/resume | **NOT TESTED** | Modifies work-session state. |
| Technician report submission | **NOT TESTED** | Creates/submits a business report. |
| Payroll changes | **NOT TESTED** | Modifies compensation/payroll data. |
| Leave creation, approval, and rejection | **NOT TESTED** | Creates or changes leave records. |

## Flutter compatibility findings

### Confirmed live mismatches

**None established in v3.** No authenticated API response was obtained to compare against Flutter parsers. This does not establish compatibility.

### Source-level potential issues carried forward

- **WARNING:** Attendance history and monthly scan parsers require bare arrays. A wrapped success response would not match those decoders.
- **WARNING:** Technician report list extraction accepts wrappers, but report verification requires a top-level array.
- **WARNING:** Payroll employee listing requires an employees envelope; its row parser reads employeeId but not employee_id.
- **WARNING:** Technician job/history fallbacks suppress some errors and may yield incomplete or empty views; their live results were not checked.
- **WARNING:** The self-compensation client requests with saved auth user id and rejects a returned employee ID that differs. Whether this is the backend's employee identifier and whether ownership is enforced remain unknown.
- **WARNING:** Missing leave dates can fall back to the current date in the parser. Live date formats and timezone semantics were not checked.
- **WARNING:** Authenticated role/permission claims, token issuance/refresh/session behavior, pagination metadata and server-side ownership checks remain unverified.

## Result counts

For the 22 prioritized authentication and read-only route entries in this v3 scope:

| Result | Count |
|---|---:|
| PASS | 0 |
| FAIL | 0 |
| PARTIAL | 0 |
| NOT TESTED | 22 |

Login outcomes are separately reported as **NOT TESTED** for both accounts and are not included as endpoint verification successes. The write API operations listed above are also **NOT TESTED** and excluded from the 22 route count.

## Summary

**Admin login: NOT TESTED. Technician login: NOT TESTED. Authenticated endpoints verified: 0.** The production designation in the existing report and absence of verified test-account credentials prevented safe authenticated reads. No live API/Flutter mismatch was confirmed. Source-level parser risks from v1/v2 remain potential, not live findings. To proceed with authenticated verification safely, provide a verified non-production API host and accounts designated for that environment through an approved local secret mechanism. No source, database, business data, or other report file was modified.

# v4 — Authenticated API Live Testing

**Task:** flutter_app_api_audit_authenticated_v4  
**Date/time:** 2026-12-01 16:27:00 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Scope and credential availability

This audit continued from v1-v3 and attempted to locate the Admin/Technician credentials through the project's existing local configuration without displaying configuration values. The project .env contains API base URL configuration keys only; the process environment contains no Admin/Technician credential or token variable. No literal account passwords were present in the available task context. No login was attempted, no credentials or tokens were extracted from app secure storage, and no authentication bypass was attempted.

As established in the v1 report, this API host is the production API. The user's request authorizes testing within ordinary test-account scope, but no account credentials are available through an approved local mechanism. Therefore, authenticated requests could not be made safely. I continued with two non-mutating unauthenticated GET checks that do not retrieve private records. No business data or source code was changed.

## Actual live checks

Only response metadata and top-level field names are recorded. Response values are omitted.

| Method/path | Authentication sent | HTTP status | Content type | Actual response structure | Flutter compatibility |
|---|---|---:|---|---|---|
| GET /health | None | 200 | application/json; charset=utf-8 | JSON object; keys: status, database, dbTime, tableCount | **PASS** for reachability/JSON object only. This is not an authenticated app contract. |
| GET /auth/me | None | 401 | application/json; charset=utf-8 | JSON object; keys: message, error, statusCode, errorCode | **PARTIAL** — confirms this request requires authentication when no bearer token is sent. It does not test successful /auth/me parsing, token behavior, roles, permissions, or authenticated user fields. |

Pagination does not apply to these responses. No private record values were received or included.

## Authentication and role results

| Flow | Result | Actual evidence |
|---|---|---|
| Admin login | **NOT TESTED** | No usable Admin credentials were available through the task text or approved local configuration; no request was sent. |
| Technician login | **NOT TESTED** | No usable Technician credentials were available through the task text or approved local configuration; no request was sent. |
| Token issuance/session behavior | **NOT TESTED** | No login response or token obtained. |
| Authenticated /auth/me response, roles, permissions | **NOT TESTED** | Only the unauthenticated 401 response above was checked. |
| Admin-versus-Technician authorization comparison | **NOT TESTED** | Neither account could be authenticated. |

## Prioritized authenticated endpoints

The following 21 authenticated read-only route families remain **NOT TESTED** with either account because no token could be obtained:

- GET /app-attendance/status
- GET /attendance/windows
- GET /attendance/today
- GET /attendance
- GET /app-attendance/my-scans
- GET /technician/my-jobs
- GET /technician/history
- GET /projects
- GET /vessels
- GET /assets
- GET /team-members
- GET /work-assignments
- GET /work-orders
- GET /work-orders/scheduling
- GET /work-sessions
- GET /work-sessions/active
- GET /technician-reports
- GET /compensation/current
- GET /payroll/employees
- GET /leave
- GET /auth/me with authentication

No status, content type, response shape, field type, pagination, role scope, or authenticated Flutter compatibility is claimed for these routes.

## Technician fallback verification

- **NOT TESTED:** Authenticated GET /technician/my-jobs and resource fallback calls. Credentials/token unavailable.
- **NOT TESTED:** Authenticated GET /technician/history and resource fallback calls. Credentials/token unavailable.
- No state-changing fallback operation was invoked.
- Source-level expectations remain as recorded in v1/v2: shortcut 404 branches trigger resource reads; list parsing supports selected envelopes and pagination; some fallback errors are suppressed. This was not live-verified in v4.

## Write operations

All write APIs remain **NOT TESTED** for live execution. No requests were sent for attendance event submission, pending checkout resolution, upload, technician check-in/check-out, work-session break/resume, technician report submission, payroll modifications, leave creation, or leave approval/rejection. These actions can create or change production data and were outside the read-only scope.

## Compatibility findings

### Confirmed live findings

- **PASS:** Public health endpoint responds HTTP 200 with a JSON object.
- **PARTIAL:** Unauthenticated GET /auth/me responds HTTP 401 with a JSON error object. This confirms unauthenticated access is rejected; authenticated success compatibility is unknown.
- **No confirmed authenticated API/Flutter mismatch:** none can be established without authenticated responses.

### Potential issues carried forward from source review

- Attendance history and monthly scan parsers require bare arrays.
- Technician report listing accepts selected envelopes, while the report verification flow requires a top-level array.
- Payroll employee listing expects an employees envelope; its row parser accepts employeeId but not employee_id.
- Technician fallback failures can be suppressed into empty/incomplete results.
- Self-compensation relies on saved auth user id matching the employee ID returned by the backend.
- Leave and session date/time parsing may be affected by backend timezone/format choices.
- None of these potential issues was confirmed against authenticated live data in v4.

## Result counts

For authenticated verification, the 21 prioritized read-only route families plus login/session checks were **NOT TESTED**. The two actual network checks were unauthenticated health and unauthenticated /auth/me:

| Result category | Count |
|---|---:|
| PASS | 1 |
| FAIL | 0 |
| PARTIAL | 1 |
| NOT TESTED (authenticated routes/login/session) | 23 |
| Actual HTTP requests executed | 2 |

The PARTIAL result is the unauthenticated /auth/me check; it must not be counted as an authenticated endpoint verified.

## Summary

Admin login: **NOT TESTED**. Technician login: **NOT TESTED**. Authenticated endpoints verified: **0**. The audit did not stop at the production-host finding: it checked the available project/process configuration for authorized credentials and executed the safe public health and unauthenticated /auth/me GET requests. The precise blocker for authenticated work is that no account credentials or authorized token source are available in the task context or local configuration. To complete the requested role comparison, supply the already-designated test credentials through a secure local mechanism, or provide a verified non-production host and corresponding accounts. No Flutter source, backend source, database, business data, or other report file was modified.

# v5 — Authenticated API Verification

**Task:** flutter_app_api_audit_authenticated_v5  
**Date/time:** 2026-12-01 16:32:41 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Authentication and test-scope check

I checked the current task text and available local configuration for Admin/Technician credentials without printing or exposing values. The task text supplies account labels/usernames but no passwords or tokens. The project .env key names are API_BASE_URL_ANDROID, API_BASE_URL_WEB, and API_BASE_URL_IOS; no credentials are defined there. The process environment has no Admin/Technician credential variables. No approved credential source or bearer token is available. No password was guessed, and no credentials or tokens were read from secure app storage.

The earlier report identifies this host as production. That fact alone was not treated as a reason to stop: I performed the safe public health check and unauthenticated /auth/me check below. However, without credentials, account-scoped authenticated reads cannot be made or safely constrained to the two users. Requests to private-data routes without authentication could return data if access control were misconfigured, so those requests were not issued.

## Actual live requests

Only HTTP metadata and top-level key names are recorded. Response values are omitted.

| Method/path | Authorization | HTTP status | Content type | Actual response structure | Result |
|---|---|---:|---|---|---|
| GET /health | None | 200 | application/json; charset=utf-8 | JSON object; keys: status, database, dbTime, tableCount | **PASS** — public health endpoint reachable; not an authenticated app contract. |
| GET /auth/me | None | 401 | application/json; charset=utf-8 | JSON object; keys: message, error, statusCode, errorCode | **PARTIAL** — confirms unauthenticated access is rejected. Authenticated response parsing, roles, permissions, token/session behavior remain unverified. |

No pagination applies to these two responses. No private response values were obtained.

## Admin results

- Login: **NOT TESTED** — no password/token was supplied in current task context or available local configuration.
- Token issuance/session handling: **NOT TESTED** — no login request or token was obtained.
- Authenticated GET /auth/me and account role/permission fields: **NOT TESTED**.
- Read-only application endpoints under Admin scope: **NOT TESTED**.

## Technician results

- Login: **NOT TESTED** — no password/token was supplied in current task context or available local configuration.
- Token issuance/session handling: **NOT TESTED** — no login request or token was obtained.
- Authenticated GET /auth/me and account role/permission fields: **NOT TESTED**.
- Read-only application endpoints under Technician scope: **NOT TESTED**.

## Authenticated endpoints and Flutter compatibility

**Authenticated endpoints verified in v5: 0.** The unauthenticated /auth/me request above does not count as authenticated endpoint verification.

The 21 prioritized authenticated route contracts carried forward from v4 remain **NOT TESTED** for both roles: GET /auth/me with authentication; /app-attendance/status; /attendance/windows; /attendance/today; /attendance; /app-attendance/my-scans; /technician/my-jobs; /technician/history; /projects; /vessels; /assets; /team-members; /work-assignments; /work-orders; /work-orders/scheduling; /work-sessions; /work-sessions/active; /technician-reports; /compensation/current; /payroll/employees; and /leave.

Because no successful authenticated response was obtained, v5 cannot verify authenticated response envelopes, field names/types, null behavior, date formats, pagination, role differences, ordinary-scope filtering, or parser compatibility. **No confirmed live API/Flutter mismatch was established.**

Potential source-level issues remain those documented in v1-v4: strict bare-array expectations for attendance and scan history; different envelope tolerance between report listing and report verification; payroll employee ID alias handling; possible fallback errors rendered as empty results; and unresolved user ID to employee ID mapping. These are not confirmed live mismatches.

## Remaining NOT TESTED items

- Separate Admin and Technician login responses, token/session behavior, authenticated /auth/me, roles and permissions.
- All account-scoped read-only routes listed above, including technician shortcut and resource fallback responses.
- Response pagination, date/time behavior, error parsing, and comparison of Admin versus Technician access.
- All write operations remain excluded: attendance events/checkouts, uploads, technician check-in/out, breaks/resume, report submission, payroll changes, and leave creation/approval/rejection.

## Result counts

| Result | Count |
|---|---:|
| PASS | 1 |
| FAIL | 0 |
| PARTIAL | 1 |
| NOT TESTED — authenticated routes and login/session flows | 23 |
| Actual HTTP requests executed | 2 |

The two non-authenticated network checks account for PASS and PARTIAL. The 23 NOT TESTED count covers 21 prioritized authenticated route checks plus two role-specific login/session flows. No authenticated endpoint is counted as verified.

## Summary

Admin login: **NOT TESTED**. Technician login: **NOT TESTED**. Authenticated endpoints verified: **0**. The task context was checked and contains no credentials; available local configuration contains API base URLs but no credential source. Safe live checks confirmed public health returns HTTP 200 and unauthenticated /auth/me returns HTTP 401. No private records were accessed, no write requests were sent, and no live parser incompatibility was confirmed. To complete authenticated verification, provide credentials through an approved local secret mechanism; I will then test only each account's ordinary authorized read scope. No application source, backend, database, business data, or other report file was modified.

# v6 — Authenticated API Live Testing

**Task:** flutter_app_api_audit_authenticated_v6  
**Date/time:** 2026-12-01 16:39:49 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Scope and data handling

Both credential pairs explicitly supplied in the v6 task were used for independent login attempts. Passwords, bearer tokens, user identifiers, response values, and private record contents are not included here. Authenticated reads were limited to Admin's own identity and self-scoped attendance, scan, compensation, and leave requests. No broad employee/payroll/team or unscoped work-record collection was requested. Technician login failed, so no Technician-private data was requested. No state-changing request was made.

A total of 19 HTTP requests were executed, including repeated Admin login/read calls to confirm response shape and body type. Ten unique API path templates were exercised (the login template was attempted separately for each account). The report records sanitized structure and types only.

## Authentication results

| Account | Method/path | Status | Content type | Response structure | Result |
|---|---|---:|---|---|---|
| Admin | POST /auth/login | 201 | application/json; charset=utf-8 | JSON object; keys: accessToken (string), user (object), roles (array), permissions (array) | **PASS** — token was present in memory only; Flutter's AuthService expects accessToken and saves user/roles/permissions. The token was used as a Bearer token for subsequent authorized reads. |
| Admin | GET /auth/me with bearer token | 200 | application/json; charset=utf-8 | JSON object; keys: user (object), roles (array), permissions (array) | **PASS** — expected authenticated envelope is present. Sensitive user values and permission contents are omitted. |
| Technician | POST /auth/login | 401 | application/json; charset=utf-8 | JSON object; keys: message (string), error (string), statusCode (integer) | **FAIL** — no access token was issued. The supplied credentials were attempted as provided; no alternate username/password variants were tried. |

The Admin token was accepted by protected GET requests, confirming session use for this account. Technician role and permission fields could not be verified because login failed.

## Admin read-only endpoint results

| Method/path | Status | Content type | Actual response structure | Flutter compatibility |
|---|---:|---|---|---|
| GET /app-attendance/status | 200 | application/json; charset=utf-8 | JSON object. Fields include serverTime (date-time string), currentWorkDate (string), currentWindowCode (string), latestEvent (object), latestCountedEvent (object), latestEventCounted (boolean), latestEventNotCountedReason (null), latestEventFlag (null), pendingCheckout (null), pendingCheckoutCheckStatus (string). Values omitted. | **PASS** — JSON object accepted by AttendanceService; null optional fields are handled. Date-time string types are compatible with the app's JSON map flow. |
| GET /attendance/windows | 400 | application/json; charset=utf-8 | JSON error object: message (string), error (string), statusCode (integer). Error text omitted. | **FAIL** — Flutter calls this path without query parameters. Its implementation returns an empty window list for non-2xx, so the UI degrades silently instead of displaying a window configuration. |
| GET /attendance/today | 400 | application/json; charset=utf-8 | JSON error object: message (string), error (string), statusCode (integer). Error text omitted. | **FAIL** — Flutter calls this path without query parameters and maps non-2xx to null. No today's summary is available to the client for this account. |
| GET /attendance?employeeId=<self>&from=2026-11-01&to=2026-12-01 | 200 | application/json; charset=utf-8 | Bare JSON array, zero elements. No pagination envelope. | **PASS** — matches the strict bare-array parser. This only establishes that the API returned an empty array for the requested self-scoped period. |
| GET /app-attendance/my-scans?from=2026-11-01&to=2026-12-01 | 200 | application/json; charset=utf-8 | Bare JSON array, 44 elements, no pagination envelope. Sampled field names/types (values omitted): id/string, source/string, workDate/string, windowCode/string, scannedAt/date-time string, receivedAt/date-time string, createdAt/date-time string, latitude/double, longitude/double, accuracy/integer, counted/boolean, deviceId/string, teamMemberId/string, photoStorageKey/string; nullable fields were null. | **PASS** — bare array matches Flutter's strict decoder. The sampled field types align with map-based parsing and date/string usage. The endpoint used authenticated identity and no employee ID query. |
| GET /work-sessions/active | 404 | application/json; charset=utf-8 | JSON error object: message (string), error (string), statusCode (integer). | **FAIL** for this requested path — route did not resolve for the Admin session. This result alone does not prove a Flutter defect because the reviewed technician service builds active-session state from its dashboard/session flow rather than establishing this exact route as a required Admin call. |
| GET /compensation/current?employeeId=<self> | 200 | application/json; charset=utf-8 | JSON object with current (null). No compensation record fields returned. | **PARTIAL** — response matches the Flutter current-object-or-null envelope and maps to an empty payroll configuration. It does not establish whether a current effective compensation record should exist for this account. |
| GET /leave?employeeId=<self> | 200 | application/json; charset=utf-8 | Bare JSON array, zero elements. No pagination envelope. | **PASS** — matches the Flutter list parser and returned no leave entries for the self-scoped request. |
| GET /technician/my-jobs | NOT TESTED | — | — | Skipped for Admin because the endpoint's Admin scope could include other technicians' jobs; account-own scope was not established. |
| GET /technician/history | NOT TESTED | — | — | Skipped for Admin because an Admin history response could contain other technicians' sessions/reports. |
| GET /projects, /vessels, /assets, /team-members, /work-assignments, /work-orders, /work-orders/scheduling, /work-sessions, /technician-reports | NOT TESTED | — | — | These collection reads were not made because an unfiltered Admin response could expose records outside the authenticated account's own scope. |
| GET /payroll/employees | NOT TESTED | — | — | Skipped because it is an employee-wide payroll listing, outside the own-record limit. |

The app's attendance history method sends the current user's saved user ID plus from/to dates. The query used the authenticated Admin user's own ID; the identifier itself is deliberately not recorded. The compensation and leave queries were likewise scoped to that account's own ID.

## Technician read-only endpoint results

Technician login returned 401 and produced no bearer token. Accordingly, all Technician-authenticated reads are **NOT TESTED**:

- GET /auth/me
- GET /app-attendance/status
- GET /attendance/windows
- GET /attendance/today
- GET /attendance with own employee ID
- GET /app-attendance/my-scans
- GET /technician/my-jobs
- GET /technician/history
- GET /work-sessions/active
- GET /compensation/current with own employee ID
- GET /leave with own employee ID
- Other app list resources and fallbacks

No unauthenticated retry was used to infer Technician response behavior. No Technician records were accessed.

## Fallback and pagination findings

- **NOT TESTED:** Technician /technician/my-jobs and /technician/history response/fallback flow. No Technician token was issued. The Admin endpoints were skipped because the fallback collections may be broader than the Admin's own records.
- The successful Admin scan, attendance, and leave responses were bare arrays without pagination metadata. The scan result contained 44 own-account entries for the selected date range; no pagination behavior was observed on those responses.
- Broad fallback sources such as work orders, work sessions, assignments, reports, and reference-data collections were not fetched, so their live response envelopes and pagination remain unverified.

## Confirmed compatibility issues and potential issues

### Confirmed

- **FAIL:** Admin GET /attendance/windows returns 400 for the same no-query request used by Flutter. The client silently converts this to an empty list.
- **FAIL:** Admin GET /attendance/today returns 400 for the same no-query request used by Flutter. The client silently converts this to null.
- **FAIL:** The supplied Technician login attempt returned 401, so that account could not obtain a session. The report does not infer whether the cause is account status, password validity, or another authentication policy.
- The successful Admin attendance history, scan history, and leave responses matched their observed Flutter collection parsers (bare arrays). Admin compensation's null envelope also matches the parser's documented null handling; whether the null is expected for the account remains unknown.

### Potential / unverified

- The reason for the two attendance 400 responses was not established from source/backend implementation in this task; only the status and JSON error field types were recorded. They may indicate a server requirement missing from the Flutter request or another account/configuration condition.
- Technician shortcut endpoints and their resource fallback response compatibility remain unverified because login failed.
- Admin work-session active route returned 404, but its relevance to the Flutter Admin flow is unconfirmed.
- Admin compensation current:null is structurally compatible, but no independent evidence establishes whether a current compensation row should exist.
- Response compatibility for broad collection endpoints and all server-side role/ownership rules remains unverified because those responses could include other people's records.

## Write APIs

All write operations remain **NOT TESTED** and were not called: attendance event submission, pending-checkout resolution, uploads, technician check-in/check-out, work-session break/resume, technician report submission, payroll modifications, and leave creation/approval/rejection.

## Result summary

| Category | Count |
|---|---:|
| PASS | 6 |
| FAIL | 4 |
| PARTIAL | 1 |
| NOT TESTED | Remaining role/endpoint checks listed above |

Counts above are endpoint/account outcome classifications: Admin login plus the nine successful/failed/partial Admin GET results and Technician login attempt. Repeated requests used to confirm response shapes are not counted as additional endpoint outcomes.

## Overall summary

Admin authentication succeeded (201), and authenticated /auth/me returned 200 with the expected user/roles/permissions envelope. Admin self-scoped attendance status, scan history, attendance history, compensation, and leave were read without exposing values in this report. Two attendance endpoints returned 400 and the active work-session route returned 404. The supplied Technician login returned 401; no Technician reads or fallback requests were made. No broad employee or payroll collections, other users' records, or write operations were accessed. Only this report file was modified.


# v7 — Dual-Role Authenticated API Verification

**Task:** flutter_app_api_audit_dual_role_v7  
**Date/time:** 2026-12-01 16:56:41 Asia/Bangkok (UTC+7)  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems

## Scope and safe request limits

The supplied Admin and Technician Bearer tokens were used without attempting login. Tokens and identifiers were held in process memory and are not reproduced here. All API calls were GET. Requests for attendance, scans, compensation, and leave were scoped to the authenticated account using the identity from that account's /auth/me response, consistent with the Flutter service implementation. No other employee values were recorded.

The Technician's read permissions include team_members.read and work_assignments.read. The corresponding app fallback calls are unfiltered and the backend controllers permit full list results for callers with those permissions. To honor the explicit no-other-employees-private-data restriction, those requests were not made. Other broad HR/payroll collections and broad Admin job/session/report collections were also skipped. Safe Technician scoped resources and non-personal project/vessel/asset reference reads were tested.

**Request accounting:** 47 HTTP request/response exchanges were made, all GET. 46 used the supplied tokens exactly. One exploratory request was discarded after the local Authorization header was malformed; it returned 401 with no record data and is excluded from endpoint compatibility results. There were no POST, PUT, PATCH, or DELETE requests.

## Authentication checks

| Account | GET /auth/me | Response | Role / permission summary |
|---|---:|---|---|
| Admin | 200 initially; later 401 | On success, JSON object with user (object), roles (array), permissions (array). The later response was JSON error object with message, error, statusCode, errorCode; errorCode was AUTHENTICATION_REQUIRED. | Successful response identified role Admin and 154 permissions. Selected relevant codes included attendance.read, work_orders.read, technician_reports.read, and leave.read. Admin token ceased being accepted during the later reference-resource checks. Reason was not established; no login or alternate token was attempted. |
| Technician | 200 | JSON object with user (object), roles (array), permissions (array). | Successful response identified role Technician and 42 permissions. Relevant grants included attendance.read, work_orders.read, technician_reports.read, leave.read, work_assignments.read, team_members.read, projects.read, and assets.read. |

In both successful /auth/me responses, user was an object with string id and username fields plus profile fields; user values are omitted. roles and permissions were arrays of strings. User object did not include a teamMemberId/employeeId field. Successful protected requests establish that each supplied token was accepted at least during the corresponding request window.

## Attendance route investigation: previous HTTP 400 failures

Flutter AttendanceService builds its attendance base as API base plus /attendance. Its fetchAttendanceWindows() and fetchTodayAttendance() issue GET /attendance/windows and GET /attendance/today with no query parameters. Its attendance headers contain Content-Type: application/json and Authorization: Bearer token. Those same paths, headers, and no-query behavior were sent with each token.

| Account | GET /attendance/windows | GET /attendance/today | Error body |
|---|---:|---:|---|
| Admin | 400 | 400 | application/json object: message (string), error (string), statusCode (integer); message was Invalid id format. |
| Technician | 400 | 400 | application/json object: message (string), error (string), statusCode (integer); message was Invalid id format. |

**Confirmed root cause from backend source and matching live error:** the checked-out backend has no GET handlers for /attendance/windows or /attendance/today. AttendanceRecordController registers only GET /attendance and GET /attendance/:id. The unmatched static-looking paths are captured as id values by the dynamic :id route. That route queries a UUID id column; PostgreSQL invalid-text-representation code 22P02 is mapped by PostgresExceptionFilter to HTTP 400 with Invalid id format. This is not a missing-query-parameter problem. The same live error for both roles matches the local backend implementation.

**Confirmed Flutter/API incompatibility:** Flutter calls routes absent from this backend. On non-2xx, fetchAttendanceWindows() silently returns an empty list and fetchTodayAttendance() returns null, so the routing incompatibility becomes missing attendance UI data rather than a visible route error. No additional query parameter was guessed or tested.

## Admin read-only results

| Method/path | Status | Response structure and field types | Compatibility / notes |
|---|---:|---|---|
| GET /app-attendance/status | 200 | JSON object with serverTime/string, currentWorkDate/string, currentWindowCode/string, latestEvent/object, latestCountedEvent/object, latestEventCounted/boolean, latestEventNotCountedReason/null, latestEventFlag/null, pendingCheckout/null, pendingCheckoutCheckStatus/string. Event timestamps were JSON strings; numeric coordinate values were JSON numbers; nullable event fields were null. | **PASS** — object shape accepted by the Flutter status flow; no field values disclosed. |
| GET /attendance?employeeId=<self>&from=<date>&to=<date> | 200 | Bare JSON array, 0 elements; no pagination metadata. | **PASS** — matches the strict bare-array history parser. Query was constrained to this account's ID and a 30-day date range. |
| GET /app-attendance/my-scans?from=<date>&to=<date> | 200 | Bare JSON array, 44 elements; no pagination keys. Sampled element fields included id/string, workDate/string, scannedAt/string, receivedAt/string, createdAt/string, windowCode/string, counted/boolean, latitude/number, longitude/number, accuracy/integer, deviceId/string, teamMemberId/string, photoStorageKey/string; nullable fields were null. | **PASS** — matches Flutter's bare-array decoder and map-based field consumption. The endpoint derives identity from the token. |
| GET /work-sessions/active?userId=<self> | 200 | JSON object with activeSession/null. | **PASS** for the backend route contract when the required own userId query is supplied. The v6 no-query 404 is explained by the controller's required userId. This exact route was not found as a direct Flutter service call in the reviewed flow. |
| GET /compensation/current?employeeId=<self> | 200 | JSON object with current/null. | **PARTIAL** — Flutter expects this envelope and handles null. Backend source confirms the self endpoint accepts core.users.id and looks for the latest effectiveDate not after Bangkok today. No current effective compensation was returned; whether the account should have one is not established. |
| GET /leave?employeeId=<self> | 200 | Bare JSON array, 0 elements; no pagination metadata. | **PASS** — compatible with Flutter's list extractor and self-filtering. |
| GET /projects | 200 on initial request | Bare JSON array, 13 elements. Sampled object fields included id/string, name/string, status/string, clientName/string, ownerName/string, priority/string, dates/string, budget/null. | **PASS** for array parsing. Broad business list, not an employee-private collection. Later Admin requests returned 401 after the token stopped being accepted. |
| GET /vessels | 200 on initial request | Bare JSON array, 11 elements; sampled fields id/name/createdBy/createdAt/updatedAt were strings. | **PASS** for array parsing. Later Admin requests returned 401 after the token stopped being accepted. |
| GET /assets | 401 | JSON error object with message, error, statusCode, errorCode. | **NOT TESTED** for response compatibility because the Admin token was no longer accepted at this request; no retry was attempted after subsequent /auth/me returned 401. |

Admin technician jobs/history, team members, work assignments, work orders, scheduling, work sessions collection, technician reports, and payroll employee listing were not requested because the Admin endpoints may return other employees' jobs, attendance/session evidence, reports, roster, assignments, or payroll details.

## Technician read-only results

| Method/path | Status | Response structure and field types | Compatibility / notes |
|---|---:|---|---|
| GET /app-attendance/status | 200 | Same top-level status object as Admin. pendingCheckout was an object for Technician; latestEvent and latestCountedEvent were objects. Event timestamp fields were strings, coordinates numbers, and nullable fields retained null or string types. | **PASS** — top-level contract matches Flutter's map decoder; nullable pending-checkout object is supported. |
| GET /attendance/windows | 400 | JSON error object with message, error, statusCode; message Invalid id format. | **FAIL** — confirmed missing backend route / Flutter request mismatch described above. |
| GET /attendance/today | 400 | JSON error object with message, error, statusCode; message Invalid id format. | **FAIL** — confirmed missing backend route / Flutter request mismatch described above. |
| GET /attendance?employeeId=<self>&from=<date>&to=<date> | 200 | Bare JSON array, 0 elements; no pagination metadata. | **PASS** — compatible with Flutter parser and scoped to this account. |
| GET /app-attendance/my-scans?from=<date>&to=<date> | 200 | Bare JSON array, 35 elements; no pagination metadata. Sample field names/types matched Admin's scan response. | **PASS** — compatible with strict array parser. |
| GET /technician/my-jobs | 404 | JSON error object with message, error, statusCode; message indicated no GET handler at that path. | **PARTIAL** — Flutter has a 404 fallback branch, but the complete fallback was not executed because some fallback calls are unfiltered and could fetch other employees' information. |
| GET /technician/history | 404 | JSON error object with message, error, statusCode; message indicated no GET handler at that path. | **PARTIAL** — Flutter has a 404 fallback branch; same scope limitation applies. |
| GET /work-orders | 200 | Bare JSON array, 0 elements; no pagination metadata. | **PASS** — backend controller scopes callers without work_orders.update to assigned work orders. Technician's /auth/me permissions showed no work_orders.update grant. |
| GET /work-sessions | 200 | Bare JSON array, 1 element. Sample fields included id/userId/workOrderId/checkInAt/checkOutAt/status/createdAt/updatedAt as strings, optional location/evidence fields as null, durationMinutes as a string. | **PASS** — backend controller defaults non-elevated unfiltered callers to their own userId; its default scope is safe for this Technician. Flutter session model accepts numeric strings for duration and nullable optional fields. |
| GET /work-sessions/active?userId=<self> | 200 | JSON object with activeSession/null. | **PASS** — matches the backend wrapper contract for an own-user lookup. |
| GET /technician-reports | 200 | Bare JSON array, 1 element. Sample fields included workSessionId, technicianId, workDescription, workType, status, createdAt and date/time fields as strings; photos as array; optional links/customer fields as null; cost/hour values as strings. | **PASS** — matches the report list's bare-array path and Flutter's string/map tolerant parsing. Backend controller scopes non-elevated technicians to their linked team-member record. |
| GET /compensation/current?employeeId=<self> | 200 | JSON object with current/null. | **PARTIAL** — envelope is parser-compatible. Backend ownership check confirms user.id mapping; no current effective compensation was returned for this account. |
| GET /leave?employeeId=<self> | 200 | Bare JSON array, 1 element. Sample fields included employeeId/string, employeeName/string, type/string, startDate/string, endDate/string, createdAt/string, status/string, reason/string; nullable review fields were null. Values omitted. | **PASS** — field aliases and date strings are supported by the Flutter leave model; client also filters by this account's ID. |
| GET /projects | 200 | Bare JSON array, 13 elements; no pagination envelope. Sample field types are the same as Admin. | **PASS** for Flutter's list parser. |
| GET /vessels | 200 | Bare JSON array, 11 elements; no pagination envelope. | **PASS** for Flutter's list parser. |
| GET /assets | 200 | Bare JSON array, 0 elements. | **PASS** for Flutter's list parser. |

Technician /auth/me showed 42 permissions, including projects.read and assets.read. The API returned normal JSON arrays for these reference resources. Values were not copied into the report.

## Fallback verification and remaining untested routes

The preferred Technician shortcut GETs both returned 404, which activates the Flutter fallback. Safe fallback components were independently read as above: assigned work orders returned an empty array; the own-scoped work-session collection returned one item; technician reports returned one item; project/vessel/asset reference reads returned arrays.

The full fallback was **NOT TESTED** because source inspection showed it also calls GET /work-assignments without a teamMemberId and GET /team-members without a user filter. The Technician's authenticated permissions include work_assignments.read and team_members.read. Backend WorkAssignmentController allows a caller with work_assignments.read to retrieve the unfiltered assignment list; TeamMemberController's authorized GET returns the full team-member list. Those responses could include other employees' assignments and personal data, so neither request was executed. This is a confirmed app fallback scope/privacy risk from Flutter request construction plus actual role permissions and backend controller behavior; no broad payload was retrieved.

Other **NOT TESTED** paths and reasons:

- GET /team-members — unfiltered employee roster and profile data.
- GET /work-assignments — unfiltered Technician permission would allow the full assignment collection; /auth/me has no teamMemberId, and resolving one via the roster would itself require the prohibited broad read.
- GET /work-orders/scheduling — unfiltered scheduled jobs could include other technicians' schedules.
- Admin GET /work-orders, /work-sessions, /technician-reports and Admin technician history/jobs — elevated Admin permissions may return other employees' operational records.
- GET /payroll/employees — broad private payroll records, expressly excluded.
- Remaining Admin broad HR/operational collections — excluded to honor own-record scope.
- Admin assets response compatibility — subsequent Admin token requests returned 401; no retry or login was attempted.
- Pagination beyond the returned first-page-sized arrays was not tested. Successful collection responses were bare arrays without pagination metadata; no evidence of additional pages was observed.

## Confirmed issues versus potential findings

### Confirmed live/API compatibility issues

1. **Flutter attendance route mismatch:** both roles receive 400 Invalid id format from /attendance/windows and /attendance/today. Flutter calls these paths without query parameters. Local backend has no static handlers for these routes; both are captured as /attendance/:id and fail the UUID lookup. The PostgreSQL filter maps invalid UUID code 22P02 to the observed 400. The Flutter UI silently maps these failures to empty windows/null today status.
2. **Technician shortcut routes absent:** /technician/my-jobs and /technician/history return 404 for the valid Technician token. Flutter does enter its fallback, but that fallback is not safe to execute completely under the user's own-record restriction.
3. **Admin token acceptance changed during the audit:** Admin /auth/me initially returned 200, then returned 401 AUTHENTICATION_REQUIRED. Later Admin resource calls also returned 401. The cause was not determined, and no refresh, login, or alternate credential was attempted.

### Source-level privacy/compatibility concern confirmed from role permissions

The Technician fallback sends unfiltered /work-assignments and /team-members list requests. The authenticated role had read permissions for both, and backend handlers permit full list access with those permissions. A complete fallback can therefore load assignment/roster data beyond the Technician's own records. Those responses were intentionally **NOT TESTED** and no data leak is claimed as live-observed.

### No confirmed mismatch

Successful /auth/me, status, own attendance/scans, own leave, self-scoped sessions/reports, and bare-array work-order/reference responses matched the corresponding Flutter response handling. Both compensation responses were structurally compatible current:null responses; whether a current compensation row should exist is unknown.

## Request totals and final summary

- Total HTTP exchanges: **47 GET requests**, including repeated checks; one rejected malformed-header exploratory request returned 401 and yielded no record data.
- Admin /auth/me: **200 initially**, later **401 AUTHENTICATION_REQUIRED**; successful response role Admin, 154 permissions.
- Technician /auth/me: **200**; role Technician, 42 permissions.
- Technician shortcut endpoints: both **404**, with fallback only partially checked because broad fallback requests were unsafe.
- Confirmed Flutter/backend mismatches: missing attendance windows/today handlers; absent technician shortcut routes with incomplete safe fallback; and a confirmed fallback scope/privacy risk for broad assignment/team-member fetches.
- No business write, database change, or source-code change was performed. Only api_app_test.md was updated.

# v8 — Frontend Data Requirements for Confirmed Error Routes

**Task:** Flutter Frontend Error Route Data Requirements Audit  
**Date/time:** 2026-12-01 17:45:17 Asia/Bangkok (UTC+7)  
**Project:** Cirrus EMS Flutter App  
**API base URL:** https://api.cirrusmarine.site/api/v1/ems  
**Scope:** Flutter source inspection only. No additional API requests were made. Findings below distinguish source-confirmed behavior from the v1-v7 live observations already recorded above.

## Executive findings

- The Flutter service defines GET /attendance/windows and GET /attendance/today, but no production Dart caller in lib/ invokes either method. Their 400 responses therefore do not directly fail the current AttendanceScreen's initial load or its displayed attendance status.
- The current attendance UI obtains current window/date/latest scan state from GET /app-attendance/status; it derives completed window codes from GET /app-attendance/my-scans and uses local display labels. These sources overlap with some intended information, but do not supply the complete remote window configuration or a separate today-summary object.
- GET /technician/my-jobs is called during Technician AttendanceScreen loading and polling; GET /technician/history is called when the Technician History screen loads. Both explicitly switch to fallback logic on 404.
- The job/history fallbacks join work orders, assignments, sessions, reports, schedule data, and reference data. Some individual sources have safe Technician scoping, but the app also requests unfiltered assignments and team members. The v7 review found the Technician has permission to read both lists, and backend handlers can return the broad lists. The full fallback must not be treated as Technician-only merely because the UI later matches or filters records.
- The active-session fallback request is also mismatched: it treats /work-sessions/active as a list and omits the required userId, while the backend returns an object with activeSession when the caller provides userId.

## 1. Attendance routes

### 1.1 GET /attendance/windows

**Call path and current use**

- The method is AttendanceService.fetchAttendanceWindows() in lib/services/attendance_service.dart:845-876. It forms the URI from _attendanceRecordsBaseUrl (:912-913) plus /windows, with no query parameters, and calls shared _headers() (:336-349). Those headers require a saved token and contain Content-Type: application/json and Authorization: Bearer token; no Accept header is added by this method.
- The method has no caller in the production lib/ tree. It is not called from AttendanceScreen or another screen/widget. Its comment describes it as fetching company scan-window configuration, but its implementation is currently an unused service API.
- Therefore no current screen, startup, filter, calculation, validation, or workflow depends on this method's return value. A 400 from this method cannot be the direct cause of current screen initialization failure.

**Response contract from the parser**

The service accepts either a bare array or an object containing a list at the first recognized key among data, windows, or items. It ignores non-object list entries.

Example forms accepted by source:

~~~json
[
  {
    "code": "morning_in",
    "label": "Morning In",
    "startTime": "08:00",
    "endTime": "09:00"
  }
]
~~~

or:

~~~json
{
  "data": [
    {
      "window_code": "morning_in",
      "name": "Morning In",
      "start_time": "08:00",
      "end_time": "09:00"
    }
  ]
}
~~~

These are parser-shape examples, not backend responses observed in v7.

AttendanceWindowConfig in attendance_service.dart:32-59 is the only Dart model. It has four non-null String properties:

- code: reads code, windowCode, or window_code; defaults to empty string.
- label: reads label or name, then falls back to code; defaults to empty string.
- startTime: reads startTime or start_time; defaults to empty string.
- endTime: reads endTime or end_time; defaults to empty string.

Values are converted with toString().trim(). No format validation is performed; malformed or missing times become empty strings. There are no nullable model fields and no nested object requirements.

**Errors, empty data, and overlap**

- Non-2xx status, timeout, transport failure, malformed JSON, or other caught exception returns an empty list. A valid empty list also returns an empty list. Callers therefore could not distinguish “no configured windows” from this 400 if they used this method.
- The route's purpose is full window metadata (display name and start/end strings). Current attendance UI instead has a local _windowDisplayInfo map in lib/screens/attendance_screen.dart:51-64 with fixed codes and labels/kinds/icons.
- The active-window code and work date come from the used GET /app-attendance/status response (AttendanceScreen calls getAttendanceStatus() at lines 219, 460, 716, 923; service method at attendance_service.dart:837-842). The UI gets completed codes from /app-attendance/my-scans in _fetchCompletedWindowCodes() (attendance_screen.dart:661-673) and matches workDate/windowCode. These sources provide current status and completion state, but no complete set of configured window start/end times or remote labels. Source does not establish them as a full replacement contract for this unused method.
- The history screen has a comment about /attendance-windows at lib/screens/history_screen.dart:188-199, but it states that endpoint requires elevated device_scans.read; this is not a call to /attendance/windows and is not an accessible substitute used by the current flow.

**v7 connection**

V7 recorded HTTP 400 Invalid id format for both authenticated roles. Source review established the backend's /attendance controller does not declare a windows route; this service method is currently unused, so that mismatch is real at service-contract level but not a currently exercised UI dependency.

### 1.2 GET /attendance/today

**Call path and current use**

- AttendanceService.fetchTodayAttendance() is in lib/services/attendance_service.dart:879-905. It calls _attendanceRecordsBaseUrl + /today with no query parameters and the same bearer/JSON headers described above.
- A search of production lib/ shows no caller for this method. No model, screen, widget, startup sequence, or calculation consumes its return value today.

**Response contract from the parser**

There is no Dart model and no field-level schema. The method returns Map<String, dynamic>?:

- It accepts a top-level JSON object.
- If top-level data is itself an object, it returns that inner object; otherwise it returns the original top-level object.
- It does not require or read any named fields from the returned map.
- A top-level array, scalar, null, or malformed JSON produces null (or is caught and converted to null).

Illustrative accepted shapes:

~~~json
{"data": {}}
~~~

~~~json
{}
~~~

The placeholder text above is explanatory and is not a literal field contract. Source cannot establish exact summary fields or types because no caller/model specifies them.

**Errors, empty data, and overlap**

- Non-2xx status, timeout, transport/JSON exceptions, or a non-object success payload returns null. A successful empty JSON object returns an empty map.
- Current AttendanceScreen renders “Today’s Activity” using the used /app-attendance/status map and, for Technicians, dashboard todaySessions (attendance_screen.dart:2654-2770). It reads currentWorkDate, latestEvent, counted, notCountedReason, flag, lateMinutes, earlyLeaveMinutes, and scannedAt.
- The screen checks latestEvent.workDate == currentWorkDate; if there is no matching event it renders the no-attendance message or the Technician's today-session list. /app-attendance/status is an overlapping current-status source but does not establish a distinct /attendance/today summary contract.
- Attendance history in lib/screens/history_screen.dart separately calls getAttendanceHistory() and getMyScans(); that is historical data, not a call to fetchTodayAttendance().

**v7 connection**

V7 recorded 400 Invalid id format for both roles. The method currently has no screen dependency; the failure is not a live explanation for current screen rendering based on source call graphs.

## 2. Technician shortcut routes

### 2.1 GET /technician/my-jobs

**Call path and dependent UI**

- TechnicianService.getMyJobs() is defined at lib/services/technician_service.dart:2078-2124; the direct GET is at :2103-2105.
- AttendanceScreen._loadInitial() calls it for Technician accounts during first attendance-screen load (lib/screens/attendance_screen.dart:443-524). It is also called by Technician polling/refresh at :283-329. The request is not just background data: AttendanceScreen uses the result to choose check-in/job actions.
- TechnicianJobActionZone in lib/widgets/technician_attendance_section.dart:57 onward consumes jobs and session state. The job selector opens TechnicianJobsScreen at :825-830; list/detail UI is in lib/screens/technician_jobs_screen.dart.
- AttendanceScreen also uses the dashboard to sync active-session notifications, detect unassigned/pending-report sessions, validate selected job, and display today sessions (attendance_screen.dart:283-329, :443-558, :2278-2305, :2690-2768).

**Direct response contract**

The direct 2xx path decodes only a JSON object (_decodeJson, technician_service.dart:660-668) and feeds it to TechnicianDashboardData.fromJson() (:302-356). Expected structural shape:

~~~json
{
  "workDate": "YYYY-MM-DD",
  "jobs": [
    {
      "id": "string",
      "jobCode": "string",
      "title": "string",
      "status": "string",
      "jobSource": "work_order",
      "isMine": true,
      "reportSubmitted": false
    }
  ],
  "todaySessions": [],
  "activeSession": null,
  "breakSession": null,
  "pendingReportSession": null,
  "completedWindows": [],
  "nextWindowCode": "string"
}
~~~

This is a model-derived example, not a recorded server body. Optional session/job fields are omitted from this abbreviated example.

**Models, fields, and UI consumption**

TechnicianDashboardData in technician_service.dart:276-356 fields and parser behavior:

- workDate: stringified, defaults to empty string.
- jobs: list of map objects parsed as TechnicianJob; wrong/missing type becomes empty list.
- todaySessions: list of map objects parsed as TechnicianWorkSession; wrong/missing type becomes empty list.
- activeSession, breakSession, pendingReportSession: object maps parsed as sessions; absent/non-map becomes null.
- completedWindows: list converted to strings; absent/wrong type becomes empty set.
- nextWindowCode: nullable string.
- The model declares unassignedSession, but fromJson() does not read it or pass it to the constructor. The fallback constructs unassignedSession directly, so this field cannot be populated by the direct JSON parser as written.

TechnicianJob in technician_service.dart:29-163 parsed data:

- String-coerced with defaults: id (empty), jobCode (JOB), title/description (empty), status (open), priority (medium), jobSource (work_order).
- Nullable string-coerced metadata: projectId, projectName, vesselName, location, assignedToName, scheduleStart, scheduleEnd, lastCheckoutStatus, vesselType, vesselRegistration, vesselModel, assetName, assetModel, assetSerial, assetCategory.
- isMine: boolean; missing/null defaults true, but only literal true is true when present.
- reportSubmitted: boolean; only literal true.
- No nested models are required by this parser.

UI use is verified in source: job ID/source are passed to technician check-in (attendance_screen.dart:1584-1585); code/title/description, vessel/project, schedule, location, priority and crew are displayed in the action/job picker and detail screens (technician_attendance_section.dart:1086-1159; technician_jobs_screen.dart:703-1167, :1343-1563). Vessel/equipment metadata is displayed in detail rows (technician_jobs_screen.dart:1967-2028). Status, isMine, reportSubmitted, and lastCheckoutStatus determine filtering, selectability and status badges (TechnicianJob getters at technician_service.dart:82-107; UI at technician_jobs_screen.dart:705-908).

TechnicianWorkSession in technician_service.dart:165-274 fields used in dashboard:

- String fields id, jobId, jobCode, jobTitle, status, checkInAt; jobSource defaults to work_order.
- Optional strings vesselName, checkOutAt, jobStatusAtCheckout, currentSegmentType, notes.
- Optional durationMinutes accepts number or numeric string.
- Optional GPS coordinates accept numeric JSON values; other types become null.
- reportSubmitted is true only for literal true.
- Derived UI logic treats status active with no checkout as active and currentSegmentType break as on break. Job code/title are shown in Today Sessions; ids drive session actions, and timestamps drive today/session/report-deadline handling.

**Fallback and errors**

- A 404 from GET /technician/my-jobs sets the base URL's fallback flag and calls _getMyJobsFromNestApi() (technician_service.dart:2103-2113). Once set, subsequent calls for that base URL go directly to fallback (:2090-2100).
- A non-404 non-2xx response throws TechnicianApiException; screen load captures an error and Technician job zone shows retry/error rather than claiming no jobs.
- The fallback builds jobs from multiple resources and joins assignments, work orders, reports, sessions, schedule data, attendance status, and project/vessel/asset maps. It tracks whether a job is assigned to the current user and whether a report was submitted before exposing selectable jobs.
- Full fallback call inventory and scope are detailed in §3 below.

### 2.2 GET /technician/history

**Call path and dependent UI**

- TechnicianService.getHistory() is defined at lib/services/technician_service.dart:2626-2662; direct GET is at :2632-2636.
- It is called by _TechnicianHistoryScreenState._load() (lib/screens/technician_history_screen.dart:59-78) on screen initialization and refresh/retry.
- The screen is reachable from Settings (lib/screens/settings_screen.dart:464) and the app quick drawer (lib/widgets/app_quick_drawer.dart:207). Source describes it as past Technician sessions/reports accessible to Technician/Admin.
- On success the screen stores res.isAdmin and res.items; on failure it stores a friendly error (technician_history_screen.dart:59-78).

**Direct response contract**

getHistory() requires a JSON object with items as a list and isAdmin == true only for literal boolean true (technician_service.dart:2643-2658). Wrong/missing items type silently becomes an empty list.

~~~json
{
  "isAdmin": false,
  "items": [
    {
      "sessionId": "string",
      "technicianName": "string",
      "isMine": true,
      "jobCode": "string",
      "jobTitle": "string",
      "sessionStatus": "string",
      "checkInAt": "ISO-compatible date-time string",
      "checkOutAt": null,
      "durationMinutes": 0,
      "hasGps": false,
      "reportId": null,
      "photoCount": 0
    }
  ]
}
~~~

This is a parser example only, not a claimed backend response.

TechnicianHistoryItem in technician_service.dart:358-434 has required model properties sessionId, technicianName, isMine, jobCode, jobTitle, sessionStatus, and checkInAt. Its JSON parser supplies defaults: empty sessionId/checkInAt, Technician name, JOB code, empty title, completed status, and false isMine. Optional/null fields include checkOutAt, jobStatusAtCheckout, reportId, reportNumber, workType, workDescription, findings, recommendations, reportStatus, durationMinutes and hoursWorked. Numeric duration/hours accept numbers or numeric strings; photoCount accepts a number and otherwise defaults to zero; hasGps is true only for literal true.

**Actual UI use**

- _filtered uses isMine for Admin-only only-mine filtering, checkout status for completed/in-progress filters, and searches job code/title, technician name, work description, and report number (technician_history_screen.dart:81-103).
- Cards display job code/title, completion status, duration, localized check-in/out time, Admin technician name, GPS flag, photo count, report number/type, description, findings and recommendations (technician_history_screen.dart:362-644). Null dates render as placeholders; ISO-compatible dates are parsed and converted to device local time.
- Thus items is the screen's main list; an empty/malformed items array looks like no history rather than a parser error. isAdmin controls extra Admin filter/display behavior.

**Fallback and errors**

- A 404 calls _getHistoryFromNestApi() (technician_service.dart:2638-2639). Other non-2xx statuses throw a TechnicianApiException.
- The fallback creates the same TechnicianHistoryResponse(isAdmin, items) model. It joins sessions to reports through workSessionId/session ID aliases, then joins work orders or scheduled jobs by IDs. It filters non-Admin fallback items to identifiers matching saved current-user identifiers. For missing job targets it makes individual GETs to the corresponding work-order or scheduling detail route to detect deleted targets.
- Fallback route inventory and safety notes appear below.

## 3. Technician fallback API dependencies

### Jobs/dashboard fallback

_getMyJobsFromNestApi() (technician_service.dart:987-1020) calls or schedules:

1. GET /work-orders — paginated (limit=200; subsequent page only when needed), first-page errors are fatal. Backend visibility for a non-elevated Technician is assigned-work-order scope.
2. GET /work-assignments — _tryGetAssignments() paginates with limit=200; the app sends no teamMemberId filter.
3. GET /work-sessions — paginated; backend source defaults a non-elevated Technician without scope query to own sessions.
4. GET /technician-reports — unpaged list extraction.
5. GET /app-attendance/status — used for currentWorkDate/currentWindowCode; failures are caught and replaced by an empty map.
6. GET /projects, /vessels, /assets, /team-members — _getReferenceData() fetches all four as unfiltered paginated lists and caches them (technician_service.dart:493-530).
7. GET /work-sessions/active — app calls this as a paginated list with no userId. Backend source requires userId and returns an object shaped as {activeSession: session-or-null} when called correctly. The app list extractor does not recognize activeSession as a list envelope. This subrequest cannot provide the expected active-session list under the backend contract; errors are suppressed by _safeGetList().
8. GET /work-orders/scheduling — unfiltered paginated list of scheduled jobs.

### History fallback

_getHistoryFromNestApi() (technician_service.dart:2664-2680) fetches:

- GET /work-sessions (paginated)
- GET /technician-reports (unpaged)
- GET /work-orders (paginated)
- GET /projects, /vessels, /assets, /team-members through the same unfiltered reference loader
- GET /work-orders/scheduling (paginated)
- Additional GET /work-orders/:id or /work-orders/scheduling/:id for distinct session job targets missing from list results, to identify deleted targets.

It does not call /work-assignments or /work-sessions/active in the history fallback.

### List parsing, errors, and scope

- _getPaginatedList() (technician_service.dart:863-937) requests limit=200 and up to five pages. It accepts bare arrays and selected wrappers including data, items, workOrders/work_orders, workAssignments/work_assignments, workSessions/work_sessions, sessions, reports, technicianReports, rows and results, including selected nested wrappers. It stops using totalPages/total_pages, meta/pagination total-pages, hasNextPage, or a short page. The v7 responses safely checked for collection fallback resources were bare arrays without pagination metadata.
- _safeGetList() returns empty on most non-401 errors; 401 propagates. _tryGetAssignments() returns null on non-401 failure but propagates 401. _getReports() returns empty for non-401 errors and accepts selected list wrappers. These fallback helpers can convert access/route errors into empty UI state.
- V7 already verified safe Technician-scoped results: /work-orders returned an empty array; /work-sessions returned one own session; /technician-reports returned one own report. The shortcut routes both returned 404. No API calls were made as part of this v8 source-only report.
- V7 also established the Technician token has work_assignments.read and team_members.read. Backend WorkAssignmentController requires a self teamMemberId for callers without the permission, but allows the unfiltered result when that permission is present; TeamMemberController.findAll() returns the full list to a caller with team_members.read. Since the app fallback requests both routes without a self filter, completing the fallback can download other employees' assignments and roster data before its local matching/filtering. The v7 audit intentionally did not call those routes. This is a source-and-permission-confirmed scope risk; no broad payload was retrieved.
- GET /work-orders/scheduling is also unfiltered and may include schedules for other technicians. It was not live-tested in v7 due scope. Projects/vessels/assets are reference lists and were read in v7; team members were not.
- Admin fallback scope is broader: Admin permissions allow all jobs/sessions/reports. It must not be used as a substitute for the Technician shortcut when the requirement is only the Admin's own records.

## 4. Route-by-route dependency status

| Route | Active caller? | Main dependent UI | Source-confirmed role in UI |
|---|---|---|---|
| GET /attendance/windows | No production caller found | None | Unused configuration helper; not part of current screen load. |
| GET /attendance/today | No production caller found | None | Unused generic summary helper; not part of current screen load. |
| GET /technician/my-jobs | Yes, for Technician | AttendanceScreen, TechnicianAttendanceSection, TechnicianJobsScreen/detail, Today Sessions, check-in/out/report actions | Dashboard jobs, sessions and action state; 404 invokes resource fallback. |
| GET /technician/history | Yes, when history screen opens | TechnicianHistoryScreen via Settings and quick drawer | History cards, filters/search and report detail; 404 invokes history fallback. |

## Source-confirmed facts versus unverified assumptions

**Source-confirmed:** request URIs/headers, no query parameters for the attendance helper methods, parser shapes/defaults, no current call sites for those methods, active consumers of technician routes, 404 fallback branches, fallback route list, UI fields, and backend source/permission scope described above.

**Carried forward from v7 live audit:** both attendance paths returned 400 Invalid id format for both roles; Technician shortcuts returned 404; safe Technician work-orders/work-sessions/report reads returned the structures summarized above; role permissions and backend controller scopes underpin the fallback-safety finding.

**Not claimed:** no API requests or tests were performed for v8. No actual GET /attendance/windows or /attendance/today response body is used by a screen. The exact intended fields for /attendance/today cannot be recovered from Flutter because there is no model, parser field access, or caller defining them. No full technician fallback response was obtained or reconstructed in this report.

## Summary

The attendance-window and today-summary service helpers have parser contracts but no current UI consumers. Current attendance UI instead uses /app-attendance/status, per-day /app-attendance/my-scans, and Technician dashboard sessions; window labels are local constants. The two 400 routes are therefore stale/unused calls rather than active screen dependencies.

The Technician shortcut 404s do affect active flows. Dashboard and history invoke multi-route fallbacks that assemble jobs/history from work orders, assignments, sessions, reports, schedules, reference records, and current attendance status. Safe fallback components are documented, but the full flow is not safe to execute under own-record-only restrictions: unfiltered assignments and team-member reads are permitted to the Technician role and may contain other employees' data. The active-session list fallback is also incompatible with the backend's userId-required object response. This section is source analysis only; no source, backend, configuration, API, or business data was changed.


# v9 — Full Flutter–Backend API Contract, Identity, and Route Reuse Audit

**Task:** `full_flutter_backend_api_contract_audit_v9`  
**Date/time:** 2026-12-01 18:01:51 ICT (Asia/Bangkok, UTC+7)  
**Flutter:** `cirrus-ems-app`; **Backend:** `ems-backend`; **API prefix:** `/api/v1/ems`

## 1. Executive summary

This is a source audit, not a new live API test. I traced production Dart request construction and callsites, scanned NestJS controllers across the backend, and followed relevant handlers into services/entities and authorization predicates. No source/API/database changes or new live requests were made. Live observations below are carried forward from v7 only.

- The two attendance 400s are not active Flutter requirements. `fetchAttendanceWindows()` and `fetchTodayAttendance()` are unused helpers with no production callsite. Backend has no static routes; only `GET /attendance` and `GET /attendance/:id` exist. Prior v7 obtained 400 `Invalid id format`; no route should be added without a real UI requirement.
- Technician shortcuts `/technician/my-jobs` and `/technician/history` are called but absent. Existing resource APIs are already used as fallbacks, so a missing same-name route does not establish a need for a new endpoint. Fallback scope and active-session parsing need correction.
- Technician fallback fetches unfiltered `/work-assignments`, `/team-members`, `/work-orders/scheduling`, then locally filters. Backend permits broad results according to the relevant permission and scheduled-job list has no user predicate. This is a source-confirmed data-minimization risk; no broad private collections were fetched and no live leak is claimed.
- Current backend schema uses one person ID: TeamMember facade `id`, `core.users.id`, JWT `sub`, and the work-assignment/team-member API alias all refer to the same UUID. Work sessions expose `userId`; technician reports, attendance, compensation, and leave use person foreign keys. `employeeCode` is a separate human-facing value and not an ID.
- Active PayrollManagement methods call `/payroll/employees...` paths absent from the backend route inventory. Existing `/payroll`, `/compensation`, `/payroll-components`, `/payroll-line-items` have distinct contracts; equivalence is not established. This is the only clear API-family gap if current employee pay-profile CRUD must remain.
- Leave `GET /leave?employeeId=...` filters by supplied ID but does not bind it to JWT identity; `leave.read` gates access. Leave create/review similarly forwards explicit IDs. Client-supplied identity is not proof of actor identity.

## 2. Scope and limits

Inspected all Flutter `lib/` Dart files for HTTP callsites, URL construction, methods and consumers; backend `apps/ems-api/src` controllers, global prefix, JWT guard/current-user decorator and API-relevant services/entities. `main.ts:27` registers `api/v1/ems`. A scan found 110 controller files and 407 method-route decorator lines. The entire backend route-family catalog is in §4; detailed per-handler authorization/query tracing focuses on APIs called by Flutter.

No new API requests were made. Prior v7 tests are not re-verified here. No source files, backend, database, or config were modified. “Confirmed source” means directly visible in current code; “v7 live” means historical report evidence; “Potential” means not runtime-verified.

## 3. Flutter API inventory

Most service clients attach `Authorization: Bearer` from secure token storage; exceptions are login/SSO and `/health`. URL defaults to `https://api.cirrusmarine.site/api/v1/ems` (`lib/services/auth_service.dart:186`) with platform/environment overrides (`:155-225`).

| Method / callers | Request contract | Identity, parser, use and classification |
|---|---|---|
| `AuthService.login` (`auth_service.dart:436-447`; LoginScreen) | POST `/auth/login`, `{username,password}` | Public; expects object with `accessToken`, `user`, `roles`, `permissions`; stores session. Active. |
| `fetchMe`, `checkSession`, account switch (`:479-520,820-850`) | GET `/auth/me` | Bearer (switch can override stored token); expects session/user object. Supplies identity. 401 clears token; 403/5xx/network/timeout retains token and reports connection issue. Active. |
| SSO restore (`:485-487,542-555`) | GET `/auth/sso` | No explicit bearer, cookie-based; expects login-style session and token. Active only on web restoration. |
| logout (`:564-584`) | POST `/auth/logout` | Bearer, empty JSON; clears local state even if network call fails. Active. |
| Attendance submit/retry (`attendance_service.dart:716-783`) | POST `/app-attendance/events`; `clientRequestId`, optional GPS numbers, selfieStorageKey, notes | Bearer; identity used for local queue key, no userId sent; expects JSON object/errorCode. Active check-in/out event with local idempotent retry. |
| attendance status (`:837-842`) | GET `/app-attendance/status` | Bearer, no identity query; object. Active attendance UI. |
| attendance windows (`:845-876`) | GET `/attendance/windows`, no query | Bearer; list or `{data/windows/items: list}`; errors return empty. **Unused helper, G.** |
| today attendance (`:879-905`) | GET `/attendance/today`, no query | Bearer; object or `{data:object}`, failures/non-object return null. **Unused helper, G.** |
| attendance history (`:930-950`, HistoryScreen) | GET `/attendance?employeeId=<user.id>&from=YYYY-MM-DD&to=YYYY-MM-DD` | Bearer; ID loaded via `/auth/me`; expects bare array. Active. Backend forces self ID for ordinary caller. |
| app scan history (`:962-976`; AttendanceScreen, HistoryScreen, EarningsTrialTab) | GET `/app-attendance/my-scans?from&to` | Bearer, no identity; bare array. Backend derives self from JWT. Active. |
| pending checkout resolve (`:1080-1152`) | POST `/app-attendance/pending-checkout/resolve`, `{clientRequestId,workDate}` | Bearer; authenticated ID scopes local idempotency state; JSON object with errorCode handling. Active write path; not run. |
| attendance/report photo upload (`:1185-1248`; attendance/report screens) | Multipart POST `/storage/uploads`; fields `category`, `employeeId=<user.id>`, attendance `uploadRequestId`; file `file` with bytes/name/MIME | Bearer, multipart boundary generated by package; expects `{storageKey:string}`. Active; backend validates ownership/permissions. |
| `TechnicianService.getMyJobs` (`technician_service.dart:2078-2124`; AttendanceScreen) | GET `/technician/my-jobs`, no query; direct parser expects dashboard object | Bearer; 404 activates fallback. Active, route absent. Fallback hits orders, assignments, sessions, reports, attendance status, projects, vessels, assets, team members, active session, scheduling. See §§5–7. |
| job detail (`:1708-1727`; TechnicianJobsScreen) | GET `/work-orders/:id` | Bearer; object, request errors return passed fallback job. Active; backend requires assigned work order or elevated permission. |
| Technician check-in (`:2172-2247`; AttendanceScreen) | POST `/app-attendance/events` with request ID/GPS/photo/notes, then POST `/work-sessions/check-in` with one `workOrderId` or `scheduledJobId`, `startNow:true`, GPS/photo/notes | Bearer, no userId; backend derives self. Session response object (unwraps `data`). Active two-step mutation; event may be recorded if session request subsequently fails. Not executed. |
| checkout (`:2252-2317`) | POST `/technician/check-out` with sessionId/windowCode/jobStatus/GPS/photo/notes | Bearer; expects object. 404 fallback uses `/work-sessions/:id/check-out` or `/break`, then possible PATCH `/:id`, confirm-job-status, attendance event. Primary route absent; fallback not run. |
| break/resume (`:2832-2882`) | POST `/work-sessions/:id/break` (notes) and `/:id/resume` | Bearer; object/ignored response. Active; matching backend routes. |
| end from break (`:2885-2920`) | POST `/technician/end-from-break` | Bearer; expects object; no explicit fallback. Active callsite, backend route absent. Existing close/confirm operations are candidates only; equivalence not established. |
| report submit (`:2460-2618`; TechnicianReportScreen) | First POST `/technician/reports` with `sessionId,workDescription,workType,findings,recommendations,photos:string[]`; on 404 POST `/technician-reports` with `workSessionId`, job target, `technicianId` from saved user, description/type, `photos:[{url}]`, status. GET `/technician-reports` verifies scheduled report by session+job+status. | Bearer; backend fallback response object/`data`; ordinary Technician identity is derived and session/target validated. Active write, not run. Shortcut absent; fallback route exists. |
| history (`:2626-2662`; TechnicianHistoryScreen) | GET `/technician/history`, expects `{items:list,isAdmin:bool}` | Bearer; 404 fallback reads sessions/reports/orders/scheduling and references, then detail routes for missing targets. Active route absent. |
| `getMyPayrollConfig` (`payroll_service.dart:241-319`; EarningsTrialTab) | GET `/auth/me`, then GET `/compensation/current?employeeId=<user.id>` | Bearer; expects `{current:object|null}` and checks response employeeId equals user.id. Active base-salary estimate. |
| `getMyEmploymentDetails` (`:249-278`; EarningsTrialTab) | GET `/auth/me`, then GET `/team-members/:user.id` | Bearer; expects object with matching id; reads department/employmentType/startDate. Active. Current backend ID mapping supports this. |
| payroll employee list (`:322-334`; PayrollManagementScreen) | GET `/payroll/employees`; expects `{employees:list}` | Active role-specific management; route absent. |
| update employee rate (`:338-353`) | PATCH `/payroll/employees/:employeeId/rate`; optional numeric hourlyRate/salary | Bearer, expects 2xx; active UI operation, route absent. Not run. |
| employee adjustment create (`:356-380`) | POST `/payroll/employees/:employeeId/items`; code/name/componentType/calcMode/amount, optional maxCap/notes | Bearer, expects item object; active UI operation, route absent. Not run. |
| adjustment update/delete (`:383-418`) | PATCH `/payroll/items/:itemId` with partial fields; DELETE same path | Bearer; expects object/2xx; active UI operations, routes absent. |
| leave list (`leave_service.dart:242-278`; LeaveTrialTab/approval) | GET `/leave`; self mode adds `employeeId=<user.id>`, reviewer mode no filter | Bearer; bare array; local self filter and newest-first sort. Active. Server does not bind employeeId to JWT. |
| leave create (`:283-334`) | POST `/leave`; employeeId/createdBy user.id, type, YYYY-MM-DD dates, days, reason | Bearer; unwraps `data` or object; active write, not run. |
| leave approve/reject (`:338-398`; LeaveApprovalScreen) | POST `/leave/:id/approve` with payrollTreatment/reviewedBy/reviewNote or `/reject` with reviewedBy/reviewNote | Bearer; 2xx treated success; permission-gated backend. Active write, not run. |
| connectivity (`device_check_screen.dart:139-178`) | GET `/health` | No bearer; status/body determine health result; active. |

Fallback `_getPaginatedList` sends limit 200 and up to five pages, accepting arrays/selected wrappers (`technician_service.dart:863-983`). Most non-401 collection errors are suppressed to empty lists. That can hide 403/404/malformed fallback data as empty UI. Controllers that ignore page/limit return full arrays; if such a list has >=200 rows, repeated-page accumulation is a potential, not runtime-confirmed.

## 4. Backend API inventory

### Route-surface scan

A source scan of `apps/ems-api/src` found 110 controller files and 408 HTTP method decorators. This catalog gives the registered controller prefixes and notable nested static routes; most CRUD families additionally expose `GET /`, `GET /:id`, `POST /`, `PATCH /:id`, `DELETE /:id`, with exceptions. It is a route index, not a statement that Flutter uses each endpoint or that permissions are uniform. `UUID_PARAM` constants resolve to `:id`.

- Auth/health: `/auth` (`login`, `sso`, `qt-handoff`, `qt-handoff/exchange`, `logout`, `me`, `users/:id`); `/health`.
- Attendance/scans: `/app-attendance` (`events`, `status`, `my-scans`, `pending-checkout/resolve`); `/attendance` (list/detail); `/attendance/clock` (list/status/detail/check-in/check-out); `/attendance-windows`; `/device-scans`; `/device-user-map`.
- HR/user: `/team-members`; `/user-access` (users, details, roles, photo, account conversions); `/user-access/invites`; `/departments`; `/companies`; `/working-schedules` (`current`); `/leave` (detail/approve/reject); `/leave/balances`; `/leave/ledger`; `/compensation` (`current`); `/payroll`; `/payroll-periods` (calculate/review/approve/pay); `/payroll-components`; `/payroll-line-items`; `/payroll-calculation-snapshots`; `/payroll-policy` (`current`).
- Field jobs: `/technician-reports`; `/work-assignments`; `/work-orders`; `/work-orders/scheduling`; `/work-sessions` (`active`, `pending-reports`, detail, check-in/check-out/start/break/resume/confirm-job-status/cancel, auto-close/run); `/work-progress-updates`; `/work-types`; `/projects`; `/projects/tasks`; `/projects/:projectId/work-orders`; `/vessels`; `/vessels/:vesselId/projects`; `/assets`.
- Inventory: `/inventory/brands`, `/inventory/dashboard`, `/inventory/item-categories`, `/inventory/item-lots`, `/inventory/items`, `/inventory/requisitions`, `/inventory/returns`, `/inventory/sales`, `/inventory/stock-adjustments`, `/inventory/stock-balances`, `/inventory/stock-ledger`, `/inventory/supplier-lookup`, `/inventory/units`, `/inventory/uploads`, `/stock-reservations`, `/job-parts` (warehouses/summary/request/issue/use/usages/usage-breakdown/return/cancel).
- Procurement: `/procurement/purchase-order-lines`, `/procurement/purchase-orders`, `/procurement/quote-request-lines`, `/procurement/quote-requests`, `/procurement/supplier-quote-lines`, `/procurement/supplier-quotes`, `/procurement/suppliers`.
- Sales: `/sales/quotations` (items/clients/revisions/status); `/sales/quotation-lines`; `/sales/invoices`; `/sales/invoice-lines`; `/sales/payments`; `/sales/recurring-templates`; `/sales/recurring-template-lines`; `/sales/reports` (`cost-profit`, `cost-profit/monthly`).
- Other business/admin: `/assets/tools`, `/assets/tools/checkouts`, `/assets/tools/maintenance`, `/crm/clients`, `/crm/contacts`, `/crm/interactions`, `/documents/contracts`, `/documents/shared-documents`, `/documents/templates`, `/expense-claims`, `/exchange-rate`, `/finance/accounts`, `/finance/budgets`, `/finance/journal-entries`, `/finance/petty-cash`, `/fleet`, `/fleet/logs`, `/hr-assistant`, `/kpi`, `/maintenance`, `/overview/activity-feed`, `/overview/calendar/upcoming`, `/overview/dashboard`, `/overview/notifications`, `/overview/reminders`, `/portal/access-tokens`, `/portal/feedback`, `/safety`, `/safety/quality-control`, `/settings/audit-logs`, `/settings/modules`, `/settings/notification-preferences`, `/settings/organization`, `/settings/permissions`, `/settings/roles` (permissions), `/settings/workflow-rules`, `/time-tracking`, `/training`, `/training/certifications`, `/workflow-automator`.

### Detailed request path for Flutter-relevant handlers

| Routes | Controller → service/query → response | Guards and data scope |
|---|---|---|
| `/auth/login`, `/sso`, `/me`, `/logout` | `AuthController` → `AuthService`; JWT subject is core.users.id; response composes account/profile/employeeCode/permissions. | Login public with credentials; SSO cookie; `/me` JWT + CurrentUser; logout invalidates identified sessions. |
| `/attendance` | `AttendanceRecordController.findAll` → query validation → service `findAll(employeeId,{from,to,page,limit})`; bare list unless pagination opted in. | JWT + attendance.read/Technician. `attendance.update` may request any/all; otherwise client employeeId is ignored and user.id forced. Detail checks row ownership. |
| `/attendance/windows`, `/today` | No static handlers; only root and `:id`. v7 live request got invalid ID 400. | Static calls missing; not an active Flutter flow. |
| `/app-attendance/events`, `/status`, `/my-scans`, `/pending-checkout/resolve` | `AppAttendanceController` → app-attendance service; scans/status use authenticated identity and date filters. | JWT; status/scans self-scoped; writes identify caller server-side. |
| `/storage/uploads`, `/storage/files/*` | `StorageController` → storage/upload reservation and authorization services. Upload returns `{storageKey}`. | JWT; employeeId checked against caller except explicit category-specific delegation grants; download authorization checks source record/key. |
| `/work-orders`, `/:id` | `WorkOrderController` → `WorkOrderService`; ordinary list uses assignment IDs; detail checks assignment. | JWT + work_orders.read/Technician; work_orders.update sees all. Identity translated through TeamMemberService before assignment query. |
| `/work-assignments`, `/:id` | Controller → `WorkAssignmentService` TypeORM query predicates include teamMemberId/project/work target. | JWT. Without work_assignments.read requires exact own teamMemberId; elevated permission can see unfiltered list. |
| `/work-sessions`, `/active`, `/pending-reports`, `/:id` | `WorkSessionController` → service, returned entity has derived currentSegmentType; active wraps `{activeSession}`. | JWT + work_orders.read/Technician; default list is own userId; assigned Work Order permits shared operational session visibility; update permission broad. Active requires `userId` and self-check unless elevated. |
| session check-in/check-out/break/resume/confirm | Controller → WorkSessionService; entity uses workOrderId/scheduledJobId; check-in defaults userId to authenticated caller. | JWT; self ownership or work_orders.update override. Target must satisfy exactly-one-work-target validation; report later validates same session/target, closed state and confirmed job status. |
| `/work-orders/scheduling`, `/:id` | `ScheduledJobController` → `ScheduledJobService.findAll/findOne`; list has no filters and returns all ordered by createdAt. | JWT + work_orders.read; no assignee/user query predicate. Detail supports one scheduledJobId. |
| `/technician-reports`, `/:id` | `TechnicianReportController` → query by technicianId → `operations.technician_reports`; entity links technician, target and workSession IDs. | JWT; report read/create permission or Technician. Ordinary list resolves current user then returns own; technician_reports.update sees all. Create derives technician identity and validates session owner, matching workOrderId/scheduledJobId, checkout and confirmation. |
| `/projects`, `/vessels`, `/assets` | Controllers → respective service `findAll`. | Projects/assets have read permission; vessels JWT only. Lists are catalogs, not person-scoped. |
| `/team-members`, `/:id` | Controller → TeamMemberService, which composes core.users with account/profile/employees/departments. | JWT + team_members.read; list unfiltered. Detail accepts user ID; there is no self-only branch. |
| `/compensation/current`, list/detail | Controller → CompensationService effective-date lookup. `/current` returns `{current: Compensation|null}`. | Current: JWT; same employeeId as user.id allowed, otherwise payroll.read. List/detail need payroll.read. Effective date defaults to Bangkok date. |
| `/leave`, detail/approve/reject | Controller → LeaveRequestService; list applies employeeId/status query predicate; returns array. | JWT + leave.read/create/approve as appropriate. No comparison of supplied employeeId to JWT in list; create/reviewer actor fields forwarded from DTO. |
| `/payroll`, configuration routes | PayrollRecordController lists payroll records with optional employeeId/payrollPeriodId/status. Separate compensation/components/line-items controllers exist. | payroll.read etc.; list is permission-based, no self override. No `/payroll/employees` endpoint exists. |
| `/health` | HealthController | Public status only. |

Pagination caveat: Flutter sends `limit=200&page=N` for several fallback lists. Controllers/services above for WorkOrders, assignments, TeamMembers and scheduled jobs return full arrays and do not consume those query values. `/attendance` is an opt-in paginated endpoint with validation. The client page loop therefore does not establish server pagination for other arrays.

## 5. Flutter-to-backend route matching matrix

Classification meanings: A exact match; B reusable alternative; C existing route needs Flutter change; D existing backend handler needs adjustment; E combine existing routes; F new implementation may be justified; G unused Flutter endpoint.

| Flutter endpoint / feature | Class | Existing route and recommendation |
|---|---|---|
| `GET /attendance/windows` | **G** | No callsite and no static route. Attendance UI uses local windows/status. No API addition justified. |
| `GET /attendance/today` | **G** | No callsite or model consumer. `/attendance?employeeId&from&to` and app status exist but have different confirmed contracts; no summary-equivalence evidence. No route addition justified. |
| `GET /attendance` | **A** | Exact list/date filter and array contract; ordinary users are server-forced to own user.id. Keep. |
| `/app-attendance/status`, `/my-scans`, event, resolve | **A** | Existing matching self-scope APIs; GET scans rely on JWT identity and date range. Keep; no userId query needed. |
| `/storage/uploads`, `/storage/files/*` | **A** | Existing multipart upload and key/download routes with source-level auth checks. Keep. |
| `GET /technician/my-jobs` | **E** | Missing shortcut, but fallback combines existing self/assignment-scoped work-orders, sessions, technician-reports, status and reference data. Use `/work-assignments?teamMemberId=<user.id>`; use narrow TeamMember detail if needed; derive scheduled job IDs from own assignments and fetch those details. Avoid broad roster/schedule collections. No shortcut route justified yet. |
| `GET /technician/history` | **E** | Missing shortcut; existing self-scoped sessions/reports and assigned work orders contain history joins. Join report↔session via workSessionId and session↔job via UUID foreign key. Only fetch scheduled-job details for known IDs. No new endpoint presently justified. |
| `GET /work-sessions/active` | **C** | Exact route exists but requires `?userId=<self>` and returns `{activeSession: object|null}`. Flutter fallback sends none and parses list. Add query and parse wrapper, or derive from self-scoped `/work-sessions`. |
| `GET /work-assignments` fallback | **C** | Existing query `teamMemberId`; ordinary user must supply own value or receives 403. Add `?teamMemberId=<auth user.id>`; current schema maps that field to `user_id`. |
| `GET /team-members` fallback | **C** | List is unfiltered and permission-gated; detail `/team-members/:id` addresses current core.users ID. Use own detail only if needed; do not fetch roster to locate self. |
| `GET /work-orders/scheduling` fallback | **D/E** | Existing list is unfiltered for work_orders.read. Use own scheduledJobId values from filtered assignments and GET `/work-orders/scheduling/:id`. If detail responses miss a required field, add a filter to this existing handler rather than a new shortcut route. |
| `POST /technician/check-out` | **B** | No shortcut route; existing POST `/work-sessions/:id/check-out`, `/break`, and `/confirm-job-status` support session lifecycle; Flutter already has 404 fallback. Match request fields to DTO; window/photo semantics belong to separate routes. Verify transitions before relying on equivalent workflow. |
| `POST /technician/end-from-break` | **B, semantic confirmation needed** | No same-name route. Existing session checkout and confirm-job-status are candidate constituent operations but method has no fallback. Establish intended transition from UI/backend DTOs before choosing; no route yet justified. |
| `POST/GET /technician/reports` | **B** | No `/technician/reports`; exact `/technician-reports` family exists and app already falls back. Align create field names (`workSessionId`, target IDs, photos DTO) and use backend-derived technician identity. Existing report route validates session/target/checkout/status. |
| `/compensation/current?employeeId=` | **A** | Exact contract, explicit self check by auth user.id, effective-date lookup, `{current:null|object}`. Null is valid when no effective record exists. |
| `/team-members/:user.id` employment details | **A** | TeamMember facade maps core.users; ID matches auth user.id. Existing permission still applies. |
| `/payroll/employees...` | **F conditional** | No route family in current controller inventory. `/payroll` is payroll-run records; `/compensation` effective-dated pay rows; `/payroll-components` definitions; `/payroll-line-items` payroll record lines. None is source-proven equivalent to UI's employee pay profile plus per-employee rate/items CRUD. First decide if UI can map to existing entities; if behavior is retained and no mapping exists, narrowly specified backend implementation is justified. |
| `/leave` list/create/approve/reject | **D for identity enforcement** | Existing routes and array/record contracts. List filters explicit employeeId but does not compare it to JWT. Create/review DTO IDs are forwarded. For self-service, derive requester/reviewer actor from JWT; preserve reviewer-wide access behind existing permission. No new route needed. |
| `/health` | **A** | Exact public health route. |

No endpoint is classified F just because its same-named shortcut is missing. The only conditional F is the active payroll management contract; this audit does not implement it.

## 6. Authentication and identity audit

### Identity chain and mappings

`JwtAuthGuard` (`apps/ems-api/src/modules/auth/guards/jwt-auth.guard.ts`) requires Bearer, verifies signature/expiry, rejects typed QT handoff credentials, loads the user from `core.users` by token `sub`, checks active account and session revocation, then attaches `request.user`. `@CurrentUser()` (`.../auth/decorators/current-user.decorator.ts`) returns that request object. AuthService signs `{sub:user.id}` and composes `/auth/me` user, roles and permissions (`auth.service.ts:231-268,315-328`). Flutter `AuthService.getCurrentUserId()` calls `/auth/me` and returns `result.user.id` (`lib/services/auth_service.dart:999-1007`).

| Field | Current source meaning |
|---|---|
| `user.id` | Canonical `core.users.id`, also JWT sub. |
| `teamMember.id` | TeamMember TypeORM facade maps `core.users` (`team-member.entity.ts`); same UUID. `TeamMemberService.findByUserId()` delegates to `findOne(userId)` (`team-members.service.ts:131-132`). |
| `workAssignment.teamMemberId` | API/TS alias for `hr.work_assignments.user_id` (`work-assignment.entity.ts:13-15`); same canonical person UUID despite historical property name. |
| `workSession.userId` | `hr.work_sessions.user_id`; direct owner comparison against JWT user.id. |
| `technicianReport.technicianId` | `operations.technician_reports.technician_id`; controller resolves current TeamMember facade whose id is the same core user ID. |
| `employeeId` on attendance/compensation/leave | Person foreign-key column; app currently supplies core user ID where it sends one. Endpoint authorization differs by module. |
| `employeeCode` | Composed from `core.employees.employee_code`; may serialize as number/string. Human-facing code, not UUID identity. |

Current source has no separate hr.team_members UUID to translate. Historical name `teamMemberId` is a wire alias, not evidence of a distinct key. Earlier v7/v8 wording about separate TeamMember identity is superseded by current entity definitions; prior report content remains untouched.

### Data-scope classification per authenticated data family

1. **Authenticated self-scope:** `/auth/me`; `/app-attendance/status`, `/my-scans`, attendance event/resolve; ordinary `/attendance`; default `/work-sessions`; ordinary `/technician-reports`. The exact handler behaviors are in §4.
2. **Explicit identity with authorization validation:** `/work-assignments` (requires exact own TeamMember/user ID absent permission); `/work-sessions/active` (userId required and self-checked unless elevated); `/compensation/current` (employeeId must equal auth user or caller must hold payroll.read); `/storage/uploads` (employee target checked, delegated categories use existing relevant permission).
3. **Permission-based broad access:** `/team-members` list; `/work-orders/scheduling` list; elevated work orders/sessions/reports/attendance; `/payroll` and `/leave` where required read permissions grant list access. Catalog lists are also broad within their module permissions.
4. **Client-side filtering after fetch:** Technician fallback locally matches IDs/names after unfiltered assignment/team-member/scheduling requests. This does not constrain server data returned.
5. **Missing/untrusted actor identity binding:** Leave GET accepts any employeeId filter under leave.read without ownership check; leave create/reviewer IDs are passed through DTO. App sends its current ID, but that only describes its request, not a backend security boundary.

No v9 collection downloads were made. Scope risks are controller/query facts, not claims that particular private records were returned. Role-specific permission checks may further limit which accounts can access a list; no v9 live permissions were tested.

## 7. Data scope and privacy review

### Confirmed source behavior

- Technician jobs/history fallback requests `/work-assignments`, `/team-members`, `/work-orders/scheduling` without identity filters, then locally derives `isMine`/joins. `TeamMemberController.findAll()` is an unfiltered list under team_members.read; `WorkAssignmentController` is unfiltered when caller has work_assignments.read; `ScheduledJobController.findAll()` has no filters and service returns all. The v7 report previously observed the Technician permissions `team_members.read` and `work_assignments.read`; no broad responses were downloaded. This is a confirmed request-scope/data-minimization risk, not a confirmed leak.
- Existing scoped alternatives are available: `/work-assignments?teamMemberId=<user.id>`; `/team-members/:user.id`; self-default `/work-sessions`; self-scoped `/technician-reports`; assigned-only `/work-orders`; scheduled-job detail by known ID. The assignment join may use the same UUID because current TeamMember facade and DB assignment `user_id` map to core.users.
- Work Session access is not strictly user-only in every case: a non-elevated technician requesting a Work Order they are assigned to may see all sessions for that job (controller explicitly describes this shared operational scope). Default list/no workOrderId is own. Do not claim this is self-only if fallback adds a workOrderId filter.
- The `/work-sessions/active` fallback mismatch is confirmed: app omits required userId and expects list; server requires it and wraps an object. `_safeGetList()` suppresses most non-401 failures, so it can appear as “no active session.”
- Several fallback arrays ignore Flutter's pagination query; repeated fetches are a potential issue at >=200 rows, not verified data volume.
- Leave GET supports employeeId filter but applies no equality-to-current-user check. Leave create forwards employeeId/createdBy; approve/reject forwards reviewedBy. Permission gates exist, but payload IDs do not establish authenticated actor identity.
- Compensation `/current` has the strongest explicit self check: caller's own `user.id` allowed; another ID needs payroll.read. Attendance list forces own ID for non-elevated caller. Technician reports derive ordinary caller's technician ID. No issue from omitting userId where these handlers derive it from JWT.

### Unverified boundaries

No v9 request tested current production Admin/Technician permissions or returned record counts. No report claims a broad endpoint actually returned another person's row in this v9 review. Prior v7 limited live results are historical only. No privilege bypass or cross-account reads were attempted.

## 8. Existing route reuse recommendations

1. Attendance UI: keep `/app-attendance/status`, `/app-attendance/my-scans`, `/attendance?employeeId=<auth user.id>&from&to`. Treat `/attendance/windows` and `/today` as unused; do not add backend endpoints without a consumer and specified fields.
2. Technician jobs: compose using self-scoped `/work-orders`, `/work-sessions`, `/technician-reports`, `/app-attendance/status`; request assignments with `teamMemberId=<auth user.id>`; fetch only `/team-members/:user.id` if its metadata is needed; derive scheduled-job IDs from own assignments and request only those detail rows. Verify needed dashboard fields before considering any server aggregation route.
3. Technician history: join self-scoped sessions/reports and assigned orders via stable UUID foreign keys (`workSessionId`, `workOrderId`, `scheduledJobId`), not display names or employeeCode. Resolve only known scheduled IDs by detail route.
4. Active session: use `GET /work-sessions/active?userId=<auth user.id>` and parse `{activeSession}`, or derive from own `/work-sessions`. Existing route sufficient.
5. Checkout/end break: reuse existing session checkout/break/confirm routes and separate event/upload endpoints, after matching DTO and transition semantics. Keep validations. No new shortcut route justified by current evidence.
6. Reports: use existing `/technician-reports`; align field names and photo DTO to the backend Create DTO. Let backend resolve ordinary Technician identity; retain its session-owner, target-link, closed-session and confirmed-status checks.
7. Base salary: keep `/compensation/current?employeeId=<user.id>`. `{current:null}` means no applicable effective compensation row; do not substitute employeeCode or expect a bare object.
8. Leave: keep existing routes/contracts, but if employee self-ownership is intended, derive requester and actor IDs from JWT at the server. Preserve reviewer broad operations behind leave.approve/read permission.
9. Payroll management: first compare `EmployeePayrollProfile` / `PayrollAdjustmentItem` fields and UI actions with `Compensation`, `PayrollComponent`, `PayrollLineItem` DTOs, entities, periods and role requirements. Use existing endpoints if a real mapping exists; otherwise define narrowly scoped contract before implementing backend API.

## 9. Routes that actually justify new backend implementation

**Conditional payroll gap:** `/payroll/employees`, `/payroll/employees/:employeeId/rate`, `/payroll/employees/:employeeId/items`, `/payroll/items/:itemId` are absent from all scanned controller decorators. The active management screen reads employee payroll profiles and creates/edits/deletes per-employee pay adjustments. Existing `/payroll` is payroll-run records; `/compensation` is effective-dated compensation; `/payroll-components` is component catalog; `/payroll-line-items` is payroll record lines. Source does not prove equivalent ownership, effective dating, CRUD semantics, or response shapes. If the present management feature must remain and cannot be mapped to existing entities, a narrow new implementation may be warranted after DTO/permission design. Do not implement from endpoint names alone.

No new route is currently justified for attendance windows/today, Technician jobs/history, active session, checkout, end-break, reports, salary, leave, uploads, scans or health: either there is no active UI consumer, or existing routes can provide data after client request/parser correction.

## 10. Unused or obsolete Flutter methods

| Method/path | Status |
|---|---|
| `AttendanceService.fetchAttendanceWindows()` → GET `/attendance/windows` | Unused helper: no production callsite; local window labels/status support current attendance. |
| `AttendanceService.fetchTodayAttendance()` → GET `/attendance/today` | Unused helper: no caller or model/UI contract. |
| `TechnicianService.getMyJobs()` → GET `/technician/my-jobs` | Active caller, obsolete target; 404 fallback composes existing APIs. |
| `TechnicianService.getHistory()` → GET `/technician/history` | Active caller, obsolete target; 404 fallback composes existing APIs. |
| `/technician/check-out`, `/technician/reports`, `/technician/end-from-break` | Active shortcut URLs absent in backend. Checkout/report have fallback; end-from-break lacks explicit fallback. Not unused features. |
| `/payroll/employees...` | Active management feature but route family absent; do not classify as unused. |

## 11. Prioritized findings

| Priority | Finding | Evidence / impact |
|---|---|---|
| P1 | Technician fallback requests unfiltered assignments, team roster, schedule data and filters locally. | Confirmed code and broad-capable controller scope; v7 permission finding; possible unrelated-data fetch, not a verified leak. |
| P1 | Leave endpoints accept explicit employee/actor IDs without binding to JWT in shown controller/service path. | Confirmed source; assess intended employee-vs-reviewer authorization and enforce server actor identity for self-service. |
| P1 | Active payroll management paths are not registered by backend. | Confirmed source inventory and active screen consumers; functionality incompatible with current API. |
| P2 | Active-session fallback omits required userId and parses wrong shape. | Confirmed client/controller contract mismatch; errors may be swallowed as empty session. |
| P2 | Technician shortcut paths missing; fallback exists but contains unsafe/broken dependencies. | Confirmed route scan; earlier v7 live 404. Existing scoped composition is available. |
| P2 | `/technician/check-out` and `/technician/end-from-break` are absent; only checkout fallback exists. | Confirmed route mismatch; transition equivalence requires DTO/state review. |
| P2 | Fallback client paginates several list endpoints that source returns as unpaginated arrays. | Confirmed request/controller mismatch; duplicates depend on row count and remain potential. |
| P3 | Attendance `/windows` and `/today` fail, but are unused. | Source confirms no callsites/static routes; v7 live 400. Not current screen breakage. |
| P3 | Historical descriptions of separate TeamMember IDs do not match current source. | Current entity is core.users; assignment `teamMemberId` is an alias over `user_id`; employeeCode is still distinct. |
| P3 | Admin token acceptance varied in earlier live checks. | Carried-forward and unresolved; no v9 authentication attempt. |

## 12. Recommended next implementation plan

1. Make Technician fallback requests narrowly scoped: `teamMemberId=user.id`; detail lookup for own TeamMember; scheduled-job detail only for IDs found in own assignments. Avoid full roster/schedule downloads.
2. Fix active-session fallback query and object parser, or use self-default `/work-sessions`.
3. Keep current jobs/history resource composition while removing unfiltered inputs; add shortcut routes only if the composed existing contracts cannot supply actual UI-required fields.
4. Align checkout, end-break and report flows to existing session/report DTOs and transition rules without weakening checkout/confirmation/report validation.
5. Review Leave requester/reviewer IDs and derive actors from authenticated request for self-service; retain permission-based HR/reviewer scope.
6. Compare Payroll management models and CRUD semantics to existing compensation/components/line items; decide existing-route adaptation vs narrowly specified new API before implementation.
7. Leave the two attendance helpers unused or retire only under a separate approved cleanup; they do not require backend routes for current UI.
8. If runtime verification is needed, use designated test environment and self-scoped GETs only; do not probe broad sensitive collections.

## Final summary

Current attendance features have suitable existing routes and use JWT identity or self-filtering; the reported `/attendance/windows` and `/today` errors belong to unused helpers. Technician dashboard/history need no new endpoint yet: existing resources can compose them, but fallback scope and active-session parsing should be corrected. Current identity is one canonical core.users UUID across user.id, TeamMember API id, work-assignment teamMemberId alias, work-session userId and the person foreign keys; employeeCode is not an ID. Leave currently uses permission plus explicit filter/body identities rather than enforcing self ownership. Payroll management is the only confirmed active contract gap whose semantics are not demonstrably covered by existing routes. No API calls, source changes, backend changes, or database changes were performed in v9.

###
###
### Full controller route-pattern index (source decorator scan)

All paths below are relative to /api/v1/ems; path variables are shown with colon notation. This index enumerates source decorators; guards and query predicates are documented above for Flutter-relevant endpoints.

- `exchange-rate` — GET /exchange-rate
- `health` — GET /health
- `app-attendance` — POST /app-attendance/events; GET /app-attendance/status; GET /app-attendance/my-scans; POST /app-attendance/pending-checkout/resolve
- `assets` — GET /assets; GET /assets/:id
- `assets/tools` — GET /assets/tools; GET /assets/tools/:id
- `assets/tools/checkouts` — GET /assets/tools/checkouts; GET /assets/tools/checkouts/:id
- `assets/tools/maintenance` — GET /assets/tools/maintenance; GET /assets/tools/maintenance/:id
- `attendance` — GET /attendance; GET /attendance/:id
- `attendance/clock` — GET /attendance/clock; GET /attendance/clock/status; GET /attendance/clock/:id; POST /attendance/clock/check-in; POST /attendance/clock/check-out
- `auth` — POST /auth/login; GET /auth/sso; POST /auth/qt-handoff; POST /auth/qt-handoff/exchange; POST /auth/logout; GET /auth/me; GET /auth/users/:id
- `companies` — GET /companies; GET /companies/:id
- `compensation` — GET /compensation; GET /compensation/current; GET /compensation/:id; POST /compensation
- `crm/clients` — GET /crm/clients; GET /crm/clients/:id; POST /crm/clients; PATCH /crm/clients/:id; DELETE /crm/clients/:id
- `crm/contacts` — GET /crm/contacts; GET /crm/contacts/:id; POST /crm/contacts; PATCH /crm/contacts/:id; DELETE /crm/contacts/:id
- `crm/interactions` — GET /crm/interactions; GET /crm/interactions/:id; POST /crm/interactions; PATCH /crm/interactions/:id; DELETE /crm/interactions/:id
- `departments` — GET /departments; GET /departments/:id; POST /departments; POST /departments/transfer; PATCH /departments/:id; PATCH /departments/:id/status; DELETE /departments/:id
- `attendance-windows` — GET /attendance-windows; PATCH /attendance-windows/:id
- `device-scans` — GET /device-scans
- `device-user-map` — GET /device-user-map; PUT /device-user-map/:deviceUserCode; DELETE /device-user-map/:deviceUserCode
- `documents/contracts` — GET /documents/contracts; GET /documents/contracts/:id
- `documents/shared-documents` — GET /documents/shared-documents; GET /documents/shared-documents/:id
- `documents/templates` — GET /documents/templates; GET /documents/templates/:id
- `expense-claims` — GET /expense-claims; GET /expense-claims/:id
- `finance/accounts` — GET /finance/accounts; GET /finance/accounts/:id
- `finance/budgets` — GET /finance/budgets; GET /finance/budgets/:id
- `finance/journal-entries` — GET /finance/journal-entries; GET /finance/journal-entries/:id
- `finance/petty-cash` — GET /finance/petty-cash; GET /finance/petty-cash/:id
- `fleet` — GET /fleet; GET /fleet/:id
- `fleet/logs` — GET /fleet/logs; GET /fleet/logs/:id
- `hr-assistant` — GET /hr-assistant
- `inventory/brands` — GET /inventory/brands; GET /inventory/brands/:id; POST /inventory/brands; PATCH /inventory/brands/:id; DELETE /inventory/brands/:id
- `inventory/dashboard` — GET /inventory/dashboard
- `inventory/item-categories` — GET /inventory/item-categories; GET /inventory/item-categories/:id; POST /inventory/item-categories; PATCH /inventory/item-categories/:id; DELETE /inventory/item-categories/:id
- `inventory/item-lots` — GET /inventory/item-lots; GET /inventory/item-lots/:id; POST /inventory/item-lots; PATCH /inventory/item-lots/:id
- `inventory/items` — GET /inventory/items; GET /inventory/items/:id; POST /inventory/items; PATCH /inventory/items/:id; DELETE /inventory/items/:id
- `inventory/requisitions` — POST /inventory/requisitions; GET /inventory/requisitions; GET /inventory/requisitions/:id; POST /inventory/requisitions/:id/approve; POST /inventory/requisitions/:id/reject
- `inventory/returns` — POST /inventory/returns; GET /inventory/returns; GET /inventory/returns/:id; POST /inventory/returns/:id/approve; POST /inventory/returns/:id/reject
- `inventory/sales` — POST /inventory/sales; GET /inventory/sales; GET /inventory/sales/:id; POST /inventory/sales/:id/approve; POST /inventory/sales/:id/reject
- `inventory/stock-adjustments` — GET /inventory/stock-adjustments/lot-lines-search; POST /inventory/stock-adjustments; GET /inventory/stock-adjustments; GET /inventory/stock-adjustments/:id; POST /inventory/stock-adjustments/:id/approve; POST /inventory/stock-adjustments/:id/reject
- `inventory/stock-balances` — GET /inventory/stock-balances; GET /inventory/stock-balances/:id
- `inventory/stock-ledger` — GET /inventory/stock-ledger; GET /inventory/stock-ledger/:id
- `stock-reservations` — GET /stock-reservations
- `inventory/supplier-lookup` — GET /inventory/supplier-lookup
- `inventory/units` — GET /inventory/units; GET /inventory/units/:id; POST /inventory/units; PATCH /inventory/units/:id; DELETE /inventory/units/:id
- `inventory/uploads` — POST /inventory/uploads; GET /inventory/uploads/{*path}
- `job-parts` — GET /job-parts/warehouses; GET /job-parts; GET /job-parts/summary; GET /job-parts/:id; POST /job-parts; PATCH /job-parts/:id; POST /job-parts/:id/request; POST /job-parts/:id/issue; POST /job-parts/:id/use; GET /job-parts/:id/usages; GET /job-parts/:id/usage-breakdown; POST /job-parts/:id/return; POST /job-parts/:id/cancel; DELETE /job-parts/:id
- `kpi` — GET /kpi; GET /kpi/:id
- `leave` — GET /leave; GET /leave/:id; POST /leave; POST /leave/:id/approve; POST /leave/:id/reject
- `leave/balances` — GET /leave/balances; GET /leave/balances/:id
- `leave/ledger` — GET /leave/ledger; GET /leave/ledger/:id
- `maintenance` — GET /maintenance; GET /maintenance/:id
- `overview/activity-feed` — GET /overview/activity-feed; GET /overview/activity-feed/:id
- `overview/calendar` — GET /overview/calendar/upcoming
- `overview/dashboard` — GET /overview/dashboard
- `overview/notifications` — GET /overview/notifications; GET /overview/notifications/:id
- `overview/reminders` — GET /overview/reminders; GET /overview/reminders/:id
- `payroll` — GET /payroll; GET /payroll/:id; POST /payroll; PATCH /payroll/:id; DELETE /payroll/:id; POST /payroll/:id/review; POST /payroll/:id/approve; POST /payroll/:id/pay
- `payroll-calculation-snapshots` — GET /payroll-calculation-snapshots
- `payroll-components` — GET /payroll-components; GET /payroll-components/:id; POST /payroll-components; PATCH /payroll-components/:id
- `payroll-line-items` — GET /payroll-line-items; GET /payroll-line-items/:id; POST /payroll-line-items; DELETE /payroll-line-items/:id
- `payroll-periods` — GET /payroll-periods; GET /payroll-periods/:id; POST /payroll-periods; PATCH /payroll-periods/:id; DELETE /payroll-periods/:id; POST /payroll-periods/:id/calculate; POST /payroll-periods/:id/review; POST /payroll-periods/:id/approve; POST /payroll-periods/:id/pay
- `payroll-policy` — GET /payroll-policy; GET /payroll-policy/current; GET /payroll-policy/:id; POST /payroll-policy
- `portal/access-tokens` — GET /portal/access-tokens; GET /portal/access-tokens/:id; POST /portal/access-tokens; PATCH /portal/access-tokens/:id; DELETE /portal/access-tokens/:id
- `portal/feedback` — GET /portal/feedback; GET /portal/feedback/:id; POST /portal/feedback
- `procurement/purchase-order-lines` — GET /procurement/purchase-order-lines; GET /procurement/purchase-order-lines/:id; POST /procurement/purchase-order-lines; PATCH /procurement/purchase-order-lines/:id; POST /procurement/purchase-order-lines/:id/receive; DELETE /procurement/purchase-order-lines/:id
- `procurement/purchase-orders` — GET /procurement/purchase-orders; GET /procurement/purchase-orders/:id; POST /procurement/purchase-orders; PATCH /procurement/purchase-orders/:id; DELETE /procurement/purchase-orders/:id
- `procurement/quote-request-lines` — GET /procurement/quote-request-lines; GET /procurement/quote-request-lines/:id; POST /procurement/quote-request-lines; PATCH /procurement/quote-request-lines/:id; DELETE /procurement/quote-request-lines/:id
- `procurement/quote-requests` — GET /procurement/quote-requests; GET /procurement/quote-requests/:id; POST /procurement/quote-requests; PATCH /procurement/quote-requests/:id; DELETE /procurement/quote-requests/:id
- `procurement/supplier-quote-lines` — GET /procurement/supplier-quote-lines; GET /procurement/supplier-quote-lines/:id; POST /procurement/supplier-quote-lines; PATCH /procurement/supplier-quote-lines/:id; DELETE /procurement/supplier-quote-lines/:id
- `procurement/supplier-quotes` — GET /procurement/supplier-quotes; GET /procurement/supplier-quotes/:id; POST /procurement/supplier-quotes; PATCH /procurement/supplier-quotes/:id; DELETE /procurement/supplier-quotes/:id
- `procurement/suppliers` — GET /procurement/suppliers; GET /procurement/suppliers/:id; POST /procurement/suppliers; PATCH /procurement/suppliers/:id; DELETE /procurement/suppliers/:id
- `projects/:projectId/work-orders` — GET /projects/:projectId/work-orders; POST /projects/:projectId/work-orders; GET /projects/:projectId/work-orders/:id; PATCH /projects/:projectId/work-orders/:id; DELETE /projects/:projectId/work-orders/:id
- `projects` — GET /projects; GET /projects/:id; POST /projects; PATCH /projects/:id; DELETE /projects/:id
- `projects/tasks` — GET /projects/tasks; GET /projects/tasks/:id
- `safety` — GET /safety; GET /safety/:id
- `safety/quality-control` — GET /safety/quality-control; GET /safety/quality-control/:id
- `sales/invoice-lines` — GET /sales/invoice-lines; GET /sales/invoice-lines/:id; POST /sales/invoice-lines; PATCH /sales/invoice-lines/:id; DELETE /sales/invoice-lines/:id
- `sales/invoices` — GET /sales/invoices; GET /sales/invoices/:id; POST /sales/invoices; PATCH /sales/invoices/:id; DELETE /sales/invoices/:id
- `sales/payments` — GET /sales/payments; GET /sales/payments/:id; POST /sales/payments
- `sales/quotation-lines` — GET /sales/quotation-lines; GET /sales/quotation-lines/:id; POST /sales/quotation-lines; PATCH /sales/quotation-lines/:id; DELETE /sales/quotation-lines/:id
- `sales/quotations` — GET /sales/quotations; GET /sales/quotations/items; GET /sales/quotations/clients; GET /sales/quotations/:id; POST /sales/quotations; PUT /sales/quotations/:id; PATCH /sales/quotations/:id/status; PATCH /sales/quotations/:id; POST /sales/quotations/:id/revisions; DELETE /sales/quotations/:id
- `sales/recurring-template-lines` — GET /sales/recurring-template-lines; GET /sales/recurring-template-lines/:id; POST /sales/recurring-template-lines; PATCH /sales/recurring-template-lines/:id; DELETE /sales/recurring-template-lines/:id
- `sales/recurring-templates` — GET /sales/recurring-templates; GET /sales/recurring-templates/:id; POST /sales/recurring-templates; PATCH /sales/recurring-templates/:id; DELETE /sales/recurring-templates/:id
- `sales/reports` — GET /sales/reports/cost-profit; GET /sales/reports/cost-profit/monthly
- `settings/audit-logs` — GET /settings/audit-logs; GET /settings/audit-logs/:id
- `settings/modules` — GET /settings/modules; GET /settings/modules/:id
- `settings/notification-preferences` — GET /settings/notification-preferences; GET /settings/notification-preferences/:id
- `settings/organization` — GET /settings/organization; GET /settings/organization/:id
- `settings/permissions` — GET /settings/permissions; GET /settings/permissions/:id
- `settings/roles` — GET /settings/roles; GET /settings/roles/:id; GET /settings/roles/:id/permissions; POST /settings/roles; PATCH /settings/roles/:id; DELETE /settings/roles/:id; PUT /settings/roles/:id/permissions
- `settings/workflow-rules` — GET /settings/workflow-rules; GET /settings/workflow-rules/:id
- `storage` — POST /storage/uploads; GET /storage/files/{*path}
- `team-members` — GET /team-members; GET /team-members/:id; POST /team-members; PATCH /team-members/:id; DELETE /team-members/:id; POST /team-members/:id/photo; DELETE /team-members/:id/photo
- `technician-reports` — GET /technician-reports; GET /technician-reports/:id; POST /technician-reports; PATCH /technician-reports/:id; DELETE /technician-reports/:id
- `time-tracking` — GET /time-tracking; GET /time-tracking/:id
- `training` — GET /training; GET /training/:id
- `training/certifications` — GET /training/certifications; GET /training/certifications/:id
- `user-access` — GET /user-access/users; GET /user-access/users/:id/details; GET /user-access/users/roles; GET /user-access/users/:id/roles; POST /user-access/users; PATCH /user-access/users/:id; PUT /user-access/users/:id/roles; POST /user-access/users/:id/convert-to-system-account; POST /user-access/users/:id/convert-to-department-member; POST /user-access/users/:id/photo; DELETE /user-access/users/:id/photo; DELETE /user-access/users/:id
- `user-access/invites` — GET /user-access/invites; GET /user-access/invites/:id
- `vessels/:vesselId/projects` — GET /vessels/:vesselId/projects; POST /vessels/:vesselId/projects; GET /vessels/:vesselId/projects/:id; PATCH /vessels/:vesselId/projects/:id; DELETE /vessels/:vesselId/projects/:id
- `vessels` — GET /vessels; GET /vessels/:id; POST /vessels; PATCH /vessels/:id; DELETE /vessels/:id
- `work-assignments` — GET /work-assignments; GET /work-assignments/:id; POST /work-assignments; PATCH /work-assignments/:id; DELETE /work-assignments/:id
- `work-orders` — GET /work-orders; GET /work-orders/:id; POST /work-orders; PATCH /work-orders/:id; DELETE /work-orders/:id
- `work-orders/scheduling` — GET /work-orders/scheduling; GET /work-orders/scheduling/:id; POST /work-orders/scheduling; PATCH /work-orders/scheduling/:id; DELETE /work-orders/scheduling/:id
- `work-progress-updates` — GET /work-progress-updates; GET /work-progress-updates/:id; POST /work-progress-updates
- `work-sessions` — GET /work-sessions; GET /work-sessions/active; GET /work-sessions/pending-reports; GET /work-sessions/:id; POST /work-sessions/check-in; POST /work-sessions/:id/check-out; POST /work-sessions/:id/start; POST /work-sessions/:id/break; POST /work-sessions/:id/resume; POST /work-sessions/:id/confirm-job-status; POST /work-sessions/:id/cancel; PATCH /work-sessions/:id; DELETE /work-sessions/:id
- `work-sessions` — POST /work-sessions/auto-close/run
- `work-types` — GET /work-types; GET /work-types/:id; POST /work-types; PATCH /work-types/:id; DELETE /work-types/:id
- `workflow-automator` — GET /workflow-automator
- `working-schedules` — GET /working-schedules; GET /working-schedules/current; GET /working-schedules/:id; POST /working-schedules

# v10 — Backend Technician Data Scope Security Audit and Remediation

**Task:** `backend_technician_data_scope_audit_and_remediation_v1`  
**Timestamp:** 2026-12-01 18:34:50 Bangkok (UTC+7)  
**Backend:** `C:\Users\PC\Desktop\Owen\CirrusProj\ems-backend`  
**Flutter reference:** `C:\Users\PC\Desktop\Owen\CirrusProj\cirrus-ems-app`  
**API:** `https://api.cirrusmarine.site/api/v1/ems`

## Scope and limitations

Source audit and local mocked controller tests only. No live API requests, production employee data, database writes, migrations, deployment, Flutter source changes, or backend schema changes were performed. This section records locally verified source behavior, not deployed production behavior.

## Findings and remediation

### `GET /work-assignments`

**Finding:** The existing controller already enforces self-scope for callers without `work_assignments.read`: the requested `teamMemberId` must match the authenticated JWT user's canonical UUID, and omitting it or requesting another user's ID is forbidden. Callers holding `work_assignments.read` retain the existing broader access. The service applies the requested team-member filter. **No production code change was necessary.**

### `GET /work-orders/scheduling` and `GET /work-orders/scheduling/:id`

**Confirmed source issue:** Before this task, any caller passing the existing `work_orders.read` guard received the unfiltered schedule list, and the detail handler did not verify assignment ownership.

**Change:** Callers without `work_orders.update` are now scoped using assignments looked up by the authenticated JWT user's UUID. The list returns only distinct scheduled-job IDs present in that user's assignments. The detail route requires an assignment for the requested scheduled-job ID and returns 403 otherwise. Existing users with `work_orders.update` keep broad list/detail access. Empty assignment results return an empty list; they do not fall back to the unfiltered schedule.

This reuses the existing WorkAssignment service and schedule routes; no route, permission grant, entity, relationship, or schema was added or removed.

### `GET /team-members` and `GET /team-members/:id`

**Confirmed source issue:** The existing handlers required `team_members.read` but returned broad list/detail records without Technician self-scope enforcement.

**Change:** A Technician without `team_members.update` now receives an array containing their own TeamMember record (or an empty array if absent). A detail request for a different ID is forbidden. Existing non-Technician read behavior and broader `team_members.update` access remain unchanged. The existing `team_members.read` guard is still required; this change does not grant additional permissions.

### `GET /work-sessions`

The existing controller already defaults ordinary reads to the authenticated user's UUID and prevents an unassigned Work Order query from broadening access. Shared visibility of sessions for coworkers on a Work Order assigned to the caller is retained as an existing operational rule. Broad behavior for callers with `work_orders.update` is retained. **No session lifecycle or data-scope production change was necessary.**

## Canonical identity and relationships

- `GET /auth/me` user `id` corresponds to the JWT subject (`sub`) and `core.users.id`.
- The current TeamMember facade ID maps to that same canonical user UUID.
- The API's `teamMemberId` assignment filter maps to the assignment's `user_id` foreign key; use the authenticated user's UUID.
- `employeeCode` is a human-readable identifier and is not a substitute for the user UUID.
- Schedule visibility is tied to `hr.work_assignments.scheduled_job_id`; no separate scheduled-job-assignee relationship was found in the current model.
- Work sessions for an assigned Work Order retain intentional shared operational visibility; this behavior was not narrowed to self-only.

## Backend files changed or added

Modified:

- `ems-backend/apps/ems-api/src/modules/team-members/team-members.controller.ts`
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.controller.ts`
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.service.ts`
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.module.ts`

Added focused mocked scope tests:

- `ems-backend/apps/ems-api/src/modules/team-members/team-members.controller.scope.spec.ts`
- `ems-backend/apps/ems-api/src/modules/work-assignments/work-assignments.controller.scope.spec.ts`
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.controller.scope.spec.ts`
- `ems-backend/apps/ems-api/src/modules/work-sessions/work-sessions.controller.scope.spec.ts`

Added Flutter developer guidance (documentation only):

- `ems-backend/FLUTTER_TECHNICIAN_DATA_SCOPE_GUIDE.md`

No new API route was needed. The backend worktree contained other dirty source, test, generated, and storage files; these were not part of this task and were left untouched.

## Flutter implementation guidance summary

Use `/auth/me` `user.id` as the canonical identity. An ordinary Technician may query `/work-assignments?teamMemberId=<user.id>`; do not omit the filter or substitute `employeeCode`. Schedule collection and detail reads are now assignment-scoped for callers without `work_orders.update`. Prefer `/team-members/:user.id` for a single own record; the Technician collection response is self-only, not a full roster. Parse `/work-sessions/active?userId=<user.id>` as `{activeSession: object|null}`, not as a list. Do not treat 403 as a signal to retry an unrestricted collection. The shortcut routes `/technician/my-jobs` and `/technician/history` remain absent; this task did not add them.

The standalone guidance document contains the verified contracts, response handling, joining keys, and limitations in more detail.

## Verification results

- Focused scope tests: **17 passed, 0 failed**. Coverage includes Technician attempts to widen assignment/schedule/team-member scope, own-scope access, manager broad permissions, and retained shared operational session visibility.
- `git diff --check` for changed backend implementation files: **passed**.
- Full non-integration test suite: **386 tests; 370 passed, 16 failed**. Failures occurred in existing unrelated JWT guard tests, device-scan service tests, and user-access tests.
- `npx tsc --noEmit -p tsconfig.json`: **failed** on existing unrelated job-parts inventory references and user-access type/spec mismatches. No diagnostics referenced the changed implementation files.
- The backend package does not define dedicated lint/build/typecheck scripts; no lint command was available. No dependency installation was performed.

## Remaining risks and status

- Permission guards still govern route access. A caller without the existing `work_orders.read` or `team_members.read` permission remains denied.
- Schedule self-scope depends on a matching `hr.work_assignments.scheduled_job_id` row; schedules without such an assignment are not exposed to an ordinary Technician.
- Work-session reads retain shared coworker session visibility for a Work Order assigned to the requester.
- Production behavior has not been verified and no deployment was performed. The updated local tests and source establish the reported local behavior only.

# v11 — Backend Technician Data Scope Remediation Review and Cross-Role Verification

**Task:** `backend_technician_data_scope_remediation_review_v11`
**Timestamp:** 2026-12-01 18:51:57 Bangkok (UTC+7)
**Backend repository:** `C:\Users\PC\Desktop\Owen\CirrusProj\ems-backend`
**Flutter reference/report repository:** `C:\Users\PC\Desktop\Owen\CirrusProj\cirrus-ems-app`
**Review scope:** backend source, guards, permission code, role-permission migrations, relationships, focused tests, and implementation guide. No Flutter application source was modified.

## 1. Task overview

This is a source-based review of the v217 Technician data-scope remediation and cross-role behavior. The review made one additional Backend authorization correction: the Technician team-member broad-read exception now checks whether `team_members.update` is effective under the same access-scope rule used by `PermissionGuard`.

No API route, entity, relationship, migration, database record, permission grant, or business workflow was added, removed, or deployed. No production API or personnel data was accessed. The backend worktree already contained unrelated dirty files before this review; those were not reverted or modified.

## 2. Review of the previous implementation

The v217 implementation added:

- Assignment-based list and detail checks to `/work-orders/scheduling`, using authenticated `user.id` and `hr.work_assignments.scheduled_job_id` for callers without `work_orders.update`.
- Self-only list/detail behavior for Technician callers of `/team-members` unless the caller had `team_members.update`.
- A schedule lookup by authorized IDs and a module import for the existing WorkAssignment service.
- Focused mocked tests and `FLUTTER_TECHNICIAN_DATA_SCOPE_GUIDE.md`.

The schedule logic remained consistent with `WorkOrderController`'s established rule: callers with `work_orders.update` can see all work orders; other read-authorized callers see only their assigned records. The update permission is classified as shared-domain in migration `1788507000000-AccessScopeAndPermissionDomain.ts`. The schedule read handlers still require `work_orders.read`.

### Review correction: permission scope on the team-member override

The original v217 condition treated the presence of a `team_members.update` code as sufficient to make a Technician's reads broad. `PermissionGuard` does more than check for a role-permission row: `PermissionsService.assertPermission()` also enforces the permission's domain against the user's `access_scope` (`permissions.service.ts:62–75`; `permission.guard.ts:13–29`). `team_members.update` is classified as an office-domain permission (`1788507000000-AccessScopeAndPermissionDomain.ts:136`). A Technician with that code but an incompatible `field_only` scope could therefore bypass the effective-permission rule on these GET handlers.

The controller now calls `assertPermission(userId, 'team_members.update')` before treating that code as a broad-read override (`team-members.controller.ts:39–56`). A `ForbiddenException` from the effective-permission check means the Technician remains self-scoped; other errors propagate. The `team_members.read` guard still decides whether the GET route itself is accessible. This aligns the override with the established authorization system without weakening route access.

## 3. Endpoint findings

### `/work-orders/scheduling`

**Routes and permission:** `GET /work-orders/scheduling` and `GET /work-orders/scheduling/:id` use `JwtAuthGuard`, `PermissionGuard`, and `@RequirePermission('work_orders.read')` (`scheduling.controller.ts:28–40`). The authenticated identity is `@CurrentUser() user.id`.

**List behavior:** Callers with `work_orders.update` retain `service.findAll()`. Other callers query the existing assignment service with `{ teamMemberId: user.id }`, collect non-null `scheduledJobId` values, deduplicate them, and call `findByIds()` (`scheduling.controller.ts:23–35`). The service returns `[]` without a database query for an empty ID set; otherwise it queries only IDs in the supplied set with TypeORM `In(ids)` (`scheduling.service.ts:20–26`). There is no client-supplied list filter that can widen this scope.

**Detail behavior:** A caller without `work_orders.update` must have an assignment matching both their authenticated UUID and the requested schedule ID. If none exists, the handler returns 403 before looking up the schedule row (`scheduling.controller.ts:41–53`). Thus an unassigned existing schedule and an unknown schedule ID both produce the scope denial; the handler does not reveal whether an unrelated record exists. An assigned ID proceeds through the existing lookup and returns 404 if the row itself is missing.

**Cross-role result:** `work_orders.update` remains the broad-scope switch used by `WorkOrderController` and `WorkSessionController`. Other callers that pass `work_orders.read` but lack update are assignment-scoped, not only users whose role is named Technician. This matches the Work Order controller's non-update scope convention. The controller's existing comment identifies Owner/Admin/Manager as update holders and Staff as read-only, but no role-permission grant migration for `work_orders.*` was found in the current source tree. Actual runtime role assignments were not queried; role-specific grants beyond the source comments therefore remain unverified.

**Defect/regression review:** No confirmed widening path or assignment-ID mismatch was found. IDs are read from assignment rows filtered by canonical user UUID; duplicates are removed; an empty set does not call the unfiltered service. Existing work-order assignment and schedule relationships remain unchanged. No scheduling production code change was needed in v11.

### `/team-members`

**Routes and permission:** List and detail reads still require `team_members.read` via `PermissionGuard` (`team-members.controller.ts:59–78`). JWT identity reaches the handler as `user.id`.

**Technician scope:** A Technician without an effective `team_members.update` gets their own TeamMember facade row from `findByUserId(user.id)` as a one-element list, or `[]` if no row is found. The detail handler forbids a different ID before querying it. `TeamMemberService.findByUserId()` delegates to `findOne(userId)` (`team-members.service.ts:116–133`).

**Cross-role policy:** Migration `1788503000000-PermissionGuardRolloutGaps.ts:64–73` grants `team_members.read/create/update` to Owner/Admin/Manager and `team_members.read` only to Accountant/Viewer/Staff. Existing non-Technician read behavior remains broad; management users retain broad access. The v11 correction ensures a Technician's raw update code only bypasses self-scope when `PermissionsService.assertPermission()` says that grant is effective under `access_scope`.

**Residual data-minimization warning:** `TeamMemberService.findAll()` returns the composed person collection (`team-members.service.ts:110–114`), and `TeamMember.toJSON()` includes contact and employment fields as well as IDs/names (`team-member.entity.ts:130–149`). The migration explicitly preserves broad read-only collection access for Accountant/Viewer/Staff and the controller preserves it for non-Technicians. Whether those roles should instead receive a minimal directory projection is a policy/API-contract decision not established by the reviewed source; this review did not change that existing behavior or its response contract. This is a source-confirmed broad read surface, not a claim of a live data leak.

**Defect/regression review:** Self lookup uses the canonical UUID and matches the current facade mapping. List and detail scope are consistent. No additional role lost or gained access beyond the intended Technician self-scope and the effective-permission correction. No route or permission grant changed.

### `/work-assignments`

The existing controller uses `JwtAuthGuard`. Without `work_assignments.read`, it resolves the caller using `TeamMemberService.findByUserId(user.id)` and requires the requested `teamMemberId` to equal that row's ID; a missing or different filter is forbidden (`work-assignments.controller.ts:46–73`). Detail reads likewise compare the record owner to the authenticated user's TeamMember ID (`:76–88`). The service converts the filter into a `where.teamMemberId` condition (`work-assignments.service.ts:38–45`). Migration `1788499000000-WorkAssignmentsPermissionModule.ts` grants broad `work_assignments.read` to Owner/Admin/Manager only. This review confirmed the existing logic and made no production change.

### `/work-sessions`

The existing list handler requires `work_orders.read` or the self-scoped Technician fallback; callers with `work_orders.update` retain broad listing. A non-elevated `workOrderId` request is allowed only if the caller is assigned to that Work Order, and then intentionally returns the sessions for that shared operational Work Order. Without that filter, it defaults to the caller's own `userId` (`work-sessions.controller.ts:41–83`). Detail reads preserve the same own-session or assigned-Work-Order check (`:127–140`). The assignment-based shared visibility is deliberate and remains unchanged. This review found no concrete defect requiring a session code change.

## 4. Cross-role authorization matrix

“Permission category test” means a mocked controller test exercised the relevant permission branch; it does not mean a real account or runtime database role grant was tested.

| Role / permission category | Endpoint | Required permission | Scope / expected access | Verification |
|---|---|---|---|---|
| Technician without effective `team_members.update` | Team-member list/detail | `team_members.read` | Own row only; other detail IDs forbidden. If `team_members.update` exists but is scope-incompatible, remain self-scoped. | PASS: mocked handler tests cover own, other ID, absent row, and incompatible update scope; decorator metadata confirms read permission. |
| Technician with effective `team_members.update` | Team-member list/detail | `team_members.read`; effective update override | Broad list/detail, consistent with the update override. | PASS: mocked permission branch. Composite role assignment was not checked against a live role store. |
| Owner/Admin/Manager | Team-member list/detail | Migration grants read and update | Broad management access. | PARTIAL: exact migration grants and controller behavior source-verified; no live role/database test. |
| Accountant/Viewer/Staff (non-Technician) | Team-member list/detail | Migration grants read only | Existing broad read-only list/detail behavior retained. | PASS: generic non-Technician controller test; role grants source-verified. Response contains additional contact/employment fields; see warning above. |
| Caller with `work_orders.read` but without `work_orders.update` | Schedule list/detail | `work_orders.read` | Assigned Scheduled Jobs only; detail denied if no matching assignment. This applies to any caller in this permission category, not just the Technician role. | PASS: mocked read-only permission tests, assignment match/miss, and route metadata. Actual role assignments unverified. |
| Caller with `work_orders.read` and `work_orders.update` | Schedule list/detail | Both codes; update is broad-scope override | All schedules and detail rows. Controller convention identifies Owner/Admin/Manager as the update tier. | PASS: mocked update-permission branch; role grants not checked against runtime DB. |
| Caller missing `team_members.read` / `work_orders.read` | Corresponding GET | Required read permission | Denied by `PermissionGuard`; no Technician fallback exists on the schedule GET routes. | PARTIAL: required decorator metadata and shared guard logic source/test-verified; no end-to-end route request. |
| Ordinary caller without `work_assignments.read` | Assignment list/detail | JWT; self-service exception | Own assignments only; client filter cannot select another identity or omit the owner filter. | PASS: existing mocked controller tests. |
| Caller with `work_assignments.read` | Assignment list/detail | Broad read grant | Broad collection/detail behavior. Migration grants this to Owner/Admin/Manager. | PASS: permission branch mocked; migration source-verified. |
| Ordinary caller without `work_orders.update` | Work-session list/detail | JWT plus `work_orders.read` or Technician fallback | Own sessions, or sessions for a Work Order assigned to the caller; coworker session visibility in that assigned operational context is preserved. | PASS: existing mocked controller tests. |
| Caller with `work_orders.update` | Work-session list/detail | Broad override | Existing broad operational visibility retained. | PASS: permission branch mocked; no live role assignment tested. |

No distinct Supervisor role or special supervisor override was found in the inspected backend source/migrations. For unlisted roles, the actual assigned permission codes and access scope determine behavior; no role name is assumed as an authorization grant.

## 5. Identity and relationship verification

- `JwtAuthGuard` verifies the token subject, loads `core.users` by `payload.sub`, and assigns that row to `request.user`; `CurrentUser` returns that user (`jwt-auth.guard.ts:38–48, 62–99`; `current-user.decorator.ts:4–9`).
- The TeamMember facade is mapped to `core.users` and its `id` is the same UUID (`team-member.entity.ts:54–60`). `TeamMemberService.findByUserId()` resolves by that ID (`team-members.service.ts:124–133`).
- WorkAssignment's API property `teamMemberId` maps directly to database column `hr.work_assignments.user_id` (`work-assignment.entity.ts:10–15`). The schedule controller uses `user.id`, not a name or employee code.
- A WorkAssignment may carry `scheduledJobId`; its service filters that field and the user ID independently. Schedule list/detail authorization requires the pair `(user.id, scheduledJobId)`. Duplicated IDs are collapsed before the schedule query.
- `employeeCode` remains a human-readable personnel field and is not used for authorization or joins.
- The schedule module imports WorkAssignmentModule; that module exports WorkAssignmentService. The inspected module imports do not create a reverse dependency from WorkAssignmentModule back to WorkOrder/SchedulingModule.

## 6. Files changed in v11

- `ems-backend/apps/ems-api/src/modules/team-members/team-members.controller.ts` — ensure the `team_members.update` broad-read override passes the existing permission-domain/access-scope check; otherwise keep Technician self-scope.
- `ems-backend/apps/ems-api/src/modules/team-members/team-members.controller.scope.spec.ts` — cover missing self row, read permission metadata, effective update override, scope-incompatible update grant, and non-Technician read behavior.
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.controller.scope.spec.ts` — make read/update permission fixtures explicit; verify route permission metadata, empty assignment handling, and duplicate schedule ID handling.
- `ems-backend/apps/ems-api/src/modules/work-orders/scheduling/scheduling.service.scope.spec.ts` — new test for `In(ids)` query scoping and empty-ID no-query behavior.
- `ems-backend/FLUTTER_TECHNICIAN_DATA_SCOPE_GUIDE.md` — clarify that `team_members.update` must be effective under `access_scope`; document current non-Technician broad read grants and the response data-minimization warning.
- `cirrus-ems-app/api_app_test.md` — this v11 audit section only; historical v1–v10 content was preserved.

Reviewed but not changed in v11: scheduling controller/service/module behavior from v217; `/work-assignments` and `/work-sessions` production controllers; their v217 scope tests; JWT/permission guards; permission migrations; entities and role policy comments. No Flutter source files were changed.

## 7. Tests and verification

### Focused authorization/scope tests

Command:

```powershell
node --test --require ts-node/register `
  apps/ems-api/src/modules/team-members/team-members.controller.scope.spec.ts `
  apps/ems-api/src/modules/work-orders/scheduling/scheduling.controller.scope.spec.ts `
  apps/ems-api/src/modules/work-orders/scheduling/scheduling.service.scope.spec.ts `
  apps/ems-api/src/modules/work-assignments/work-assignments.controller.scope.spec.ts `
  apps/ems-api/src/modules/work-sessions/work-sessions.controller.scope.spec.ts `
  apps/ems-api/src/modules/auth/permissions.service.spec.ts `
  apps/ems-api/src/modules/auth/guards/permission.guard.spec.ts
```

**PASS:** 45 tests passed, 0 failed. Tests use local fixtures/mocks; they do not call a database or exercise a full HTTP/Nest application.

### Full non-integration suite

Command: enumerate `apps/ems-api/src/**/*.spec.ts` excluding filenames matching `integration`, then run them with `node --test --require ts-node/register`.

**PARTIAL:** 396 tests, 379 passed, 17 failure records. Failures were in JWT guard, device receiver, and user-access test files, not the changed scope/controller/service test files. The v10 report had already recorded failures in these unrelated areas; the current run's failure count differs by one from v10. Because the worktree is already dirty and no clean-baseline rerun was made, this report does not claim every current failure is proven pre-existing.

### TypeScript and formatting

- `npx tsc --noEmit -p tsconfig.json`: **FAIL** due diagnostics in unrelated `job-parts` inventory references and `user-access.service.spec.ts` type/model expectations. No diagnostic referenced the v11-modified controller, tests, guide, or schedule service spec.
- `git diff --check` for the v11-modified tracked implementation/document files: **PASS**.
- `npm run` lists start and TypeORM migration scripts but no dedicated lint or build script. No lint command was available. Focused `ts-node` test execution compiled and ran the added/modified test files.
- No integration/database test was run, to avoid using a live database. No migration or production deployment was run.

## 8. Flutter implementation guidance

The guide at `ems-backend/FLUTTER_TECHNICIAN_DATA_SCOPE_GUIDE.md` now reflects the reviewed contract:

1. Use `/auth/me` → `user.id` (JWT `sub` / `core.users.id`) as canonical identity; use that UUID as `teamMemberId` on self-scoped assignment requests. Never substitute `employeeCode`.
2. Use `/work-orders/scheduling` for a schedule collection only when the caller's normal permission allows it; non-update callers receive assigned Scheduled Jobs only. A known `scheduledJobId` can be loaded by the existing detail route, which enforces the same assignment scope.
3. Use `/team-members/:user.id` for the Technician's own record. If using `/team-members`, handle the Technician self-only array shape; do not assume that it is a full roster. Both routes still require `team_members.read`.
4. Do not retry a 403 with an unfiltered/broader request. The backend is responsible for access scope; client-side filtering is not authorization.
5. Join assignment/schedule/session/report data by UUID relationship fields, not names or employee codes. Preserve the existing `{activeSession: ...}` wrapper for `/work-sessions/active`.
6. Read-only non-Technician accounts currently retain broad `/team-members` responses under the explicitly seeded `team_members.read` policy. If those consumers need only names, a separate approved data-minimization contract should be defined before changing this response.

The routes `/technician/my-jobs` and `/technician/history` remain absent; no new routes were justified or added in this review.

## 9. Remaining issues and limitations

- Runtime `core.user_roles` and `core.role_permissions` were not queried. Team-member migration grants are source-confirmed; actual deployed role assignments are unverified. No `work_orders.*` role-grant migration was found in the current source tree; the Owner/Admin/Manager update-tier rule is also documented by the WorkOrder controller's established policy comment.
- The existing broad non-Technician `team_members.read` response contains contact/employment fields. Its intended minimum disclosure is not established by code, so it is recorded as a data-minimization warning rather than changed or called a confirmed live leak.
- Schedule GET requires explicit `work_orders.read`; unlike some Work Order handlers, it does not use the Technician-role fallback. If a deployed Technician lacks that grant, the endpoint returns 403. This is unchanged by v217/v11; the production/runtime grant was not tested.
- Work-session shared visibility within an assigned Work Order remains intentional and can include coworkers' sessions. It was not narrowed.
- Full-suite and typecheck issues remain outside the reviewed files. No clean baseline or integrated application bootstrap was available to attribute all unrelated failures conclusively.
- Production behavior remains unverified because this task explicitly did not deploy or access production records.

## 10. Final result

The v217 schedule scope implementation was confirmed consistent with the backend's assignment-based Work Order visibility convention, including empty and duplicate assignment handling. Existing assignment and session protections were confirmed by source review and focused tests. Review identified and corrected one authorization inconsistency: a Technician's raw `team_members.update` grant can no longer bypass self-scope when the backend's access-scope rule rejects that permission. Cross-role broader behavior remains governed by existing read/update grants. The guide and this report describe the final local source behavior; no production change is claimed.

# v12 — Cross-Repository Team Member Identity, Attendance Pattern and Module Integration Audit

**Task:** cross_repository_team_member_identity_and_module_integration_audit_v12  
**Timestamp:** 2026-12-01 19:27:56 Asia/Bangkok (UTC+7)  
**Flutter:** C:\Users\PC\Desktop\Owen\CirrusProj\cirrus-ems-app  
**Backend:** C:\Users\PC\Desktop\Owen\CirrusProj\ems-backend  
**API contract source reviewed:** https://api.cirrusmarine.site/api/v1/ems (no live requests)

## 1. Task Overview

Fresh cross-repository source audit and implementation plan. The current Flutter clone was treated as authoritative. No Flutter or Backend implementation, configuration, database schema/data, or production API was changed/accessed. Findings on runtime scope are source-based, not live-user verification.

**Report handling:** The requested report did not exist in the new Flutter checkout. The prior v1-v11 history was found in the workspace sibling C:\Users\PC\Desktop\Owen\CirrusProj\api_app_test.md (198,905 bytes). It was copied byte-for-byte to this requested path and this v12 section appended. Earlier sections were not rewritten. This is the only report file touched.

## 2. Fresh Flutter Repository Status

- Branch main, HEAD 02ade90 (“chore: add sonar prototype assets”), tracking origin/main.
- Recent relevant commits reviewed: afdad49 (employee app Backend integration, including Attendance/Earnings/Leave/Technician services), c982540 (Technician reports/history), 6db0ee9 (job list/status/break/report flow).
- Existing unrelated working-tree changes were present in generated Linux/macOS/Windows plugin registrants and pubspec.lock; untouched.
- The current api_app_test.md did not exist before this task.
- Relevant files inspected: lib/services/{auth_service,attendance_service,technician_service,payroll_service,leave_service,leave_pdf_builder}.dart; lib/screens/{attendance_screen,technician_jobs_screen,technician_report_screen,earnings_trial_tab,leave_trial_tab,leave_approval_screen,profile_screen,appearance_settings_screen,payroll_management_screen}.dart; lib/widgets/pay_wallet_card.dart.

## 3. Current Team Member Implementation

No dedicated Dart TeamMember model class was found in lib/; services parse maps.

**Current data sources:**
- TechnicianService._getReferenceData() requests /projects, /vessels, /assets, and unfiltered /team-members, caching the result (lib/services/technician_service.dart:493-529). _resolveTeamMemberFromList() (534-599) searches ID aliases and also matching name/email tokens.
- Earnings calls GET /team-members/:id, using user.id from /auth/me, and reads department, employmentType, startDate (lib/services/payroll_service.dart:249-278).
- Profile reads /auth/me (e.g. profile_screen.dart:79); Appearance reads saved auth user data. Neither needs the Team Member collection.

**Identity inconsistency confirmed in Flutter source:** _currentUserIds() (technician_service.dart:744-765) inserts id, userId, employeeId, employeeCode, aliases and nested employee ID into one set. _currentUserNameTokens() further enables name/email matches. Those values are not interchangeable. Current Backend maps TeamMember facade ID and WorkAssignment user foreign key to the canonical user UUID. Name and employeeCode matching can therefore produce false relationship matches; no production misattribution was verified.

The recent Backend-integration commit introduced/expanded live API-backed Technician, Payroll and Leave flows; later Technician commits changed job/history presentation and flow. Current code still retains the alias/name matching above, so modules do not have one consistent relationship-identity policy.

## 4. Normal Attendance Implementation

### Trace and identity

- Auth/session: AuthService.fetchMe() persists result['user'] (lib/services/auth_service.dart:450-483; saved map at 598-609). Attendance reads saved user.id via AttendanceService._currentUserId() (attendance_service.dart:349-353).
- Status: AttendanceScreen loads/refreshes GET /app-attendance/status (attendance_screen.dart:142,219,443-490,716; service attendance_service.dart:837-843) with Bearer header and no caller ID.
- Scan history: GET /app-attendance/my-scans?from&to (attendance_service.dart:962-976); the UI loads current-date scans at attendance_screen.dart:665-673. It is distinct from employee attendance history.
- Employee attendance history: GET /attendance?employeeId=<saved user.id>&from=<date>&to=<date> (attendance_service.dart:907-951). The client refuses to request unscoped history when it lacks the ID.
- Submission: normal camera/check-in flow uploads a photo to /storage/uploads with category=attendance, employeeId=user.id, uploadRequestId, multipart file, then submits the event via /app-attendance/events (attendance_screen.dart:749-893; service attendance_service.dart:716-738,1185-1224). JWT headers are created in attendance_service.dart:336-347. The current user ID is local queue ownership and upload metadata; Backend event identity is derived from authenticated request.
- Attendance does not fetch /team-members, nor use employeeCode to join attendance records.

### Attendance as a reference pattern

Reuse: derive self identity from authenticated /auth/me.user.id; let JWT-scoped endpoints derive caller where supported; send that UUID only where endpoint contract requires it; treat scan rows and attendance records as separate entities.

Do not generalize its explicit employeeId history parameter to APIs without a verified Backend ownership check. Cached auth identity can be stale until session refresh. The helper methods fetchAttendanceWindows() and fetchTodayAttendance() form GETs to /attendance/windows and /attendance/today (attendance_service.dart:845-902), but repository-wide search found no production callsite. They fail closed to empty/null. Their absence is not an established current-screen dependency and does not justify adding routes.

## 5. Cross-Module Audit Matrix

| Module | API and source | Identity / Team Member use | Finding and recommendation |
|---|---|---|---|
| Attendance | /auth/me, /app-attendance/status, /app-attendance/my-scans, /attendance, /storage/uploads, /app-attendance/events; Attendance service/screen | Canonical saved user.id; no TeamMember list | Self-flow is coherent with Backend scope. Keep attendance scans separate from HR attendance. |
| Technician dashboard/jobs | /work-orders, /work-assignments, /work-sessions, /technician-reports, /app-attendance/status, /team-members, /work-sessions/active, /work-orders/scheduling; technician_service.dart:987-1050, screen invokes at technician_jobs_screen.dart:2092-2107 | Mixed UUID aliases, employeeCode and name tokens; TeamMember list used for matching | _tryGetAssignments() calls unfiltered /work-assignments (952-964), which ordinary self-scoped accounts are forbidden to call. Use ?teamMemberId=<user.id>. Remove employeeCode/name from ownership matching. |
| Technician history/fallback | Sessions, reports, orders, schedule, and reference data; technician_service.dart:2664-2735 | Same mixed identity. Fetches /team-members; filters sessions locally. | Server-side scope remains primary. History identifies literal Admin client-side; other broad-scope roles may have results removed by local filtering. Confirm screen role reachability before changing. |
| Work Orders/schedules | /work-orders, /work-orders/scheduling | Relationships by UUID order/schedule IDs | Backend has assignment-scoped list/detail routes; reuse them and join by IDs. No new route indicated. |
| Work Assignments | /work-assignments | API name teamMemberId maps to hr.work_assignments.user_id, canonical user UUID | Send exact user.id; unfiltered call is incompatible for ordinary callers and does not need roster translation. |
| Work Sessions | /work-sessions, /work-sessions/active | Entity userId is canonical UUID; shared work-order sessions are intentionally visible | Main list has operational sharing. Active call currently omits required userId and treats wrapper as list. Parse {activeSession: object|null} or remove duplicate call if existing list fully satisfies UI. |
| Technician Reports | /technician-reports | Backend relates report/session with UUIDs; self scope derives from auth | Reuse existing route; join via session IDs, not names. |
| Profile/settings | /auth/me, saved user | ID UUID; employeeCode display | No TeamMember collection needed. /auth/me lacks employmentType/startDate/department name. |
| Earnings/employment | Parallel getMyPayrollConfig() + getMyEmploymentDetails(), earnings_trial_tab.dart:77-145 | Both resolve /auth/me; compensation and TeamMember detail use same UUID | Separate sources are justified: compensation salary vs employment fields. Calls duplicate fetchMe(); identity preview may add another (earnings_trial_tab.dart:53-54,165-181). Resolve user once and pass identity to loaders. |
| Compensation | /compensation/current?employeeId=user.id, payroll_service.dart:287-325 | Explicit UUID checked against current identity by Backend | Self route returns {current: Compensation|null}; retain, do not use broad payroll list. |
| Leave self-service | GET /leave?employeeId=user.id, leave_service.dart:250-274; UI leave_trial_tab.dart:80-90 | UUID used; client filters returned records again | Backend applies filter but does not replace client identity with JWT identity. Filter is not an auth boundary; permissions control visibility. |
| Leave approvals | Broad GET /leave, approve/reject routes; approval screen/service | employeeId for records; employeeCode display | Broad queue is permission-gated and supports approvers. Keep distinct from self view. |
| Payroll management | /payroll/employees, service and payroll_management_screen.dart | employee UUID for rate/items; code/name for search/display | Management collection is not a self-profile substitute. |

### Retrieval overlap

- Earnings fires two parallel loaders that each call AuthService.fetchMe(); its saved identity loader can also make an auth request. This is redundant network work, not a reason to remove the TeamMember detail call.
- Technician dashboard/history both load cached reference data including Team Members. The list is unnecessary for UUID relationships.
- Technician dashboard loads both sessions and active session. The latter is currently incompatible and may be redundant; verify actual widget state requirements before retaining both.

## 6. Backend Contract Verification

Current Backend source was checked; contracts below are not live-tested.

| Route | Auth/permission and scope | Relevant response/use |
|---|---|---|
| GET /auth/me | JWT guard; auth.controller.ts:213-220. JWT strategy loads user by JWT subject and sets request user (auth/guards/jwt-auth.guard.ts:62-99). | {user,roles,permissions}. buildUserResponse() (auth.service.ts:231-273) includes user UUID, profile/name/contact, departmentId, employeeCode and account metadata, but not employmentType/startDate/department display label. |
| GET /team-members, GET /team-members/:id | JWT + team_members.read; controller team-members.controller.ts:60-82. Technician without effective team_members.update is self-scoped; detail for other IDs is forbidden. Effective override uses access-scope authorization; other authorized non-Technician readers retain existing broad reads. | List is array; detail is one TeamMember facade row. Entity maps core.users, with facade id equal to user UUID (team-members/entities/team-member.entity.ts:52-145). |
| GET /attendance | Authenticated controller attendance/attendance.controller.ts:9-52; elevated attendance scope may select employeeId; ordinary callers are forced to self; detail enforces owner absent broad scope. | Collection filtered by employee/date/page parameters; Flutter sends current user UUID and date range. |
| GET /app-attendance/status, /my-scans | JWT; attendance.read or Technician allowance (app-attendance.controller.ts:21-70). | Both pass @CurrentUser().id; my-scans DTO has no identity field. Status object; scans list/paginated service result. |
| GET /work-assignments | JWT; broad work_assignments.read or exact self query (work-assignments.controller.ts:35-70). | Ordinary caller must send teamMemberId=user.id; missing/other ID is forbidden. Entity API property maps to UUID user_id (work-assignments/entities/work-assignment.entity.ts:6-15). |
| GET /work-orders[/ :id] | JWT; authenticated assignment and work_orders.update scope in work-orders.controller.ts:42-77. | Existing assignment-scoped order list/detail; joins by UUID. |
| GET /work-orders/scheduling[/ :id] | JWT + work_orders.read; scheduling.controller.ts:29-54. | work_orders.update broad scope; otherwise resolves assignment schedule IDs using authenticated UUID. Existing reusable schedule route. |
| GET /work-sessions | JWT and work_orders.read or Technician allowance; work-sessions.controller.ts:55-90. | Broad work_orders.update scope; otherwise own sessions by default. A caller assigned to an order may see shared sessions for it. Entity userId is hr.work_sessions.user_id UUID. |
| GET /work-sessions/active?userId=... | JWT + work_orders.read; work-sessions.controller.ts:93-105. Non-broad user can ask for self only. | {activeSession: WorkSession|null}. Client's current list request/parser is incompatible. |
| GET /technician-reports | JWT, scope policy in technician-reports.controller.ts:95-105. | Self scope resolves authenticated identity; broad visibility is permission-based. Existing report/session identifiers support joins. |
| GET /compensation/current?employeeId=... | JWT; controller checks employeeId equals authenticated user UUID (compensation.controller.ts:28-51). | {current: Compensation|null}; optional as-of date. |
| GET /leave?employeeId=... | JWT + leave.read; leave.controller.ts:15-20. | Service applies employeeId/status filter; handler does not enforce self identity. Collection availability is permission-based. |

**Reuse finding:** Existing endpoints satisfy the current source-observed features. No new Backend route is justified. The Attendance windows/today methods have no production callsite.

## 7. Identity Mapping

| Key | Verified meaning | Appropriate use |
|---|---|---|
| JWT sub | core.users.id UUID; JWT guard loads this user and sets request context. | Server-derived identity. |
| /auth/me.user.id | Same canonical user UUID. | Client foreign key when a route explicitly requires it. |
| TeamMember facade id | Current entity maps to core.users; same user UUID, not a separate employee-table identity. | Self TeamMember detail key. |
| WorkAssignment teamMemberId | API name for hr.work_assignments.user_id UUID. | Send authenticated user.id. |
| WorkSession userId | hr.work_sessions.user_id UUID. | Session owner key; distinguish owner from assigned coworker visibility. |
| employeeId | Endpoint-specific foreign key; in reviewed Attendance, Compensation, Leave contracts it is the user UUID. | Use only according to that route’s contract; server must enforce scope. |
| employeeCode | Human-readable employee identifier. | Display/search only, never authorization/join key. |
| Name/email | Profile/display strings. | UI display/search only, never relationship proof. |

Flutter's combined alias/name set conflicts with this verified mapping. If historical data requires legacy aliases, document and handle them explicitly instead of treating all identifiers as equivalent.

## 8. Recommended Shared Team Member Strategy

- Use /auth/me.user.id as the single canonical client identity. Backend derives it from JWT wherever possible.
- Reuse the authenticated user map for values it actually contains: id, display name, contact/profile and employeeCode.
- Request GET /team-members/:user.id only for employment fields absent from /auth/me that the UI currently displays: department, employmentType, startDate. Do not retrieve the directory to find self.
- Keep salary/rate data on /compensation/current?employeeId=<user.id>, a separate self-validated contract.
- Resolve identity once per screen load/account context and pass it to loaders; preserve account-switch/logout invalidation and partial failure handling.
- In Technician flows, query assignments by canonical UUID, join assignments/orders/schedules/sessions/reports by UUID fields, and keep names/code for display only.
- Keep broad TeamMember/payroll/leave collections restricted to screens whose existing Backend permissions support directory/management/approval access.
- Preserve Backend shared session visibility for assigned work orders; distinguish shared operational sessions from caller-owned active session.

## 9. Ordered Flutter Implementation Plan

No implementation was made. Suggested tasks for a future Flutter task:

### A — Technician identity and assignment request (P1)
- **Files:** lib/services/technician_service.dart; related technician service tests; consuming lib/screens/technician_jobs_screen.dart.
- **Current:** unfiltered /work-assignments, mixed UUID/employeeCode/name matching and TeamMember roster resolution.
- **Change:** use authenticated user.id; request /work-assignments?teamMemberId=<user.id>; remove display values from ownership matching. Reuse /work-orders, /work-orders/scheduling, /work-sessions, /technician-reports.
- **Fields/UI:** user UUID; assignment workOrderId/scheduledJobId; session userId; report workSessionId; preserve job cards/history.
- **Risks/tests:** legacy payload compatibility; test self filter, other-user rejection, conflicting employeeCode, UUID joins, empty assignments.

### B — Active session contract (P1)
- **Files:** technician_service.dart, technician job screen and service/widget tests.
- **Current:** /work-sessions/active through list parser, no query.
- **Change:** either remove as redundant after confirming /work-sessions provides all widget state, or call ?userId=<user.id> and parse wrapper activeSession nullable object.
- **Risk/tests:** no active session, 403, malformed body, coworker session, ensuring active status refers to current user.

### C — Remove unnecessary TeamMember list from technician reference loading (P2)
- **Files:** technician_service.dart and tests.
- **Current:** reference cache always reads /team-members, used to resolve caller.
- **Change:** remove that use; keep project/vessel/asset requests only if consumed for actual labels/joins. Use self detail only when another person's profile is demonstrably needed and authorized.
- **Risk/tests:** inspect all reference bundle consumers before changing; assert job labels remain joined by reference UUID and TeamMember collection is not fetched just for identity.

### D — Consolidate Earnings identity resolution (P2)
- **Files:** lib/services/payroll_service.dart, lib/screens/earnings_trial_tab.dart, existing auth/session boundary and tests.
- **Current:** payroll and employment loaders independently call fetchMe(); saved identity loader may call it too.
- **Change:** resolve current user once and pass map/UUID to both loaders. Keep TeamMember detail for department/employmentType/startDate, compensation route for salary/rate/items.
- **Risk/tests:** account switching, partial endpoint failures and clearing stale salary/profile values; assert one auth read per load and correct fields from independent sources.

### E — Preserve Leave and management flows; no change established (P3)
- **Files:** leave service/trial/approval screens and payroll management only if separately approved contract change is undertaken.
- **Current:** self leave sends UUID and locally filters; approver loads permission-authorized collection; payroll management uses employee UUID for edits and employeeCode for search/display.
- **Recommendation:** no required change established by this audit. Client filtering is not authorization. Confirm intended permission grants before any self-scope policy change.
- **Tests:** query UUID correctness, approval view separation, no employeeCode join.

### F — Regression verification
For a future implementation, cover service requests/parsers, widgets, self/broad permission response shapes, logout/account switch, and operational shared sessions with local fixtures. No tests/builds were run for this source-only planning audit.

## 10. Potential Regression Risks

- Legacy fixtures/rows might depend on old identifier aliases; investigate explicit legacy contract before removing them.
- WorkSession read visibility intentionally includes coworker sessions on assigned work orders.
- Broader management access depends on effective Backend permissions; Technician screen's literal-Admin local filter may hide legitimate manager-scope results if that screen is available to managers.
- Removing /team-members from reference loading is safe only after confirming its rows are used nowhere else in the cached bundle.
- Removing /team-members/:id from Earnings would lose employment fields absent from /auth/me.
- Shared auth caching must invalidate across logout/account changes.
- Leave employeeId query is a filter under leave.read, not a self-authorization guarantee.
- Silent conversion of 403/contract errors to empty collections can render a false empty state.

## 11. Unresolved Backend or API Gaps

- No missing Backend route for a current production Flutter use was confirmed.
- Attendance /windows and /today helpers lack current production callsites and matching handlers identified in prior source review; not a current UI gap.
- Leave handler's permission-based broad-read behavior and query filtering are confirmed source facts; whether grants should be narrower depends on role policy and is outside this Flutter-only audit.
- No production user permissions/data were tested; deployed grants and runtime row scope remain unverified.
- No code, test, typecheck or build commands were run because this task requested source audit/planning only.

## 12. Conclusion

Attendance demonstrates the appropriate self-service direction: resolve canonical identity from authenticated /auth/me, let JWT-scoped Backend routes derive the caller where supported, and supply the UUID only to contracts that require it. Current Backend source verifies that TeamMember facade id, WorkAssignment teamMemberId, and WorkSession userId map to that same UUID; employeeCode is display-only.

The highest-priority Flutter follow-up is to scope the Technician assignment request and correct active-session parsing, then remove TeamMember/name/code matching from ownership resolution. Keep the self TeamMember detail call in Earnings because it supplies employment fields missing from /auth/me, while consolidating duplicate auth reads. No new Backend route is justified.
