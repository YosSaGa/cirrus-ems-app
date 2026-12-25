# สถานะงาน Cirrus EMS

อัปเดตล่าสุด: 25 ธันวาคม 2026 (ปล่อย **v1.0.2 Hotfix (Build 2019)** แก้ Office Report ปลดล็อกส่งรายงานอัตโนมัติเมื่อสแกน Leave แล้ว)

ภาพรวมและวิธีรันดู [README.md](README.md) — ไฟล์นี้เป็นแหล่งหลักสำหรับสถานะงาน แยกสิ่งที่มีในโค้ดออกจากสิ่งที่ตรวจบนระบบจริงแล้ว กติกาการทำงานและคำสั่งสำคัญดู [AGENTS.md](AGENTS.md) แนวทาง UI ดู [DESIGN.md](DESIGN.md)

## บันทึกงานวันศุกร์ที่ 25 ธันวาคม 2026

### 17:00–19:00
- **Hotfix `v1.0.2 (Build 2019)` — แก้ `OfficeReportScreen` ติดล็อก `UNLOCKS AFTER CHECK-OUT` ทั้งที่สแกน `Leave` แล้ว (ติดตั้งทั้ง `f7edc900` และ `emulator-5554` + push ครบ 3 repo):**
  - **สาเหตุ:** ทางเข้าจาก `AppQuickDrawer` (หรือหลังอัปเดตแอป) เปิด `const OfficeReportScreen()` โดยไม่ส่ง `hasLeaveCheckout` (default `false`) และหน้านี้ไม่ได้เช็กสถานะสแกน `Leave` ของวันนี้จากเซิร์ฟเวอร์
  - **วิธีแก้:** ปรับ [lib/screens/office_report_screen.dart](lib/screens/office_report_screen.dart) ให้เก็บ state `_hasLeaveCheckout` และเพิ่ม `_detectTodayLeaveCheckout(today)` ตรวจจาก `AttendanceService.getMyScans(...)` (และ fallback `fetchTodayAttendance()`) ใน `_loadInitial()` พร้อมเพิ่ม `didUpdateWidget`
  - เพิ่ม regression test ใน [test/office_report_test.dart](test/office_report_test.dart) และปรับเวอร์ชันเป็น `1.0.2+19` / `currentBuildCode = 2019` ใน [pubspec.yaml](pubspec.yaml), [lib/services/app_update_service.dart](lib/services/app_update_service.dart), [README.md](README.md), [CHANGELOG.md](CHANGELOG.md)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/office_report_test.dart test/office_pending_checkout_test.dart test/app_update_service_test.dart` ผ่านครบ **23/23 ข้อ**, บิลด์ Android Release split-per-abi สำเร็จ (`arm64-v8a` `27245938` bytes / sha256 `4881f2ff2a5f615150a78317e90710a37872b34b41587fa2404953a0dc02221e`, `armeabi-v7a` `25458658` bytes / sha256 `99d6df74abe313dd7453a729f6ee7f5faea3963f6c8006ba4824454f68ae3282`, `x86_64` 27.4 MB), ติดตั้งเปิดบนทั้ง **`f7edc900`** และ **`emulator-5554`** แล้ว, บิลด์ Flutter Web `--wasm` สำเร็จ (136.8s) และ push ขึ้นครบทั้ง 3 repo (`cirrus-ems-app`, `atten-web`, `atten_install`)
- **ปล่อยแพทช์ `v1.0.2 (Build 2018)` ขึ้นครบทั้ง 3 repo (`cirrus-ems-app`, `atten-web`, `atten_install`) แบบบังคับอัปเดต (`mandatory: true`, `enforceLatestVersion: true`, Production API):**
  - ปรับเลขเวอร์ชันเป็น `1.0.2+18` / `currentBuildCode = 2018` ใน [pubspec.yaml](pubspec.yaml), [lib/services/app_update_service.dart](lib/services/app_update_service.dart), [lib/screens/settings_screen.dart](lib/screens/settings_screen.dart), [lib/data/technician_manual_data.dart](lib/data/technician_manual_data.dart), [README.md](README.md) และ [CHANGELOG.md](CHANGELOG.md)
  - รวมงานทั้งหมดตั้งแต่ Build 2017: `LeadTeamMonitorScreen` (แบ่งหน้า 5 งาน), คู่มือช่างในแอปเน้นรูป + PDF 12 หน้า, ตัดจบงานข้ามคืน 2 จังหวะ (`05:00`/`07:00`), `TechnicianReportDetailScreen`, เพิ่มลิมิตรูปเป็นขั้นต่ำ 4 / สูงสุด 50 + pop-up โหลดรูปเต็มจังหวะ, กรองงานที่ถูกลบ/กำพร้า/Project ที่ยกเลิก, แจ้งเตือนงานใหม่ 3 ปุ่ม + รายงานตีกลับนอกแอป, ลบแถบเหลืองระหว่างวัน และบังคับอัปเดตเวอร์ชันล่าสุด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), ชุดเทสต์หลัก 6 ไฟล์ผ่านครบ **72/72 ข้อ**, บิลด์ Android Release split-per-abi สำเร็จ (`arm64-v8a` `27245938` bytes / sha256 `6be759f3cb6ded8e9e5e37b63e76dfe3cca253f1acabbd9ed58821907e168229`, `armeabi-v7a` `25458658` bytes / sha256 `f0886709f12bf401d3f596a6a6affe12f4632100378126223f65f2c71a5fd284`, `x86_64` 27.4 MB ติดตั้งเปิดบน `emulator-5554` แล้ว), บิลด์ Flutter Web Release `--wasm` สำเร็จ (149.7s) และเตรียม push ขึ้นครบทั้ง 3 repo (`cirrus-ems-app`, `atten-web`, `atten_install`)
- **สลับกลับไปใช้ Production API หลัก (`https://api.cirrusgroupworkspace.com/api/v1/ems` · ติดตั้งเฉพาะ `emulator-5554` · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ [.env](.env): ตั้ง `API_BASE_URL_ANDROID` และ `API_BASE_URL_IOS` กลับเป็น `https://api.cirrusgroupworkspace.com/api/v1/ems` (เท่ากับ `API_BASE_URL_WEB`)
  - ปรับ [android/app/src/main/AndroidManifest.xml](android/app/src/main/AndroidManifest.xml): คืนค่า `android:usesCleartextTraffic="false"`
  - **ผลตรวจ:** `git diff .env android/app/src/main/AndroidManifest.xml` ว่างทั้งสองไฟล์, ไม่พบ `192.168.1.13` ฝังใน `lib/` หรือ `android/app/src/main/kotlin/`, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.3 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*

### 15:00–17:00
- **เพิ่มลิมิตรูปภาพรายงานเป็นสูงสุด 50 รูป (ขั้นต่ำ 4 รูปเท่าเดิม) + Pop-up กำลังโหลดรูปครอบคลุมทุกช่วงที่อาจหน่วง (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart): เพิ่ม `_maxPhotos` จาก `20` เป็น `50` (คง `_minPhotos = 4`), เปิด `_showPhotoLoadingDialog` ทันทีตั้งแต่ก่อนเรียก `ImagePicker` / `debugPickGalleryPhotosOverride` และครอบคลุม `_addPhoto()`, `_handleWebPickedPhotos()` (`WebPhotoPickerOverlay`), รวม `setState` ใน `_attachPickedPhotos()` ให้ทำครั้งเดียวหลังบันทึกรูปครบ และรอ `endOfFrame` (พร้อม timeout 200ms กันค้าง) ก่อนปิด dialog
  - ปรับ [lib/screens/technician_history_screen.dart](lib/screens/technician_history_screen.dart): เพิ่ม `maxWorkPhotos` เป็น `50` ในหน้าแก้ไขรายงานตีกลับ, ใส่ `cacheWidth: 240` ให้ thumbnail, เปิด `revision-photo-loading-dialog` ตั้งแต่ก่อนเรียก `ImagePicker().pickImage(...)` และรอ `endOfFrame` (พร้อม timeout 120ms) ก่อนปิดใน `finally`
  - อัปเดตข้อความคู่มือช่างใน [lib/data/technician_manual_data.dart](lib/data/technician_manual_data.dart) จาก `20` เป็น `50` รูป (`0/50 · MIN 4`)
  - อัปเดต/เพิ่มเทสต์ใน [test/technician_attendance_test.dart](test/technician_attendance_test.dart) (`caps at 50` + เทสต์ยืนยัน loading dialog ขึ้นทันทีและปิดสะอาดเมื่อโหลดเสร็จ) และ [test/report_revision_test.dart](test/report_revision_test.dart) (`Photos (3/50)`)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ `adding a photo preserves both existing photos even when previews fail` ค้างตอน `pumpAndSettle()` เพราะ `await WidgetsBinding.instance.endOfFrame` ไม่จบใน `tester.runAsync` → ใส่ `.timeout(const Duration(milliseconds: 120/200), onTimeout: () {})` ทั้งสองหน้าเพื่อกันค้างทั้งในเทสต์และตอนแอปถูกสลับไปเบื้องหลัง
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart test/technician_multi_job_test.dart test/technician_manual_test.dart` ผ่านครบ **127/127 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.3 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ตัดงานที่ถูกลบ/soft-delete/กำพร้า (`JOB`) ออกจากทั้ง `TODAY'S WORK SESSIONS` และ `Job & Report History` (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ `TechnicianService._getMyJobsFromNestApi()` ([lib/services/technician_service.dart](lib/services/technician_service.dart)): กรอง session ของงานที่ถูกลบ/ยกเลิก/กำพร้าออกจาก `todaySessions` และลบออกเมื่อ `isCancelledOrDeleted == true`
  - ปรับ `TechnicianService._getHistoryFromNestApi()` ([lib/services/technician_service.dart](lib/services/technician_service.dart)): ตัด session ที่ `scheduled`/`wo` ถูก soft-delete หรือถูกถอด FK (`scheduledId == null && woId == null`) โดยยังคงเก็บรายการที่มี ID จริงไว้เมื่อ API lookup ล่มชั่วคราว
  - เพิ่ม unit tests 2 ข้อใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart) และอัปเดต expectation ใน [test/technician_attendance_test.dart](test/technician_attendance_test.dart) (`unlinked completed session` → `todaySessions` ว่าง)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **111/111 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.3 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **เข้มการตรวจอัปเดตแบบบังคับอัปเดตเวอร์ชันล่าสุดทุกครั้ง (`enforceLatestVersion = true` — Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ [lib/services/app_update_service.dart](lib/services/app_update_service.dart): เพิ่ม `enforceLatestVersion = true` บังคับ `mandatory = true` เสมอเมื่อมี `versionCode` ใหม่กว่า (แม้ฝั่ง `version.json` ส่ง `mandatory: false`), ห้ามข้ามด้วย `dismissedVersionCode`, ลด cooldown เป็น 2 นาที และส่ง header `Cache-Control: no-cache, no-store` / `Pragma: no-cache`
  - ปรับ [lib/screens/splash_screen.dart](lib/screens/splash_screen.dart) และ [lib/screens/main_shell.dart](lib/screens/main_shell.dart) ให้เช็กอัปเดตด้วย `force: true` ทุกครั้งที่เปิดแอปและสลับกลับเข้าแอป (`resumed`)
  - ปรับ [lib/widgets/app_update_dialog.dart](lib/widgets/app_update_dialog.dart) แสดงหัวข้อ **`บังคับอัปเดตเวอร์ชันล่าสุด` (`Update Required`)** พร้อมกล่องคำอธิบาย, ซ่อนปุ่ม `ภายหลัง`, และบล็อกการปิด/กดย้อนกลับจนกว่าจะอัปเดตสำเร็จ
  - เพิ่มเทสต์ใน [test/app_update_service_test.dart](test/app_update_service_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/app_update_service_test.dart test/splash_screen_test.dart` ผ่านครบ **17/17 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ระบบตัดจบงานข้ามคืน 2 จังหวะอัตโนมัติ (`05:00 น.` ตัดจบงาน → `07:00 น.` ตัดจบรายงาน · ทำงานทั้งในแอปและเบื้องหลัง Android · Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - **โมเดล ([lib/models/technician_models.dart](lib/models/technician_models.dart)):** เพิ่ม `isPastFiveAmCutoff()` (`05:00 น.` วันถัดไปเวลาไทย UTC+7), `isPastSevenAmReportCutoff()` (`07:00 น.` วันถัดไป), `autoClosedSessions`, และ `overdueAutoSubmittedSessions` ใน `TechnicianDashboardData`
  - **Service ([lib/services/technician_service.dart](lib/services/technician_service.dart)):**
    - **05:00 น.:** หากยังมีงาน `ON SITE`/พักค้าง ระบบตัดจบงานอัตโนมัติเป็น `in_progress` แล้วย้ายเข้ารอส่งรายงาน (ให้เวลาเขียนรายงาน 2 ชม.)
    - **07:00 น.:** หากยังไม่ส่งรายงาน ระบบส่งบันทึกปิดรายงานอัตโนมัติ (`POST /technician-reports` พร้อมระบุเหตุผลเกินกำหนด 07:00 น. และรูปลงเวลาที่มี) แล้วย้ายเข้า `overdueAutoSubmittedSessions`
  - **UI ([lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart)):** เมื่อเลย `05:00 น.` แจ้งเตือนและเด้งเปิดหน้าเขียน `Work Report` ทันที; เมื่อเลย `07:00 น.` เด้ง `AlertDialog` (`overdue-report-auto-closed-dialog`) แจ้งชัดเจนว่า **"โดนตัดจบงาน / ส่งรายงานไม่ได้ — เหตุผล: เกินกำหนดส่งรายงาน 07:00 น. ของวันถัดไป"**
  - **Android Background ([NewJobPollReceiver.kt](android/app/src/main/kotlin/com/cirrusgroup/ems/NewJobPollReceiver.kt)):** เช็กเบื้องหลังทุก 2 นาทีแม้ปิดแอปอยู่ ทำครบทั้งตัดจบงาน `05:00 น.` (ปิดตัวจับเวลา `4101` + แจ้งเตือน channel `cirrus_auto_checkout_v1`, ID `4105`) และปิดรายงานอัตโนมัติ `07:00 น.`
  - เพิ่ม unit tests ครบทั้ง 2 จังหวะใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **109/109 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.3 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **แบ่งหน้าละ 5 งาน (`Prev` / `Next`) + รีดีไซน์การ์ด `Team Monitor (Lead)` แบบ Work-Ticket 3 จุดสายตา (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - อ้างอิงแนวทาง **`oil-ui`**, **`ui-ux-pro-max`**, และ **21st.dev `Task Progress Card` (id 47838)** ปรับ [lib/screens/lead_team_monitor_screen.dart](lib/screens/lead_team_monitor_screen.dart):
    - เพิ่ม pagination หน้าละ **5 งาน** (`_buildPaginatedJobs` + `_buildPaginationBar`: ปุ่ม `Prev` / `Next` ขนาด `44px`, ตัวนับ `X / Y` และช่วงรายการ `1–5 / 9`, เลื่อนกลับขึ้นบนสุดอัตโนมัติ, รีเซ็ตหน้าเมื่อค้นหา/กรอง/รีเฟรช)
    - ออกแบบการ์ดใหม่ 3 จุดสายตา: **(1) แถบหัวสีอ่อนตามสถานะ** วาง `CircleAvatar` `34px` + ชื่อช่างตัวหนา `15px` (ซ้าย) และ `StatusChip` (ขวา); **(2) กลางการ์ด** รหัสงาน `17px w900` + ชื่องาน + เรือ คู่ตัวเลข **`%` ใหญ่ `22px`** (tabular) และหลอดความคืบหน้าหนา `8px`; **(3) ท้ายการ์ด** สถานะรายงาน + ปุ่ม **`View Report ›`** สี Deep Navy
  - เพิ่ม widget test ทดสอบ pagination 7 งาน (หน้า 1 แสดง 5 งาน / หน้า 2 แสดง 2 งาน) ใน [test/lead_team_monitor_test.dart](test/lead_team_monitor_test.dart)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์รอบแรกพบ `BoxConstraints forces an infinite width` บนปุ่ม `Prev`/`Next` จาก global button theme → กำหนด `minimumSize: const Size(0, 44)` ทั้งสองปุ่มจนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/lead_team_monitor_test.dart` ผ่านครบ **5/5 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ปรับคู่มือในแอปเป็นแบบเน้นรูปใหญ่ (`_VisualManualStepCard`) + ทำให้ชื่อช่างเด่นและดึงชื่อจริงบน `LeadTeamMonitorScreen` (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - **คู่มือในแอปเน้นรูปภาพ ([lib/screens/technician_manual_screen.dart](lib/screens/technician_manual_screen.dart)):** เปลี่ยน `_stepCard` เป็น `_VisualManualStepCard` ใช้ `PageView.builder` สูง `400px` ปัดซ้าย/ขวาได้พร้อมตัวนับ `1 / N`, จุดบอกหน้า, ปุ่มแตะซูม, คำบรรยายสั้นๆ และซ่อนรายละเอียดเพิ่มเติมไว้ใต้ปุ่ม **`ดูรายละเอียดเพิ่มเติม`** (ไฟล์ PDF และ `technician_manual_pdf_builder.dart` คงเดิมไม่เปลี่ยน)
  - **ชื่อช่างเด่นและแม่นยำบน `Team Monitor (Lead)`:** ปรับ `TechnicianService.getLeadTeamOverview()` ([lib/services/technician_service.dart](lib/services/technician_service.dart)) ให้ดึง `/team-members` เพื่อแปลง `userId` เป็นชื่อจริง + fallback จากชื่อท้ายหัวข้องาน (`— Arthur`) กันขึ้น `Technician` หรือ `Unassigned`; ปรับ `_buildJobCard`/`_crewChip` ([lib/screens/lead_team_monitor_screen.dart](lib/screens/lead_team_monitor_screen.dart)) ย้ายป้าย Avatar `28px` + ชื่อตัวหนา `14.5px` มาไว้เด่นใต้รหัสงาน
  - เพิ่มเทสต์ตรวจการ resolve ชื่อจริงจาก `/team-members` ใน [test/lead_team_monitor_test.dart](test/lead_team_monitor_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/lead_team_monitor_test.dart test/technician_manual_test.dart` ผ่านครบ **6/6 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **สร้างหน้าติดตามงานทีมช่างสำหรับหัวหน้าช่าง (`LeadTeamMonitorScreen` — Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - เพิ่ม `AuthService.hasLeadTechnicianRole()` / `isLeadTechnician()` ใน [lib/services/auth_service.dart](lib/services/auth_service.dart) (`Lead Technician` / `Admin`) และเปิดสิทธิ์ดูทุกคน (`All Technicians`) ใน `TechnicianService.getHistory()`
  - สร้าง [lib/models/lead_team_models.dart](lib/models/lead_team_models.dart) (`LeadReportState`, `LeadTeamJobProgress`, `LeadTeamMemberStatus`, `LeadTeamOverviewData`) และเพิ่ม `TechnicianService.getLeadTeamOverview()` ใน [lib/services/technician_service.dart](lib/services/technician_service.dart) ดึง `/work-orders`, `/work-orders/scheduling`, `/work-assignments`, `/work-sessions`, `/technician-reports`, `/projects` พร้อมคำนวณ `%` ความคืบหน้าและแยกสถานะทีม
  - สร้าง [lib/screens/lead_team_monitor_screen.dart](lib/screens/lead_team_monitor_screen.dart) (`LeadTeamMonitorScreen`) ดีไซน์ `LEAD COMMAND` พร้อมวงแหวนความคืบหน้ารวม `%`, ปุ่ม KPI กดกรองได้ 4 ตัว (`ON SITE`, `รอรายงาน`, `ส่งแล้ว`, `ตีกลับ`), แท็บสลับ **`Jobs` / `Crew`**, การ์ดงานพร้อมหลอด `%` + รายชื่อช่างสด, และปุ่ม **`ดูรายงาน`** เปิดเข้า `TechnicianReportDetailScreen`; เชื่อมทางเข้าไว้ใน [lib/widgets/app_quick_drawer.dart](lib/widgets/app_quick_drawer.dart) และ [lib/screens/settings_screen.dart](lib/screens/settings_screen.dart)
  - เพิ่มเทสต์ใน [test/lead_team_monitor_test.dart](test/lead_team_monitor_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/lead_team_monitor_test.dart test/auth_service_test.dart test/settings_screen_test.dart` ผ่านครบ **44/44 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 26.0 MB, `x86_64` 27.4 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(อัปเดต `PROJECT_STRUCTURE.md` แล้ว และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **เพิ่มการรองรับ role `Lead Technician` ในระบบสิทธิ์ `AuthService` (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ `AuthService.hasTechnicianRole()` ใน [lib/services/auth_service.dart](lib/services/auth_service.dart) ให้รองรับ `'Lead Technician'`, `'lead_technician'`, `'lead-technician'` (case-insensitive) นอกเหนือจาก `'Technician'` เพื่อให้บัญชีหัวหน้าช่างเข้าแท็บ `Technician`, ประวัติงาน, คู่มือช่าง และแจ้งเตือนงานใหม่ได้อัตโนมัติ พร้อมให้ `hasTechnicianHistoryAccess()` เรียกใช้ `hasTechnicianRole()` ร่วมกับ `'admin'`
  - เพิ่ม unit test 2 ข้อใน [test/auth_service_test.dart](test/auth_service_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/auth_service_test.dart` ผ่านครบ **28/28 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 25.8 MB, `x86_64` 27.3 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*

### 13:00–15:00
- **จัดทำคู่มือการใช้งานช่างแบบละเอียด (ทั้งฉบับ PDF และในแอป `TechnicianManualScreen`) โดยใช้ภาพจริงครบ 26 ภาพจาก `C:\Users\yossa\OneDrive\รูปภาพ\doc` (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - คัดลอกภาพหน้าจอจริง 26 ภาพเข้า [assets/manual/](assets/manual/) (`step_01.png`–`step_26.png`) และลงทะเบียนใน [pubspec.yaml](pubspec.yaml)
  - สร้าง [lib/data/technician_manual_data.dart](lib/data/technician_manual_data.dart) รวมเนื้อหา 6 บท (1. รับงาน, 2. เริ่มงาน/ถ่ายเซลฟี่, 3. จบงาน, 4. ส่งรายงาน, 5. ประวัติ/ดูรายละเอียดรายงาน, 6. เคสพิเศษ: ลืมสแกนเช้า, พักเที่ยงระหว่างทำงาน, หลายงานพร้อมกัน/End All Jobs, งานล่วงหน้า, รายงานตีกลับ) ใช้เป็นแหล่งข้อมูลเดียวทั้งในแอปและ PDF
  - สร้าง [lib/services/technician_manual_pdf_builder.dart](lib/services/technician_manual_pdf_builder.dart) ใช้ `Sarabun` + โลโก้ Cirrus สร้าง PDF 12 หน้า (ปก + สารบัญ + Quick Workflow + 1 ขั้นตอนต่อ 1 หน้าภาพคมชัด + บทเคสพิเศษ) บันทึกไว้ที่ `C:\Users\yossa\OneDrive\รูปภาพ\doc\Cirrus_EMS_Technician_Manual.pdf` และรองรับปุ่มดาวน์โหลด PDF ในแอปผ่าน `FileDownloadService`
  - สร้าง [lib/screens/technician_manual_screen.dart](lib/screens/technician_manual_screen.dart) (`TechnicianManualScreen`) มีปุ่มดาวน์โหลด PDF, ชิปกรองบท, การ์ดแต่ละขั้นตอน, ภาพประกอบแตะซูมเต็มจอ (`_ManualPhotoViewer`), และเชื่อมทางเข้าไว้ที่ [lib/widgets/app_quick_drawer.dart](lib/widgets/app_quick_drawer.dart), [lib/screens/settings_screen.dart](lib/screens/settings_screen.dart) และ [lib/screens/help_faq_screen.dart](lib/screens/help_faq_screen.dart)
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) `BorderRadius.circular(999)` ใน `package:pdf` ทำให้พื้นหลังป้ายบวมทับหน้า PDF → เปลี่ยนเป็น `5–6px` และจัด 1 ขั้นตอนต่อ 1 หน้าจนสวยคมชัดทั้ง 12 หน้า; (2) ฟอนต์ `Sarabun` ไม่มี `⇄` และ `☰` → เปลี่ยนเป็นข้อความปกติ; (3) `app_quick_drawer.dart` ไม่มี `_DrawerDivider` → เปลี่ยนเป็น `_itemDivider()`; (4) แถบชิปบทแบบ `ListView` แนวนอนทำให้เทสต์หาปุ่มบทที่ 6 ไม่เจอ → เปลี่ยนเป็น `SingleChildScrollView` + `Row`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_manual_test.dart test/settings_screen_test.dart` ผ่านครบ **15/15 ข้อ**, ตรวจภาพ PDF จริงครบทุกบทเรียบร้อย, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 24.2 MB, `arm64-v8a` 25.8 MB, `x86_64` 27.3 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(อัปเดต `PROJECT_STRUCTURE.md` แล้ว และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*

### 10:00–12:00
- **นำแถบเหลือง `_AttendanceWindowJumpBanner` (`GO TO SCAN`) ออกจากแท็บ `Technician` (12:54 · Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ Build 2017, `f7edc900` และไม่ commit/push):**
  - ลบตัวแปร/พารามิเตอร์ `dueAttendanceWindowCode` ออกจาก [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) และ [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) พร้อมลบ `attendanceJumpBanner` และคลาส `_AttendanceWindowJumpBanner` ทั้งหมด เพื่อไม่ให้ขึ้นเตือนสแกนระหว่างวันบนหน้า `Technician` (ลงเวลาเช้าครั้งเดียวก็รับงานได้ตามปกติ ส่วนแท็บ `Attendance` ยังมีรอบสแกน 4 เวลาและจุดแดงตามเดิม)
  - ปรับเทสต์ใน [test/technician_attendance_test.dart](test/technician_attendance_test.dart) ให้ยืนยันว่า `TechnicianJobActionZone` ไม่แสดง `technician-attendance-window-banner` / `technician-attendance-window-jump-button` และยังแสดง `END JOB` ตามปกติ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_attendance_test.dart test/technician_multi_job_test.dart` ผ่านครบ **102/102 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 22.0 MB, `arm64-v8a` 23.7 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **เพิ่มหน้ารายละเอียดรายงานฉบับเต็ม (`TechnicianReportDetailScreen`) + ตัวดูรูปเต็มจอในประวัติงานช่าง + แก้เวลาเป็น UTC+7 และกันล้นจอ (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - เพิ่ม `photoUrls` ใน `TechnicianHistoryItem` ([lib/models/technician_models.dart](lib/models/technician_models.dart)) และดึง URL รูปจาก `rep['photos']` ใน `TechnicianService.getHistory()` ([lib/services/technician_service.dart](lib/services/technician_service.dart))
  - ปรับ [lib/screens/technician_history_screen.dart](lib/screens/technician_history_screen.dart): ยกเลิกการกางข้อความใน card เดิมเปลี่ยนเป็นแตะแล้วเปิด **`TechnicianReportDetailScreen`** (`Key('report-detail-screen')`) แสดงหัวข้อรายงาน, สถานะ, รหัส/ชื่องาน, ช่วงเวลาไทย UTC+7, ระยะเวลา, GPS, ช่าง, ข้อความที่ส่ง (`WORK DETAILS`, `PROBLEMS / ISSUES`, `NEXT STEPS` แบบ `SelectableText`), กริดรูปภาพ 2 คอลัมน์พร้อม Authorization header และปุ่มดูรูปเต็มจอ `_FullScreenReportPhotoViewer` (`PageView` + `InteractiveViewer` ซูมได้), พร้อมปุ่มแก้ไขฉบับร่างสำหรับ `draft` ของตัวเอง; ปรับ `_fmtDateTime`/`_fmtTime` ของหน้าประวัติและหน้ารายละเอียดเป็นเวลาไทย UTC+7
  - **ปัญหาที่พบและวิธีแก้ไข:** เพิ่ม widget test ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart) แล้วพบ `RenderFlex overflowed by 23 pixels` ใน `Row` รหัสงานของการ์ดประวัติงานเมื่อจอแคบ → ห่อ `Text(item.jobCode)` ด้วย `Flexible` + `TextOverflow.ellipsis` จนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **119/119 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 22.0 MB, `arm64-v8a` 23.7 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ตรวจจับ Project ที่ถูกลบ/ยกเลิกสำหรับทั้ง `work_order`, `scheduled_job` และ active session (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ [lib/services/technician_service.dart](lib/services/technician_service.dart): เปลี่ยน `deletedProjectIds` เป็น `deletedOrCancelledProjectIds` (จับ `deletedAt` และ `status: cancelled/canceled` โดย **ไม่** ล็อก `planning` หรือ `completed`), กรอง `work_order` ที่ผูกกับโปรเจกต์ดังกล่าวออก (`orphanedOrderIds`), เก็บ `sessionProjectIdBySessionId`, และเพิ่มการเช็ก `GET /projects/:id` ยืนยันตรงๆ เมื่อ `projectId` หายจาก `/projects` (hard-delete) เพื่อกันพลาดกรณี `/projects` โหลดมาไม่ครบหรือ API/DB ล่มชั่วคราว (`5xx`/`401`/`403`/timeout/JSON error จะไม่ปิดงานมั่ว)
  - เพิ่มเทสต์ครอบคลุมทั้ง 5 สถานะโปรเจกต์ (`cancelled`, soft-delete, hard-delete, `planning`, `completed`) ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **105/105 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.9 MB, `arm64-v8a` 23.7 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **แยกถ่ายรูปจบงานทีละงานใน `End All Jobs` + Pop-up `กำลังโหลดรูป...` ตอนแนปรูป (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - **ถ่ายรูปจบงานแยกทีละงาน:** เพิ่ม `titleLabel` ใน `AttendanceCameraScreen` ([lib/screens/attendance_camera_screen.dart](lib/screens/attendance_camera_screen.dart)) แสดง `1/N · WO-...` บนแถบกล้อง; ปรับ `_technicianCheckOutAll()` ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ให้วนเปิดกล้องถ่ายรูปแยกต่อใบงานครบก่อนเริ่มปิดงาน (ยกเลิกกลางคันจะไม่ปิดงานค้างครึ่งเดียว) อัปโหลดแยกด้วย `Uuid().v4()` บันทึก `checkOutSelfieStorageKey` แยกต่อใบงาน พร้อมอัปเดตสถานะใน pop-up โหลด (`กำลังอัปโหลดรูป i/N` → `กำลังจบงาน i/N` → `กำลังเตรียมหน้ารายงาน...`)
  - **Pop-up `กำลังโหลดรูป...` ตอนแนปรูป:** เพิ่ม `_showPhotoLoadingDialog` (`report-photo-loading-dialog`) ใน [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart) ระหว่างอ่าน/บันทึกรูปจากคลังและรูปที่ถ่ายใหม่ (`กำลังโหลดรูป i/N...` → `กำลังบันทึกรูป i/N...`) และเพิ่ม pop-up `กำลังโหลดรูป...` ระหว่างอ่านไฟล์รูปในหน้าแก้ไขรายงานตีกลับ ([lib/screens/technician_history_screen.dart](lib/screens/technician_history_screen.dart))
  - **ปัญหาที่พบและวิธีแก้ไข:** รอบแรก `flutter analyze` พบ `undefined_method` สำหรับ `unawaited` ใน `technician_history_screen.dart` และ `prefer_conditional_assignment` ใน `technician_report_screen.dart` → เพิ่ม `import 'dart:async';` และเปลี่ยนเป็น `??=` จนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation `info`), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/report_revision_test.dart test/new_job_alerts_test.dart` ผ่านครบ **124/124 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.9 MB, `arm64-v8a` 23.7 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ปรับ pop-up แจ้งงานเป็น 3 ปุ่ม (`ดูงานนี้` / `รับทราบ` / `ภายหลัง`) + กันเด้งซ้ำตอน `ON SITE` (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - เพิ่ม `NewJobPopupAction` (`viewJob`, `acknowledge`, `later`) และ `showNewJobPopupDialogWithAction()` ใน [lib/widgets/new_job_popup_dialog.dart](lib/widgets/new_job_popup_dialog.dart) จัดวางเป็นปุ่มหลักเต็มความกว้าง **`ดูงานนี้`** และปุ่มรองคู่ **`รับทราบ`** / **`ภายหลัง`** (คง wrapper `showNewJobPopupDialog()` เพื่อความเข้ากันได้ย้อนหลัง)
  - เพิ่ม `loadDismissedReviewIds`, `markReviewDismissed` และ `pruneDismissedReviewIds` ใน [lib/services/new_job_tracker.dart](lib/services/new_job_tracker.dart) (`ems.dismissedReviewJobIds.<userId>` ใน `SharedPreferences`) เพื่อจำเฉพาะงานที่กด **`ดูงานนี้`** หรือ **`รับทราบ`** ส่วน **`ภายหลัง`** จะเตือนซ้ำเมื่อกลับเข้าแอปตอนว่าง และปรับ `_checkAvailableJobs()` ใน [lib/screens/main_shell.dart](lib/screens/main_shell.dart) ให้ไม่เด้ง pop-up รบกวนตอนมีงาน `ON SITE` (`hasActiveSession == true`) พร้อมเชื่อมใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์เดิมใน [test/new_job_alerts_test.dart](test/new_job_alerts_test.dart) คาดหวังให้กด `Later` แล้วไม่ถูกจำถาวร (แต่ไม่มีปุ่ม `Acknowledge`) → อัปเดตเทสต์ตรวจครบทั้ง 3 ปุ่ม, ยืนยันว่า `Acknowledge` เงียบงานเดิมจนกว่าจะมีงานใหม่ และเพิ่มเทสต์เคส `hasActiveSession == true` ไม่เด้ง pop-up
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK deprecation / `use_build_context_synchronously` `info`), `flutter test test/new_job_alerts_test.dart test/technician_multi_job_test.dart test/report_revision_test.dart` ผ่านครบ **42/42 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.9 MB, `arm64-v8a` 23.6 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ซ่อนปุ่มรับงานซ้ำในหน้า Detail + แจ้งเตือนรายงานตีกลับนอกแอป + Pop-up โหลดตอนจบงาน (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - **ซ่อนปุ่ม `SELECT THIS JOB FOR CHECK-IN` บนงานที่กำลังทำอยู่:** เพิ่ม `isActive` ใน `TechnicianJobDetailScreen` ([lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart)) ส่ง `widget.activeJobIds.contains(job.id)` จาก `_openDetail` และแสดงแถบ **`กำลังปฏิบัติงานนี้อยู่แล้ว — ไม่ต้องกดรับงานซ้ำ`** (`job-already-active-banner`) แทน; เพิ่ม assertion ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart)
  - **แจ้งเตือนรายงานตีกลับนอกแอป (Heads-up notification):** เพิ่มการ poll `GET /technician-reports` ใน [NewJobPollReceiver.kt](android/app/src/main/kotlin/com/cirrusgroup/ems/NewJobPollReceiver.kt) แยก channel `cirrus_returned_reports_v1` (`IMPORTANCE_HIGH`, notification ID `4104`, รองรับหลังปิดแอปและ `BOOT_COMPLETED`), เพิ่ม `showReturnedReportAlert` / `syncReturnedReportMarkers` ใน [MainActivity.kt](android/app/src/main/kotlin/com/cirrusgroup/ems/MainActivity.kt) และ [lib/services/work_timer_notification_service.dart](lib/services/work_timer_notification_service.dart), พร้อมซิงค์ marker `reportId:updatedAt` จาก [lib/screens/main_shell.dart](lib/screens/main_shell.dart) และ [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart)
  - **Pop-up โหลดตอนจบงาน:** เพิ่ม `_showCheckoutLoadingDialog` (`checkout-loading-dialog`) ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) สำหรับทั้ง `_technicianCheckOut` และ `_technicianCheckOutAll` อัปเดตสถานะสดทีละขั้น (`กำลังอัปโหลดรูปภาพ...` → `กำลังบันทึกพิกัด GPS และจบงาน...` → `กำลังเปิด/เตรียมหน้ารายงาน...`) และปิดอัตโนมัติใน `finally`
  - **ปัญหาที่พบและวิธีแก้ไข:** รอบแรก `flutter analyze` แจ้ง `const_with_non_constant_argument` ที่ `SizedBox` รอบ `CircularProgressIndicator(color: AppColors.secondary)` → เอา `const` ออกจนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/report_revision_test.dart test/new_job_alerts_test.dart` ผ่านครบ **123/123 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **ปรับ `isUpcoming()` ให้เช็กทั้งวันและเวลา (ชั่วโมง:นาที) ตามเวลาไทย UTC+7 (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ปรับ `TechnicianJob.isUpcoming({now})` ใน [lib/models/technician_models.dart](lib/models/technician_models.dart): เมื่อ `scheduleStart` มีเวลา (`HH:mm`) ให้เทียบทั้งวันและเวลา (รองรับ UTC `Z`, `+07:00`, และเวลาแบบไม่ระบุโซน) ทำให้งานวันเดียวกันที่ยังไม่ถึงเวลาเริ่มกะยังถูกล็อกกดเริ่มไม่ได้จนกว่าจะถึงเวลาหรือเลยไปแล้ว ส่วนงานที่มีแค่วันที่ยังคงเช็กเฉพาะวันที่
  - ปรับข้อความใต้การ์ดงานล่วงหน้าใน [lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart) จาก *"มีงานนี้รอทำในวันถัดไป"* เป็น *"เปิดให้เริ่มเมื่อถึงเวลากำหนด"* ให้ตรงทั้งงานวันเดียวกันและวันถัดไป และเพิ่ม unit test ครอบคลุมทั้ง 5 รูปแบบเวลาใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/new_job_alerts_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart test/notifications_and_schedule_test.dart` ผ่านครบ **115/115 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)*
- **แก้แจ้งเตือนงานใหม่ไม่เด้ง (ทั้งงานในโปรเจกต์และงานที่ยังไม่ถึงกำหนด · Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ตรวจด้วยไอดี `Arthur123za` พบ 2 สาเหตุ: (1) `WO-000028` อยู่ใน `GET /projects/:projectId/work-orders` (ไม่อยู่ใน `/work-orders` ด้านบน) และโปรเจกต์ `S/Y Ohana` มีสถานะ `completed` ทำให้ตัวกรอง orphan ตัด `WO-000028-A-CU41` ทิ้ง; (2) `NewJobTracker` และ `NotificationHistoryStore` กรองด้วย `isSelectableForCheckIn` จึงไม่แจ้งเตือนงานอนาคต (`isUpcoming`)
  - ปรับ [lib/services/technician_service.dart](lib/services/technician_service.dart): เช็ก `GET /projects/:projectId/work-orders` จริงสำหรับ project ID ของ `scheduled_jobs` แทนการเทียบกับ `/work-orders` ด้านบน และลบเงื่อนไขตัดงานจากสถานะโปรเจกต์ `completed` (คงเฉพาะ soft-deleted `deletedAt`)
  - เพิ่ม `TechnicianJob.isAssignedOpenJob` ใน [lib/models/technician_models.dart](lib/models/technician_models.dart) และเปลี่ยนไปใช้ใน [lib/services/new_job_tracker.dart](lib/services/new_job_tracker.dart) และ [lib/services/notification_history_store.dart](lib/services/notification_history_store.dart) ให้แจ้งเตือนทันทีที่ได้รับงานใหม่ไม่ว่าจะถึงเวลาแล้วหรือไม่
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/new_job_alerts_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **109/109 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว
- **ตัดงานกำพร้าที่ลบแม่ Work Order บน `ship-repair-system` + แสดงเฉพาะรูปที่มีจริงในหน้ารายงาน (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่ commit/push):**
  - ตรวจข้อมูลจริงด้วยไอดี `Arthur123za` บน `192.168.1.13:3000`: `WO-000028`/`WO-000025` ถูกลบจาก `/work-orders` แล้ว (และ `deleteDispatchesByWorkOrderId` ใน `ship-repair-system/src/api/technician-dispatches.ts` เป็นฟังก์ชันว่าง) ทำให้ `scheduled_jobs` ลูก 4 กะและ `work_assignments` ยังค้างอยู่
  - ปรับ [lib/services/technician_service.dart](lib/services/technician_service.dart): เพิ่ม `_isSoftDeleted()` และ `_extractWorkOrderCodeFromScheduled()` เพื่อกรอง `deletedAt`/`deleted_at`, ตัด `scheduled_job` ที่ `workOrderId` หรือรหัส `WO-xxxxxx` แม่ไม่มีอยู่ใน `/work-orders` หรือโปรเจกต์ `completed/cancelled/closed` ออก, และ auto-close session ที่ยัง `active` บนงานกำพร้า/soft-deleted/ถูกถอด `work_assignment`
  - ปรับ [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart): แสดงเฉพาะรูปที่มีจริงพร้อมป้ายช่วงเวลา (`Check-in`, `Lunch Out`, `Afternoon In`, `Check-out`) จัดแถวละ 2 รูปอัตโนมัติ โดยตัดกล่อง `PHOTO UNAVAILABLE` ออก
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) `cancelled_job_session_test` คาดหวังให้ยิง `GET /work-orders/scheduling/:id` เมื่อ `assignments` ว่าง → ย้ายเงื่อนไข `unassignedScheduled` ไปตรวจหลังได้รับ `200` และต้องมี `loadedAssignments.isNotEmpty`; (2) เทสต์ใหม่ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart) ใช้ key `'att/in.jpg'` ซึ่งไม่ตรง prefix ที่ `attendancePhotoStorageKey` รับ → แก้เป็น `'attendance/t1/in.jpg'` / `'attendance/t1/out.jpg'`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **102/102 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว
- **ขัดเกลา UX ระบบช่าง Multi-Job + จบงานทั้งหมด + ปิดงานล่วงหน้า + รวมการ์ดรูป 4 ช่อง (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่แตะ git / 3 repo):**
  - **จบงานทั้งหมด (`End All Jobs`):** เพิ่มปุ่ม `technician-end-all-jobs-button` ใน [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) เมื่อมีงาน active ≥ 2 ใบ และ `_technicianCheckOutAll()` ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ให้เลือกสถานะแยกต่อใบงาน, ถ่ายรูปจบงาน 1 รูป + จับ GPS ครั้งเดียวใช้ปิดทุกงานที่เลือก, แล้วแสดง `AlertDialog` (`multi-report-intro-dialog`) บอก `REPORT i OF N` + รหัส/ชื่องาน/เรือ ก่อนเข้าหน้ารายงานทีละใบ (รองรับปุ่ม `Later` และแสดง `JobCompletedDialog` สรุปรวมเมื่อส่งครบ)
  - **แก้จุดเสี่ยงกดรับงานที่ 3 แล้วกล้องไม่เด้ง:** จับ `onStartAdditionalJob` ก่อน `await Navigator.push` ใน `_pickAdditionalJob` เพื่อไม่ให้ background refresh ตัดจบก่อนเปิดกล้อง และส่ง `alreadyClockedIn: _hasScannedAttendanceToday || (_techData?.hasActiveSession ?? false)` ให้ทั้ง `TechnicianJobsScreen` และ `TechnicianJobActionZone`
  - **สีแท็บ `Technician` ตอนกำลังทำงาน:** เปลี่ยนฟองสบู่/ไอคอนแท็บ `Technician` ใน [lib/widgets/app_bottom_nav.dart](lib/widgets/app_bottom_nav.dart) และ [lib/widgets/app_side_nav.dart](lib/widgets/app_side_nav.dart) เป็นสีเขียว Emerald (`#059669`) พร้อมไอคอนสีขาวเมื่อ `hasActiveSession == true` (เชื่อมผ่าน `onTechnicianWorkingChanged` ใน [lib/screens/main_shell.dart](lib/screens/main_shell.dart)) และกลับเป็นสีเดิมเมื่อไม่มีงาน
  - **เคลียร์จุดแดงค้างบนแท็บ `Technician` และกระดิ่ง `Notifications`:** ปรับ `AttendanceScreen.isTechnicianActionDue` ให้ตัดงานที่ปิด session ไปแล้วในวันนี้ (`todaySessions` ที่ไม่ active) ออก; ปรับ `NotificationHistoryStore.syncFromTechnicianData` ([lib/services/notification_history_store.dart](lib/services/notification_history_store.dart)) ให้ reconcile และ mark `read: true` อัตโนมัติสำหรับ `new_job` ที่รับ/ทำเสร็จแล้วและ `revision` ที่ส่งแก้ครบแล้ว (ทั้งจาก `_loadInitial`, `_refreshReturnedReports` และ `_checkReturnedReports`)
  - **แยกงาน `CURRENTLY ON SITE` / `TODAY'S JOBS` และล็อกงานล่วงหน้า (`isUpcoming()`):** เพิ่ม `TechnicianJob.isUpcoming({now})` ใน [lib/models/technician_models.dart](lib/models/technician_models.dart) และกันออกจาก `isSelectableForCheckIn`; ปรับ [lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart) ให้เปลี่ยนหัวข้อ `SCHEDULED TODAY` → `TODAY'S JOBS`, แสดงงาน active ใต้ `CURRENTLY ON SITE`, และแสดงงานอนาคตใต้ `UPCOMING · NOT YET OPEN` พร้อมป้าย `ยังไม่ถึงกำหนด` (แตะดูรายละเอียดแบบ read-only ได้พร้อมปุ่มล็อก `Not Open Yet`)
  - **รวมการ์ดรูปในหน้ารายงานเป็น 4 รูป 2×2 ไม่ซ้ำ:** ปรับ [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart) เหลือการ์ดเดียว **`CHECK-IN & ATTENDANCE PHOTOS (x/4)`** โดยใช้รูปตอนกดเริ่มงาน (`_checkInPhotoKey`, fallback `morning_in`) แทน `Morning In` และรูปตอนจบงาน (`_checkOutPhotoKey`, fallback `leave`) แทน `Leave` คู่กับ `Lunch Out` และ `Afternoon In`
  - **`TODAY'S WORK SESSIONS` เวลาไทย + ไม่ซ้ำ + จำกัด 4 รายการ:** ปรับ `TechnicianTodaySessionsList` ([lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart)) ใช้เวลาไทย UTC+7, เพิ่ม `hideActive` เพื่อไม่แสดงซ้ำกับ `ACTIVE JOBS` ตอนมี ≥ 2 งาน active, และจำกัดแสดงสูงสุด **4 รายการ** พร้อมปุ่ม **`View All (N)` / `Show Less`**
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) เทสต์ใหม่ `End All Jobs` เกิด `No Material widget found` → ห่อ `Scaffold(body: SingleChildScrollView(...))` + `ensureVisible` ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart); (2) อัปเดต assertion ใน [test/technician_attendance_test.dart](test/technician_attendance_test.dart) ให้ตรงหัวข้อ `TODAY'S JOBS (1)` และ `CHECK-IN & ATTENDANCE PHOTOS (4/4)`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/technician_multi_job_test.dart test/technician_attendance_test.dart test/app_bottom_nav_test.dart test/notifications_and_schedule_test.dart` ผ่านครบ **110/110 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.9 MB, `arm64-v8a` 23.6 MB, `x86_64` 25.1 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ไม่แตะ `f7edc900` และไม่แตะ git / 3 repo)*

### 08:00–10:00
- **เปิดรายงาน Office + ทำระบบรับงานหลายงานพร้อมกัน (Multi-Job) + คิดค่าแรง Intern เหมาจ่าย 300 บาท/วัน (Local Dev บน `emulator-5554` เท่านั้น · ไม่แตะ `f7edc900` และไม่แตะ git / 3 repo):**
  - เปิด `OfficeReportScreen.defaultEnabled = true` ([lib/screens/office_report_screen.dart](lib/screens/office_report_screen.dart)) หลังยืนยันจาก API `http://192.168.1.13:3000/api/v1/ems` ว่า `GET /technician-reports?reportKind=office` ตอบ `200 OK`
  - **รับงานหลายงานพร้อมกัน (Multi-Job) + Polish UI:** เพิ่ม `activeSessions`, `pendingReportSessions`, `allActiveSessions`, `allPendingReportSessions`, `activeJobIds`, `hasActiveSession` ใน [lib/models/technician_models.dart](lib/models/technician_models.dart); ปรับ [lib/services/technician_service.dart](lib/services/technician_service.dart) ให้อ่านทั้ง `activeSessions[]` และ `activeSession` แบบกันซ้ำ พร้อมจัดการ partial web cancellation; ปรับ [lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart) ติดป้าย `ON SITE` กันกดเช็กอินซ้ำใบงานเดิม; ปรับ [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) ใช้ header `ACTIVE JOBS` + count badge + ปุ่ม Teal `+ Add Job`, การ์ดงานแบบกะทัดรัดพร้อมแถบสี Teal ซ้าย, ป้าย `#1/#2`, Job Code `17px w900`, ตัวจับเวลาขวาบน, `GPS` + `Details ›` ซ้ายล่าง และปุ่ม Deep Navy `End Job` ขวาล่าง, และอัปเกรดปุ่ม `Start Another Job` ตอนทำอยู่ 1 งานเป็นปุ่ม Teal เต็มความกว้างสูง `52px` พร้อม glow และป้าย `+N`; ซ่อน `ACTIVE JOB DETAILS` ซ้ำซ้อนเมื่อมีงานเปิด 2+ ใบใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) และเชื่อม [lib/screens/profile_screen.dart](lib/screens/profile_screen.dart) (บล็อก Logout/Switch Account แสดงครบทุกรหัสงาน)
  - **Intern เหมาจ่าย 300 บาท/วัน + สลับหน้า/หลังบัตร Pay:** เพิ่ม `PaySettings.flatDaily(300)` / `PaySettings.internDaily` (`internBaseDays = 26`, `internMonthlyEstimateSatang = 780000`) / `PaySettings.isInternProfile(...)` ใน [lib/models/payroll_calculator.dart](lib/models/payroll_calculator.dart) (คิด `workDays × 300 บาท`, `otSatang = 0`); สลับ [lib/widgets/pay_wallet_card.dart](lib/widgets/pay_wallet_card.dart) ให้ **`Base salary`** อยู่ด้านหน้าบัตร (**Intern** แสดง **`THB 7,800.00`** `Estimate · 26 days × THB 300/day (deductions may apply)`, พนักงานประจำมีหมายเหตุ `Estimate only — deductions may apply`, พนักงานที่ไม่มีเงินเดือนใน DB แสดง **`Not in database` / `ไม่มีในฐานข้อมูล`**) และย้าย **`ESTIMATED PAY`** ไปด้านหลังบัตร คู่กับการ์ดสรุป **`ESTIMATED PAY`** ด้านล่างพร้อมหมายเหตุ *"ยอดประมาณการเท่านั้น อาจมีรายการหักเพิ่มเติม"* ใน [lib/screens/earnings_trial_tab.dart](lib/screens/earnings_trial_tab.dart)
  - **แก้ pop-up งานที่รับอยู่แล้วเด้งซ้ำ:** ปรับ [lib/screens/main_shell.dart](lib/screens/main_shell.dart) (`_showAvailableJobsIfNeeded` / `_checkNewJobsInBackgroundTab`) และ [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ให้กรองออก **ทุกงานใน `activeJobIds`** (เดิมกรองเฉพาะงานแรก `activeSession?.jobId` ทำให้เมื่อรับงานที่ 2 พร้อมกันจะเด้ง `"You have 1 job to review"` ซ้ำ) พร้อมเพิ่ม regression test ใน [test/technician_multi_job_test.dart](test/technician_multi_job_test.dart) (`technician_multi_job` + `new_job_alerts` ผ่าน **16/16 ข้อ**)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test` ชุด Multi-Job + Office + Technician + Revision + UI Refresh ผ่านครบ **124/124 ข้อ**, `flutter test test/work_trial_screen_test.dart test/pay_calculator_screen_test.dart test/ui_refresh_test.dart` ผ่านครบ **27/27 ข้อ**, `flutter test test/pay_calculator_screen_test.dart test/work_trial_screen_test.dart` ผ่านครบ **16/16 ข้อ**, บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.9 MB, `arm64-v8a` 23.6 MB, `x86_64` 25.0 MB) และติดตั้งเปิดบน **`emulator-5554` อย่างเดียว** แล้ว *(ไม่แตะ `f7edc900` และไม่แตะ git / 3 repo)*
- **สลับสภาพแวดล้อมในเครื่องกลับมาใช้ Local Dev API (`http://192.168.1.13:3000/api/v1/ems`) เพื่อพัฒนาต่อ (ไม่แตะ git / 3 repo):**
  - ปรับ `.env` (`API_BASE_URL_ANDROID` / `API_BASE_URL_IOS`) เป็น `http://192.168.1.13:3000/api/v1/ems` (คง `API_BASE_URL_WEB` เป็น API หลัก) และเปิด `android:usesCleartextTraffic="true"` ใน `android/app/src/main/AndroidManifest.xml`
  - **ผลตรวจ:** `GET http://192.168.1.13:3000/api/v1/ems/health` ตอบ `HTTP 200` (`database: connected`, `tableCount: 126`), บิลด์ Release split-per-abi สำเร็จ (`armeabi-v7a` 21.8 MB, `arm64-v8a` 23.5 MB, `x86_64` 24.9 MB) และติดตั้งเปิดบน `emulator-5554` แล้ว *(มือถือ `f7edc900` ไม่ได้เสียบ; ไม่แตะ git / 3 repo; `OfficeReportScreen.defaultEnabled` ยังเป็น `false`)*
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2017)` แถบเตือนไปสแกนลงเวลา + เปลี่ยน `CHECK OUT` เป็น `END JOB` และเพิ่มหน้า `Returned Reports`:**
  - ปรับ `pubspec.yaml` เป็น `1.0.1+17`, `AppUpdateService.currentBuildCode = 2017`, อัปเดต `README.md` และ `CHANGELOG.md`
  - เพิ่ม `dueAttendanceWindowCode` และ `_AttendanceWindowJumpBanner` (`Key('technician-attendance-window-banner')`) บนแท็บ `Technician` ใน [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) และส่งค่าจาก [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart): แสดงเฉพาะช่วง `Lunch Out` / `Afternoon In` / `Leave` ที่เปิดอยู่และยังไม่สแกน พร้อมปุ่ม **`ไปสแกน`** (`Go to Scan`) พาสลับไปแท็บ `Attendance` โดยไม่ปิดใบงาน
  - เปลี่ยนปุ่มวงกลมปิดงานบนแท็บ `Technician` จาก `CHECK OUT` เป็น **`END JOB` (`จบงาน`)** แยกความหมายจากการลงเวลาออกงานในแท็บ `Attendance` ชัดเจน
  - สร้าง [lib/screens/technician_returned_reports_screen.dart](lib/screens/technician_returned_reports_screen.dart) (`TechnicianReturnedReportsScreen`) สำหรับกรณีรายงานถูกตีกลับหลายงาน แสดงครบทุกรายการพร้อมเหตุผลผู้ตรวจ, ข้อความ `"ไม่ต้องกด Check-in ใหม่"`, Pull-to-Refresh, empty state เมื่อส่งครบ และเชื่อมปุ่ม **`ดูรายงานที่ถูกตีกลับทั้งหมด (N)`** จาก `_ReturnedReportsAlertCard` เมื่อมีมากกว่า 1 รายการ
  - ล็อกรูปลงเวลา (`Check-in`, `Check-out` และรูปสแกน 4 เวลา) ในหน้า `Edit Returned Report` ([lib/screens/technician_history_screen.dart](lib/screens/technician_history_screen.dart)) ซ่อนปุ่มลบและแสดงไอคอนแม่กุญแจ เพื่อป้องกันช่างเผลอลบหลักฐานการลงเวลาตอนแก้ไขรายงานที่ถูกตีกลับ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (4 ไฟล์ + `technician_history_screen.dart` + `report_revision_test.dart`) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/report_revision_test.dart test/technician_attendance_test.dart test/ui_refresh_test.dart` ผ่านครบ **110/110 ข้อ**, บิลด์ Release split-per-abi + Web `--release --wasm` สำเร็จ, ติดตั้งเปิดบน **`f7edc900`** (`arm64-v8a`) และ **`emulator-5554`** (`x86_64`) แล้ว, push ครบ 3 repo (6 remotes): **`cirrus-ems-app`** (`17b3af4` · `origin`+`cirrus`), **`atten_install`** (`89ed12b` · `origin`+`organization`, `arm64-v8a` `24636036` B / SHA-256 `23c6fa2c0bc32e606070e4563d32ef052f01d51b18798763c944f5739ac1a37b`, `armeabi-v7a` `22815988` B / SHA-256 `f94ce3b9ed8f1dd5c2c1af265d37d7b182d6fddb53207254289b38bd890d3dd5`), **`atten-web`** (`d8ad412` · `origin`+`organization`, Vercel `READY` `dpl_4vL65Ccv5qHqJW6y34jWWhDXh3rR`); อัปเดต `PROJECT_STRUCTURE.md` แล้ว และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2016)` เอา `Take a Break` ออก, เช็กอินเข้างานพร้อมเริ่มงานแรกในกดเดียว และแสดงรูปลงเวลา 4 ช่วงในรายงาน:**
  - ปรับ `pubspec.yaml` เป็น `1.0.1+16`, `AppUpdateService.currentBuildCode = 2016`, อัปเดต `README.md` และ `CHANGELOG.md`
  - ลบ `_ActiveShiftDualActions` และปุ่ม `Take a Break` ออกจากหน้างาน `ON SITE` ใน [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) เหลือปุ่มกลม `CHECK OUT` เด่นปุ่มเดียว (คง fallback `breakSession` สำหรับ session เก่าที่ค้างสถานะ `paused` บนเซิร์ฟเวอร์)
  - เพิ่ม `recordAttendance = false` ใน `TechnicianService.checkIn` ([lib/services/technician_service.dart](lib/services/technician_service.dart)) และส่ง `recordAttendance: !alreadyClockedIn` จาก [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ให้กด **`Check In & Start`** ลงเวลาเข้าออฟฟิศ + เริ่มงานพร้อมกันเมื่อยังไม่สแกนวันนี้ และไม่ยิง `/app-attendance/events` ซ้ำเมื่อสแกนแล้วหรือตอน `Check Out` งาน (พร้อมอัปเดตป้าย `Attendance` ทันที)
  - เพิ่มการ์ด **`DAILY ATTENDANCE PHOTOS (x/4)`** ใน [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart) ดึงรูปลงเวลา 4 ช่วง (`Morning In`, `Lunch Out`, `Afternoon In`, `Leave`) จาก `AttendanceService.getMyScans` แยก `try/catch` ออกจาก `getSessionForReport` และแนบ key แบบไม่ซ้ำไปพร้อมรายงาน
  - **หมายเหตุ:** ตรวจ Backend จริง (`work-sessions.service.ts`) แล้วพบ unique index `idx_work_sessions_one_open_per_employee` ล็อกให้เปิดได้ 1 งานต่อคน จึงยังไม่ทำรับหลายงานพร้อมกันฝั่งแอป
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) การ์ดรูป 4 ช่วงไม่ขึ้นในเทสต์เมื่อ `getSessionForReport` โยน error ก่อนถึง `getMyScans` → แยก `getMyScans` ออกมานอก `try` ของ `getSessionForReport`; (2) เทสต์เก่าที่จำลอง `Take a Break` และ `completedWindows: {}` → อัปเดตให้ตรงพฤติกรรมใหม่จนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 4 SDK `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart test/ui_refresh_test.dart` ผ่านครบ **106/106 ข้อ**, บิลด์ Release split-per-ABI + Web `--release --wasm` สำเร็จ, ติดตั้งเปิดบน **`f7edc900`** (`arm64-v8a`) และ **`emulator-5554`** (`x86_64`) แล้ว, push ครบ 3 repo (6 remotes): **`cirrus-ems-app`** (`a639dce` · `origin`+`cirrus`), **`atten_install`** (`335c108` · `origin`+`organization`, `arm64-v8a` `24635796` B / SHA-256 `65876f9861085a244833d7f219a0d308e9dc5994fbb258069f090a4c44f8c8bc`, `armeabi-v7a` `22799364` B / SHA-256 `c6aa209d481661f54850beb7dedd84c021f7b4ae18499d49ac056376f8be398c`), **`atten-web`** (`fa1281f` · `origin`+`organization`, Vercel `READY` `dpl_281wawFGv6VAiM4SsyYxLd5sVSXu`); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันพฤหัสบดีที่ 24 ธันวาคม 2026

### 15:00–17:00
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2015)` แยก `Technician` ขาดจาก `Attendance` (ไม่ยิง `/app-attendance/events` กวนเว็บ HR):**
  - ลบการยิง `POST /app-attendance/events` ออกจาก `TechnicianService._checkInViaNestApi` และเปลี่ยน `recordAttendance: false` ใน `TechnicianService.checkOut` ([lib/services/technician_service.dart](lib/services/technician_service.dart)) ให้เหลือเฉพาะ `/work-sessions/*`
  - ซ่อนปุ่มทางลัด `SCAN · ...` (`CHECK OUT`) บนแท็บ `Technician` (`technicianWorkbench`) ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) คงไว้เฉพาะในโหมด `combined`
  - สร้างเอกสารส่งต่อสำหรับโปรเจกต์ HR ที่ [HR_ATTENDANCE_FIX_BRIEF.md](file:///C:/Users/yossa/Downloads/HR_ATTENDANCE_FIX_BRIEF.md)
  - ปรับ `pubspec.yaml` เป็น `1.0.1+15`, `AppUpdateService.currentBuildCode = 2015`, อัปเดต `README.md` และ `CHANGELOG.md`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 2 SDK `info`), `flutter test test/technician_attendance_test.dart test/cancelled_job_session_test.dart test/ui_refresh_test.dart` ผ่านครบ **92/92 ข้อ** *(กำลังบิลด์/เผยแพร่ลงทั้ง 3 repo และ Vercel)*
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2014)` ปรับจำนวนรูปรายงานช่างเป็นขั้นต่ำ 4 / สูงสุด 20:**
  - ปรับ [lib/screens/technician_report_screen.dart](lib/screens/technician_report_screen.dart) เพิ่ม `_minPhotos = 4`, ปรับ `_maxPhotos = 20`, อัปเดตเงื่อนไขตรวจจำนวนรูป, ข้อความแจ้งเตือน 3 ภาษา (EN/TH/MS) และหัวข้อ/hint ให้ตรง `4/20`
  - ปรับ [lib/screens/technician_history_screen.dart](lib/screens/technician_history_screen.dart) เพิ่ม `maxWorkPhotos = 20` สำหรับหน้าแก้ไขรายงานตีกลับ (ไม่นับรูป Check-in/Check-out และไม่บังคับเพิ่มรูปใหม่เมื่อแก้ไขข้อความรายงานเก่า)
  - ปรับ `pubspec.yaml` เป็น `1.0.1+14`, `AppUpdateService.currentBuildCode = 2014`, อัปเดต `README.md` และ `CHANGELOG.md`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (4 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 4 SDK `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **91/91 ข้อ**, บิลด์ Release split-per-ABI + Web `--release --wasm` สำเร็จ, ติดตั้งเปิดบน **`f7edc900`** (`arm64-v8a`) และ **`emulator-5554`** (`x86_64`) แล้ว, push ครบ 3 repo (6 remotes): **`cirrus-ems-app`** (`3df92c2` · `origin`+`cirrus`), **`atten_install`** (`1f89122` · `origin`+`organization`, `arm64-v8a` `24635744` B / SHA-256 `d01d85d3...`, `armeabi-v7a` `22799312` B / SHA-256 `9919dde7...`), **`atten-web`** (`066ecd2` · `origin`+`organization`, Vercel `READY` `dpl_GqnQFyHoS8C9frL5Hqt51b3ErW1G`)
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2013)` เพิ่มการ์ดรายงานถูกตีกลับเด่นบนหน้าแท็บ `Technician`:**
  - เพิ่ม `_ReturnedReportsAlertCard` (`Key('technician-returned-reports-card')`) ด้านบนสุดของ `TechnicianJobActionZone` ใน [lib/widgets/technician_attendance_section.dart](lib/widgets/technician_attendance_section.dart) แสดงรหัสงาน + จำนวน + เหตุผลที่ถูกตีกลับ + ข้อความ `"ไม่ต้องกด Check-in ใหม่"` และปุ่ม **`แก้ไขรายงานที่ถูกตีกลับ`** (`AppColors.neutral`/`AppColors.onNeutral`)
  - เชื่อม `_returnedReports`, `_refreshReturnedReports`, `_openReturnedReport` และ `returnedReportCount` listener ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ให้โหลด/อัปเดตแบบ live ทั้งตอนเปิดแท็บ, polling ทุก 10 วิ และหลังส่งรายงานแก้ไขเสร็จ
  - ปรับ `pubspec.yaml` เป็น `1.0.1+13` และ `AppUpdateService.currentBuildCode = 2013` (คงชื่อ `1.0.1 Hotfix`, API หลัก `https://api.cirrusgroupworkspace.com/api/v1/ems`, `usesCleartextTraffic="false"`, Office Report ปิดเป็น Coming Soon)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ใหม่ `TechnicianJobActionZone shows prominent returned report card and opens editor` เกิด exception เพราะ `InkWell` ไม่มี `Material` ancestor และเทสต์ไม่ได้ห่อ `Scaffold`/`SingleChildScrollView` กับไม่ได้เรียก `SharedPreferences.setMockInitialValues({})` → เพิ่ม `Material` รอบ `InkWell` ในการ์ด และแก้เทสต์ให้ครบจนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 3 SDK `info`), `flutter test` (5 ไฟล์: `technician_attendance`, `report_revision`, `app_bottom_nav`, `new_job_alerts`, `ui_refresh`) ผ่านครบ **116/116 ข้อ**, บิลด์ Release split-per-ABI + Web `--release --wasm` สำเร็จ, ติดตั้งเปิดบน **`f7edc900`** (`arm64-v8a`) และ **`emulator-5554`** (`x86_64`) แล้ว, push ครบ 3 repo (6 remotes): **`cirrus-ems-app`** (`8360a47` · `origin`+`cirrus`), **`atten_install`** (`9c99290` · `origin`+`organization`, `arm64-v8a` `24635744` B / SHA-256 `48f3bc3e...`, `armeabi-v7a` `22799312` B / SHA-256 `1c7a249c...`), **`atten-web`** (`4b2f809` · `origin`+`organization`, Vercel `READY` `dpl_6fh8hVWBKSzvoExQEUhGkdWyWn3V`); อัปเดต `README.md` และ `CHANGELOG.md` แล้ว

### 13:00–15:00
- **ปล่อย Cirrus EMS `v1.0.1 Hotfix (Build 2012)` (API หลัก `https://api.cirrusgroupworkspace.com/api/v1/ems`, `usesCleartextTraffic="false"`):**
  - ปรับ `pubspec.yaml` เป็น `1.0.1+12` และ `AppUpdateService.currentBuildCode = 2012` (คงชื่อเวอร์ชัน `1.0.1` และระบุเป็น **Hotfix** ใน What's New / changelog)
  - รวมการแก้ไข: กันเช็กอินซ้ำบนงานตีกลับ/`submitted`/`under_qc` + ข้อความ `"ไม่ต้องกด Check-in ใหม่"` และปุ่ม **"แก้ไขรายงานที่ถูกตีกลับ"**, แยก **`SCHEDULED TODAY`**, fallback `getLastKnownPosition()` ตอน Check Out, การ์ดเลือก `In Progress`/`Completed` ใหญ่เด่น, แยกแท็บ **`Technician`** (5 แท็บเฉพาะช่าง + เปิดแอปเข้าแท็บนี้เป็นหน้าเริ่มต้น), จุดแดงแจ้งเตือนบน `Attendance`/`Technician` และปิด `OfficeReportScreen.defaultEnabled = false`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (11 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 8 SDK `info`), `flutter test` (9 ไฟล์: `app_update_service`, `settings_screen`, `office_report`, `technician_attendance`, `report_revision`, `app_bottom_nav`, `new_job_alerts`, `ui_refresh`, `cancelled_job_session`) ผ่านครบ **145/145 ข้อ**, บิลด์ Release split-per-ABI + Web `--release --wasm` สำเร็จ, push ครบ 3 repo (6 remotes): **`cirrus-ems-app`** (`a1c3ea2` · `origin`+`cirrus`), **`atten_install`** (`966fb38` · `origin`+`organization`, `arm64-v8a` `24635744` B / SHA-256 `19eaaf2a...`, `armeabi-v7a` `22799312` B / SHA-256 `73d97a47...`), **`atten-web`** (`1a71385` · `origin`+`organization`, Vercel `READY` `dpl_CYZeqhgZWbEXqEUVoa8s8PSXY48H`); อัปเดต `README.md` และ `CHANGELOG.md` แล้ว
- **ปิด Office Report กลับเป็น Coming Soon (`defaultEnabled = false`):**
  - ปรับ `OfficeReportScreen.defaultEnabled = false` ใน [lib/screens/office_report_screen.dart](lib/screens/office_report_screen.dart) พร้อมรวมทุกงานวันนี้ (API หลัก `https://api.cirrusgroupworkspace.com/api/v1/ems`, `usesCleartextTraffic="false"`, แท็บเริ่มต้นช่าง = `Technician`, จุดแดงแจ้งเตือน `Attendance`/`Technician`, การ์ด `In Progress`/`Completed` ใหญ่เด่น, กันเช็กอินซ้ำ 4 ข้อ) เข้า Release APK รอบเดียว; `flutter analyze` (0 error/warning), `test/office_report_test.dart` ผ่าน **5/5**, บิลด์ Release split-per-ABI (`armeabi-v7a` 21.7 MB, `arm64-v8a` 23.5 MB, `x86_64` 24.9 MB) และติดตั้งเปิด `app-x86_64-release.apk` บน `emulator-5554` สำเร็จ (ยังไม่ commit/push)
- **เพิ่มจุดแดงแจ้งเตือนบน `AppBottomNav` และ `AppSideNav` ทั้งแท็บ `Attendance` และ `Technician`:**
  - เพิ่ม `showAttendanceBadge` / `showTechnicianBadge` ใน [lib/widgets/app_bottom_nav.dart](lib/widgets/app_bottom_nav.dart) และ [lib/widgets/app_side_nav.dart](lib/widgets/app_side_nav.dart) (แสดงจุดแดงเพียง 1 จุดทั้งตอน active บน floating bubble และตอน inactive พร้อมขอบตัดพื้นหลังอ่านชัดทุกธีม)
  - แท็บ **`Attendance`** (`AttendanceScreen.isWindowDue`): แสดงจุดแดงเฉพาะเมื่อ `currentWindowCode` อยู่ใน 4 รอบ (`morning_in`, `lunch_out`, `afternoon_in`, `leave`) ที่ยังเปิดให้เช็กและยังไม่สแกนวันนี้ — เลยเวลาหรือเช็กเสร็จแล้วจะหายทันที (ซิงค์ผ่าน `onAttendanceDueChanged`, `attendanceUpdatedNotifier` และ poll เบาๆ ทุก 60 วิใน [lib/screens/main_shell.dart](lib/screens/main_shell.dart))
  - แท็บ **`Technician`** (`AttendanceScreen.isTechnicianActionDue`): แสดงจุดแดงเมื่อมีงานให้เริ่ม (`isSelectableForCheckIn`), มีรายงานค้างเขียน (`pendingReportSession != null`) หรือมีรายงานตีกลับ (`TechnicianService.returnedReportCount > 0`) และซ่อนอัตโนมัติเมื่อไม่มีรายการค้าง
  - **ปัญหาที่พบและวิธีแก้ไข:** รอบแรกเรียก `AttendanceService.getRecentEvents` ซึ่งไม่มีจริง → เปลี่ยนเป็น `AttendanceService.getMyScans(from: date, to: date)` ให้ตรงกับ `AttendanceScreen`; และแยก `_lastTechnicianHasWork` ออกจาก `returnedReportCount` เพื่อไม่ให้ race ตอนล้างรายงานตีกลับ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 5 SDK `info`), `flutter test test/app_bottom_nav_test.dart test/new_job_alerts_test.dart test/report_revision_test.dart test/technician_attendance_test.dart test/ui_refresh_test.dart` ผ่านครบ **115/115 ข้อ**, รวมใน Release APK ที่ติดตั้งเปิดบน `emulator-5554` แล้ว (ยังไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ตั้งแท็บเริ่มต้นของบัญชีช่างเป็น `Technician` (index 1):**
  - เพิ่ม `_appliedInitialTab` ใน `_syncRoleTabs()` ([lib/screens/main_shell.dart](lib/screens/main_shell.dart)) เมื่อ `AuthService.isTechnician()` คืน `true` ตอนเปิดแอปครั้งแรก (และผู้ใช้ยังไม่กดสลับแท็บเอง) จะสลับไปแท็บ `1` (`Technician`) ทันที พร้อมซิงค์ `_attendanceTabActive = false` และ `_technicianTabActive = true` (บัญชีอื่นยังคงเปิดที่ `Attendance` index 0 ตามเดิม)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/screens/main_shell.dart` ผ่าน (0 error, 0 warning, เหลือ 1 SDK `info`), `flutter test test/app_bottom_nav_test.dart test/new_job_alerts_test.dart test/report_revision_test.dart test/ui_refresh_test.dart` ผ่านครบ **39/39 ข้อ**; *รอผล build/install Release APK ลง `emulator-5554`, ยังไม่ commit/push*; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ขยายการ์ดเลือกสถานะงาน (`In Progress` / `Completed`) ใน Check Out & End Shift bottom sheet:**
  - แทนที่ `ChoiceChip` ขนาดเล็กใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart) ด้วย `_buildJobProgressSelector()` การ์ดคู่เต็มความกว้าง (`minHeight: 96px`, ไอคอนวงกลม, ข้อความคำอธิบายสั้น, ขอบสี 2.2px, glow และเครื่องหมายถูกชัดเจน แยกสี teal สำหรับ `In Progress` และสีเขียวสำหรับ `Completed`) พร้อมปรับปุ่ม CTA สูง `54px`
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ `Technician with active session sees GPS badge and Lunch/Leave Check Out options` เกิด bottom overflow `0.9px` บน viewport สูง 600px เพราะ `showModalBottomSheet` จำกัดความสูงเริ่มต้น → เพิ่ม `isScrollControlled: true` + `SingleChildScrollView` ให้ทั้ง 2 sheet และปรับ padding การ์ดให้กะทัดรัดขึ้นจนผ่านสะอาด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/screens/attendance_screen.dart` ผ่าน (0 error, 0 warning, เหลือ 1 SDK `info`), `flutter test test/technician_attendance_test.dart test/ui_refresh_test.dart` ผ่านครบ **85/85 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` (24.9 MB) บน `emulator-5554` แล้ว (ยังไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **สลับกลับ API หลัก (`https://api.cirrusgroupworkspace.com/api/v1/ems`) และปิด cleartext HTTP:**
  - ปรับ `.env` (`API_BASE_URL_ANDROID` / `API_BASE_URL_IOS`) เป็น `https://api.cirrusgroupworkspace.com/api/v1/ems` (ตัด `fbclid` ออก) และคืนค่า `android:usesCleartextTraffic="false"` ใน `android/app/src/main/AndroidManifest.xml`
  - **หมายเหตุ:** คง `OfficeReportScreen.defaultEnabled = true` ไว้ตามเดิม (รอคำสั่งผู้ใช้หากต้องการปิดกลับเป็น Coming Soon ก่อนปล่อย Release)
  - **ผลตรวจ:** `GET https://api.cirrusgroupworkspace.com/api/v1/ems/health` ตอบ `HTTP 200` (`database: connected`), บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` (24.9 MB) บน `emulator-5554` แล้ว (ยังไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ปิดครบทั้ง 4 ข้อฝั่งแอปช่าง (เคสงานเก่าตีกลับ/ค้างรอตรวจ + GPS Check-out):**
  1. เพิ่มข้อความ **"ไม่ต้องกด Check-in ใหม่"** และปุ่ม **"แก้ไขรายงานที่ถูกตีกลับ"** (`AppColors.neutral`/`AppColors.onNeutral`) บนการ์ด `NEEDS REVISION` และเพิ่มแบนเนอร์ `job-returned-revision-banner` + ปุ่มแก้รายงานเดิมใน `TechnicianJobDetailScreen` ([lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart))
  2. เพิ่ม `'under_qc'` เข้า `TechnicianJob.isClosedOnBackend` ([lib/models/technician_models.dart](lib/models/technician_models.dart)) เพื่อปิดการเลือกและ Check-in บนงานที่รอ QC
  3. เพิ่ม `TechnicianJob.isScheduledToday(now:)` (อิงวันที่เวลาไทย UTC+7 รองรับช่วง `scheduleStart..scheduleEnd`) และแยกหัวข้อ **`SCHEDULED TODAY`** ขึ้นบนสุดเหนือ `IN PROGRESS` / `SCHEDULED` / `OTHER ASSIGNED JOBS` ส่วนหัวข้อตีกลับปรับเป็น **"งานเก่ารอแก้ไขรายงาน"** ([lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart))
  4. เพิ่ม fallback `Geolocator.getLastKnownPosition()` (timeout 3 วิ, รับเฉพาะตำแหน่งไม่เกิน 24 ชม.) เมื่อ `getCurrentPosition(high)` หมดเวลาในพื้นที่อับสัญญาณ ([lib/services/location_service.dart](lib/services/location_service.dart)) และเก็บ `checkOutLatitude`/`checkOutLongitude` ลง local `completedSession` ใน [lib/screens/attendance_screen.dart](lib/screens/attendance_screen.dart)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ใหม่ `TechnicianJobsScreen groups Scheduled Today first and labels returned reports clearly` ไม่พบ `IN PROGRESS (1)` ใน viewport เริ่มต้นของเทสต์ (800×600) เพราะการ์ด `NEEDS REVISION` สูงขึ้นจนดันหัวข้อออกนอก `ListView` → ปรับ viewport ในเทสต์เป็น `430×1200` (พร้อม `addTearDown`) จนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 4 SDK `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **90/90 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` (24.9 MB) บน `emulator-5554` แล้ว (โหมด Local API `192.168.1.13:3000`, ยังไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน *(ฝั่ง Backend `POST /work-sessions/check-in` ยังรอฝั่ง Backend เสริม guard)*
- **กันกด Check-in ซ้ำบนงานที่รายงานถูกตีกลับ (`Needs Revision`) และรายงาน `scheduled_job` ที่ส่งแล้ว:**
  - เพิ่ม `hasReturnedRevision` (default `false`) ใน `TechnicianJob` ([lib/models/technician_models.dart](lib/models/technician_models.dart)) และปรับ `isSelectableForCheckIn` ให้คืน `false` เมื่อ `hasReturnedRevision == true`
  - ปรับ `TechnicianService._getMyJobsFromNestApi` ([lib/services/technician_service.dart](lib/services/technician_service.dart)) ให้เก็บ `scheduledJobId` / `scheduled_job_id` ลง `reportedWorkOrderIds` และเก็บงานที่มีรายงานตีกลับของผู้ใช้ปัจจุบันลง `returnedRevisionJobIds` เพื่อล็อก `hasReturnedRevision` แม้ `lastCheckoutStatus` จะเป็น `'in_progress'`
  - ปรับ `TechnicianJobsScreen.build` ([lib/screens/technician_jobs_screen.dart](lib/screens/technician_jobs_screen.dart)) ให้ตัดงานที่ `hasReturnedRevision` หรือมี ID ตรงกับ `_returnedReports` ออกจาก `openMatchingQuery` เพื่อไม่ให้ใบงานเดียวกันขึ้นซ้ำทั้งใต้ `NEEDS REVISION` และในรายการให้กดเริ่มงาน
  - เพิ่มเทสต์ `'returned revision and submitted scheduled job reports prevent duplicate check-in'` ใน [test/technician_attendance_test.dart](test/technician_attendance_test.dart)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ใหม่เดิมส่ง mock JSON ที่มีภาษาไทย (`[ขอแก้ไข / Revision Required]`) ผ่าน `http.Response(String, 200)` โดยไม่ระบุ UTF-8 ทำให้การแปลง encoding ล้มและถูก `_getReports` จับกลืนคืนรายการว่าง → เปลี่ยนเป็น `http.Response.bytes(utf8.encode(...), 200, headers: {'content-type': 'application/json; charset=utf-8'})` จนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (4 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ 3 SDK `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **87/87 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` (24.9 MB) บน `emulator-5554` แล้ว (โหมด Local API `192.168.1.13:3000`, ยังไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน *(แนะนำเสริม guard ฝั่ง Backend บน `POST /work-sessions/check-in` เพื่อป้องกันข้ามผู้ใช้ในทีมเดียวกัน)*
- **แยกแท็บ `Technician` (5 แท็บเฉพาะบัญชีช่าง) ออกจากแท็บ `Attendance`:**
  - เพิ่ม `appNavDestinationsForRole(isTechnician:)` และพารามิเตอร์ `includeTechnician` ใน `lib/widgets/app_bottom_nav.dart` และ `lib/widgets/app_side_nav.dart`: บัญชีช่างเห็น **5 แท็บ** (`Attendance` · `Technician` · `History` · `Pay & Leave` · `Profile`) พร้อมปรับ `FittedBox` และความกว้าง notch ของ `_NavigationSurface` ให้รองรับ 5 ปุ่มบนจอแคบได้โดยไม่ล้น ส่วนบัญชีอื่นคง **4 แท็บเดิม**
  - เพิ่ม `enum AttendanceScreenMode { combined, attendanceOnly, technicianWorkbench }` ใน `lib/screens/attendance_screen.dart`: แท็บ `Attendance` (`attendanceOnly`) แสดงเฉพาะปุ่มสแกนลงเวลา 4 ช่วงและ timeline โดยไม่ปน Job Code หรือแจ้งเตือนช่าง ส่วนแท็บ `Technician` (`technicianWorkbench`) รวมตัวเลือก Job Code, ปุ่ม Start Job, จับเวลา `ON SITE`, Break/Resume, Check Out, การ์ดแจ้งเตือนรายงานค้าง และรายการงานที่ทำวันนี้ พร้อมปุ่ม `ไปหน้าลงเวลา` (`technician-go-to-attendance-button`) เมื่อยังไม่ได้สแกนเข้างานเช้า (คง `combined` เป็นค่าเริ่มต้นสำหรับ standalone/test เดิม)
  - อัปเดต `lib/screens/main_shell.dart` ให้ตรวจ `AuthService.isTechnician()`, เปิดใช้ 5 แท็บ, hydrate แท็บ `Technician` เพื่อให้ `ProfileScreen` ล็อก Log Out / Switch Account ได้ทันที, ส่งต่อ `_attendanceRefreshTick` เมื่อสแกนลงเวลาเสร็จให้แท็บ `Technician` รีเฟรชสถานะทันที และพา pop-up งานใหม่ไปเปิดแท็บ `Technician`
  - **ปัญหาที่พบและวิธีแก้ไข:** `main_shell.dart` มี line endings ผสม (`CRLF`/`LF`) ทำให้การ replace แบบหลายบรรทัดรอบแรกไม่ตรง → กู้คืนจาก `git checkout` แล้วแก้ไขผ่าน `edit_file` แบบบล็อกสั้นจนผ่านสะอาด พร้อมแก้จุด `_checkNewJobsInBackgroundTab` ที่ยังชี้ `_selectTab(0)` ให้ชี้ `_selectTab(_isTechnician ? 1 : 0)`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (7 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test` (`app_bottom_nav`, `language_settings`, `settings_screen`, `ui_refresh`, `new_job_alerts`, `report_revision`, `technician_attendance`) ผ่านครบ **126/126 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` บน `emulator-5554` แล้ว (โหมด Local API `192.168.1.13:3000`, ไม่ commit/push); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันพุธที่ 23 ธันวาคม 2026

### 13:00–15:00
- **ปล่อย Cirrus EMS `v1.0.1 (Build 2011)` ครบทั้ง 3 Repo (6 GitHub Remotes) พร้อม Deploy Vercel และติดตั้งลงมือถือจริง:**
  - ปรับ `pubspec.yaml` เป็น `1.0.1+11`, `AppUpdateService.currentBuildCode = 2011`, และข้อความเวอร์ชันใน `settings_screen.dart` เป็น `1.0.1`
  - **ฟีเจอร์ช่างที่ปล่อยใน Build 2011:** ปุ่มย้อนกลับหน้ารายงานพร้อมบันทึก Draft อัตโนมัติ (`technician_report_screen.dart`), popup รายงานค้างมีปุ่ม `Later` ไม่วนลูป (`attendance_screen.dart`), การ์ดแจ้งเตือนใหญ่สีส้ม `_PendingReportAlertCard` พร้อมปุ่ม Check Out รอง (ยังคงล็อกเริ่มงานใหม่, Log Out และ Switch Account), และปุ่มวงกลม `Lunch Out` / `Afternoon In` แบบออฟฟิศระหว่างรับงาน (`แบบ C1`) โดยไม่ปิดใบงานพร้อมปุ่ม `"กลับไปหน้างานก่อน"`
  - **โลโก้ & กล้อง & Office Report:** เปลี่ยนเป็นโลโก้กลมใหม่ Cirrus Ribbon `C` (`app_logo.dart` + adaptive icons), แก้แครชเปิดกล้องครั้งแรก, กลับด้านภาพ selfie กล้องหน้า, เพิ่มปุ่มเลือกจากคลังรูปข้างชัตเตอร์, และปิด `OfficeReportScreen.defaultEnabled = false` (Coming Soon) บน Release ชี้ API หลัก `https://api.cirrusgroupworkspace.com/api/v1/ems` (`usesCleartextTraffic="false"`)
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) หลังรีสตาร์ทเครื่องไม่พบ Flutter SDK เดิม (`CostCal\.tools\flutter` / `F:`) → ติดตั้ง **Flutter 3.50.4 / Dart 3.14.4** ถาวรที่ `C:\tools\flutter` พร้อมอัปเดต `android/local.properties` และ `AGENTS.md`; (2) เทสต์ใหม่ใช้ key `report-desc-field` / `ems.techReportDraft.*` และคาดหวัง `'Afternoon In'` ตัวเล็ก → แก้เป็น `report-description-field`, `ems.reportDraft.sess-lock-1`, และ `'AFTERNOON IN'` จนผ่านครบ; (3) Revert การแก้ลำดับ `jobCode` ใน `technician_service.dart` กลับเป็นโค้ดเดิมก่อนปล่อยจริงตามคำสั่งผู้ใช้
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test` (`app_update`, `settings`, `office_report`, `technician_attendance`) ผ่านครบ **95/95**, ติดตั้ง `v1.0.1 (Build 2011)` ลง **`f7edc900`** (`arm64-v8a`, 23.5 MB) และ `emulator-5554` (`x86_64`) สำเร็จ, push ครบทั้ง **`cirrus-ems-app`** (`a8304e2` · `origin`+`cirrus`), **`atten_install`** (`d1ecefa` · `origin`+`organization`, `arm64-v8a` `24635340` B / SHA-256 `f6c8023f...`, `armeabi-v7a` `22749756` B / SHA-256 `6d960694...`), และ **`atten-web`** (`fb362d5` · `origin`+`organization`, Vercel `READY` `dpl_8aXKGF87fjMczLz6Kg71Q6hnEanj` ที่ `https://atten-web-umber.vercel.app`)
  - **โหมดพัฒนาต่อ (Local):** หลังปล่อย Release แล้ว สลับ `.env` Android/iOS กลับเป็น `http://192.168.1.13:3000/api/v1/ems`, `usesCleartextTraffic="true"` และเปิด `OfficeReportScreen.defaultEnabled = true` ติดตั้งบน `emulator-5554` เรียบร้อย (ไม่ commit/push)

### 08:00–10:00
- **แก้แนบรูปบน iOS Safari / Home-Screen PWA (`WebPhotoPickerOverlay`) และปรับ Desktop Responsive บนเว็บ (`atten-web`):**
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) `image_picker_for_web` ส่ง `limit`/`imageQuality`/`maxWidth` ที่ไม่รองรับบน Web, `showModalBottomSheet` ทำให้ Safari เสีย user gesture, และ `LocalPhotoStore.save` เรียก `dart:io` บน Web; (2) การวาง `HtmlElementView` ทับปุ่มยังนิ่งบน iOS Safari/PWA → เปลี่ยน [web_photo_picker_overlay_web.dart](lib/widgets/web_photo_picker_overlay_web.dart) เป็น **Pure-DOM Bottom Sheet** mount ตรงบน `document.body` นอก `<flutter-view>` (`z-index: 2147483647`) ให้แตะ `<label><input type="file" accept="image/*">` ได้โดยตรง; (3) `<video>` ของกล้องทับแถบปุ่มบน Web ทำให้กดสลับกล้อง/ชัตเตอร์ไม่ติด → แยกเป็น `Column` ไม่ซ้อนทับ `<video>` พร้อมสลับตรงกล้องหน้า↔กล้องหลังหลัก + หน่วง 220ms
  - **ปรับ PC / Desktop Responsive & README ของ `atten_web_`:** เพิ่ม breakpoint `wideDesktop = 1160` (`appContentMaxWidth`: `640 → 820 → 960`), ขยาย `AppSideNav` เป็น 236px พร้อมชื่อแบรนด์ **CIRRUS EMS** บนจอใหญ่, จัดกึ่งกลาง `_desktopLayout` (`maxWidth: 1180`) แยกการ์ด Timeline กับ Today's Activity; สร้าง repo **`Cirrusmarinegroup/atten-web`** (private) และปรับ `atten_web_/README.md` + 3 SVG visuals ธีมเดียวกับ `atten_install` (ลบ URL Backend / CORS / Deployment guide ตามสั่ง)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning), `flutter test` (`ui_refresh`, `work_trial_screen`, `office_report`, `technician_attendance`) ผ่านครบทุกข้อ, `flutter build web --release --wasm` ผ่าน และ deploy Vercel `READY`

## บันทึกงานวันอังคารที่ 22 ธันวาคม 2026

### 10:00–12:00
- **ปล่อย Build 2010 (`1.0.0+10`, `currentBuildCode = 2010`) แก้บั๊กกดเริ่มงานไม่ได้ (`409 Conflict`) บน API หลัก:**
  - **ปัญหาที่พบและวิธีแก้ไข:** (1) โค้ด auto-close session งานที่ถูกยกเลิกส่ง `{'jobStatus': 'cancelled', 'notes': ...}` ซึ่ง `CheckOutDto` ของ NestJS ไม่รับฟิลด์ `jobStatus` ทำให้เซิร์ฟเวอร์ตีกลับ `400` และ session เก่ายังค้างจนกดเริ่มงานใหม่โดน `409 Conflict` → ตัด `jobStatus` ออกเหลือเฉพาะ `notes` พร้อม fallback `PATCH /work-sessions/:id` เมื่อ `POST` ล้มเหลว; (2) แก้ route ตรวจ Scheduled Job จาก `scheduled-jobs` เป็น `work-orders/scheduling`; (3) ปรับ `AttendanceScreen` ให้แสดง `e.message` จริงจาก Backend ในกล่องแดงเมื่อเจอ `409`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/cancelled_job_session_test.dart` ผ่านครบ **4/4**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งและเปิดบน `f7edc900` (`arm64-v8a`) แล้ว, เผยแพร่ขึ้น `cirrus-ems-app` (`origin` + `cirrus`) และ `atten_install` (`origin`) แล้วค่อยสลับเครื่องพัฒนาไป `http://192.168.1.13:3000/api/v1/ems` + เปิด `OfficeReportScreen` ต่อ (ไม่ commit ส่วน dev); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 08:00–10:00
- **ปล่อย Build 2009 (`1.0.0+9`, `currentBuildCode = 2009`) เพิ่มหน้า `What's New` ใน Settings, ตรวจอัปเดตตอนกลับเข้าแอป และรองรับกรณีรายงานถูกลบ (`404`):**
  - เพิ่ม `AppChangelogEntry` และ `AppUpdateService.fetchChangelog()` ดึงรายการเปลี่ยนแปลงจาก `version.json` รองรับ EN/TH/MS (decode ผ่าน `utf8.decode(res.bodyBytes)`) พร้อมหน้า `lib/screens/changelog_screen.dart` (`Settings > About > What's New`) และเปลี่ยนเลข Build ใต้ `Settings > About > Cirrus EMS` ให้แสดงจาก `AppUpdateService.currentBuildCode` อัตโนมัติ
  - ปรับ `AppUpdateService.checkForUpdate()` เพิ่ม `lastCheckedAt` (cooldown 30 นาที) และ `dismissedVersionCode` (จำการกด `Later` หรือปิดหน้าต่างต่อ build), เชื่อมใน `MainShell.didChangeAppLifecycleState` เมื่อกลับเข้าแอปจาก background เพื่อให้ผู้ใช้ไม่ต้องปิด-เปิดแอปใหม่เพื่อเช็กอัปเดต
  - **รองรับกรณีอีกฝั่งลบรายงานช่าง (`404`):** ปรับ `TechnicianService.getReportForRevision` และ `submitReportRevision` ให้ล้าง `_returnedReportIds` / อัปเดต `returnedReportCount` และโยนข้อความเฉพาะเมื่อได้ `404` พร้อมให้ `TechnicianHistoryScreen._revise` ปิดหน้าต่างแก้ไข แจ้งเตือนชัดเจน และรีเฟรชรายการทันที
  - **ปัญหาที่พบและวิธีแก้ไข:** `flutter analyze` เตือน `invalid_use_of_visible_for_testing_member` ที่ `AppUpdateService.dismissedVersionCode` เมื่อ `AppUpdateDialog` เรียกใช้ → ถอด `@visibleForTesting` ออก และในชุดทดสอบที่มีข้อความไทยต้องใช้ `http.Response.bytes(utf8.encode(...))` พร้อม `charset=utf-8`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (9 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/app_update_service_test.dart test/settings_screen_test.dart test/cancelled_job_session_test.dart` ผ่านครบ **24/24**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งบน `emulator-5554` (`x86_64`) แล้ว (ไม่พบมือถือ `f7edc900` ใน `adb devices` ขณะติดตั้ง — สามารถรับผ่าน In-App Auto-Update Build 2008 → 2009 หรือเสียบสายใหม่ได้), เผยแพร่ขึ้น `cirrus-ems-app` (`origin` + `cirrus`) และ `atten_install` (`origin`); อัปเดต `PROJECT_STRUCTURE.md` แล้ว, ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ปล่อย Build 2008 (`1.0.0+8`, `currentBuildCode = 2008`) แก้ flow In-App Auto-Update หลังเปิดสิทธิ์ติดตั้ง:**
  - **ปัญหาที่พบและวิธีแก้ไข:** เดิม `MainActivity.kt` ไม่เช็ก `canRequestPackageInstalls()` และ `AppUpdateDialog` ปิดตัวเองทันทีหลังเรียก `installApk` เมื่อ Android เด้งไปหน้าเปิดสิทธิ์ **"อนุญาตจากแหล่งนี้"** พอกด Back กลับมาจึงไม่มีตัวรับช่วงต่อ + `checkedThisSession` กันการเช็กซ้ำ ทำให้ผู้ใช้ต้องกดรีหรือโหลดใหม่ ~23 MB ตั้งแต่ต้น → เพิ่ม `canRequestPackageInstalls` / `openInstallPermissionSettings` ใน `MainActivity.kt`, เพิ่ม `downloadApk` (atomic `.part` → `.apk`, ใช้ไฟล์ใน cache ซ้ำเมื่อขนาดตรง, ลบไฟล์เก่าต่าง build) และ `installApk` ใน `AppUpdateService`, และปรับ `AppUpdateDialog` ให้ใช้ `WidgetsBindingObserver` ค้าง Dialog ไว้เพื่อดาวน์โหลดและเปิดติดตั้งต่ออัตโนมัติทันทีเมื่อ `resumed` พร้อมปุ่ม `Install Now` กรณีกดยกเลิกจากหน้าติดตั้งของ OS
  - **ผลตรวจ:** `flutter analyze` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/app_update_service_test.dart` ผ่านครบ **6/6**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบน `f7edc900` (`arm64-v8a`) และติดตั้งบน `emulator-5554` (`x86_64`) แล้ว, พร้อมเผยแพร่ขึ้น `cirrus-ems-app` (`origin` + `cirrus`) และ `atten_install` (`origin`); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ปล่อย Build 2007 (`1.0.0+7`, `currentBuildCode = 2007`) พร้อม In-App Auto-Update บน API หลัก:**
  - **แก้กรณีงานช่างถูกยกเลิก/ลบจากเว็บ (`ship-repair`):** เพิ่ม `cancelledSession` ใน `TechnicianDashboardData` (`lib/models/technician_models.dart`), ตรวจจับใน `TechnicianService._getMyJobsFromNestApi` เมื่อ `work-orders` / `scheduled-jobs` ตอบ `404` หรือสถานะเป็น `cancelled`/`canceled`/`closed`/`completed` แล้วส่ง best-effort `check-out` พร้อมหยุดจับเวลา, ปิดแจ้งเตือนจับเวลา และแจ้ง `DynamicIslandToast` (`JOB CANCELLED`) ใน `AttendanceScreen`; เพิ่มชุดทดสอบ `test/cancelled_job_session_test.dart`
  - **ปิดรายงานฝั่ง Office เป็น Coming Soon (เก็บโค้ดเดิมครบ):** เพิ่ม `OfficeReportScreen.defaultEnabled = false` (`debugEnabledOverride` สำหรับ test) ให้แสดงหน้า **Coming Soon / ยังไม่เปิดใช้งาน** และไม่เด้งบังคับหลัง Check-Out จนกว่าฝั่ง Backend จะพร้อม
  - **สลับกลับ API หลัก & อัป Build 2007:** เปลี่ยน `.env` เป็น `https://api.cirrusgroupworkspace.com/api/v1/ems`, ปิด `usesCleartextTraffic="false"` ใน `AndroidManifest.xml`, ปรับ `pubspec.yaml` เป็น `1.0.0+7` และ `AppUpdateService.currentBuildCode = 2007`
  - **รวมงานที่ทำก่อนหน้าใน Build 2007:** ระบบจดจำรหัสผ่านเข้ารหัส (`SecureTokenStore` + `AutofillGroup`), โหมดประหยัดพลังงาน `Power Saver Mode` (โหลด 3 วินาที + toast ยืนยัน), แก้กล้อง Check In ครั้งแรกไม่ให้ตัดตอน `inactive`, Auto-retry ทุก 5 วินาทีใน `SplashScreen`, แจ้งเตือนผลอนุมัติ/ไม่อนุมัติใบลา, ปรับปุ่มวงกลมเป็น `CHECKED IN` / `CHECKED OUT`, ปรับ UI หน้า `Job & Report History`, และแยกโมเดลช่างไป `lib/models/technician_models.dart`
  - **ปัญหาที่พบและวิธีแก้ไข:** `test/cancelled_job_session_test.dart` เดิม mock `/work-sessions/active` คืน object ระดับบนสุดแทน `{"activeSession": {...}}` → แก้ mock ให้ตรงกับสัญญาจริงของ `_getActiveSessionAsList` จนผ่านครบ 2/2
  - **ผลตรวจ:** `flutter analyze` (8 ไฟล์ที่เกี่ยวข้อง) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), ชุดทดสอบที่เกี่ยวข้องผ่านครบ **112/112** (`cancelled_job_session`, `technician_attendance`, `office_report`, `splash_screen`, `settings_screen`, `login_remember_password`, `leave_status_alert`, `app_update_service`, `ui_refresh`); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันพุธที่ 16 ธันวาคม 2026

### 08:00–10:00
- **เพิ่มฟีเจอร์เขียนและส่งรายงานประจำวันฝั่ง Office (`OfficeReportService`, `OfficeReportScreen`):**
  - สร้าง `lib/services/office_report_service.dart` ยิง `GET /technician-reports` (กรองเฉพาะ `reportKind == "office"`) และ `POST /technician-reports` ด้วย `{ workDescription, status: "submitted" }` โดยไม่ส่ง `workOrderId`/`scheduledJobId`/`photos`, บันทึกร่างอัตโนมัติใน `SharedPreferences` แยกตาม `userId` และวันเวลาไทย, กันส่งซ้ำเมื่อเน็ตขัดข้อง (ตรวจ `GET` ก่อนส่งใหม่), และปลดล็อก + เด้งเปิดหน้าเขียนรายงานอัตโนมัติหลังลงเวลา Leave Check-Out (ส่วนการส่งรายงานย้อนหลังข้ามวันรอ Backend เพิ่มฟิลด์ `workDate` ใน `CreateTechnicianReportDto`)
  - สร้าง `lib/screens/office_report_screen.dart` และเพิ่มทางเข้าใน `AppQuickDrawer` (`drawer-office-report`) กับปุ่มในหน้า `AttendanceScreen` (`office-report-entry-btn`) เฉพาะบัญชีที่ไม่ใช่ Technician พร้อมแสดงข้อความเฉพาะกรณี `409` (ยังไม่ครบเข้า-ออกงาน) และ `403` (ไม่มีสิทธิ์ / `field_only`)
  - **ปัญหาที่พบและวิธีแก้ไข:** Widget test ใน `test/office_report_test.dart` เดิมค้นหา `ElevatedButton` ใต้ `PrimaryActionButton` → เปลี่ยนเป็นตรวจ `PrimaryActionButton.onPressed` โดยตรงพร้อม `ensureVisible` ก่อนแตะจนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (5 ไฟล์ที่เกี่ยวข้อง) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/office_report_test.dart test/ui_refresh_test.dart` ผ่านครบ **15/15 ข้อ**, กำลังบิลด์ Release และติดตั้งทดสอบบน `emulator-5554` กับ `http://192.168.1.13:3000/api/v1/ems` (ยังไม่ push ขึ้น GitHub และไม่อัปเดต `atten_install`); อัปเดต `PROJECT_STRUCTURE.md` และ `CHANGELOG.md` แล้ว, ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันอังคารที่ 15 ธันวาคม 2026

### 15:00–17:00
- **คืนค่า API จริง (`https://api.cirrusmarine.site/api/v1/ems`) พร้อม `?userId=` และอัปโหลด Release:**
  - คืนค่า `.env` (`API_BASE_URL_ANDROID`, `API_BASE_URL_WEB`, `API_BASE_URL_IOS`) กลับไปยัง `https://api.cirrusmarine.site/api/v1/ems` และปิด `android:usesCleartextTraffic="false"` ใน `android/app/src/main/AndroidManifest.xml` โดยคงการใช้ `GET /work-assignments?userId=<selfUserId>` ใน `lib/services/technician_service.dart` และอัปเดต `CHANGELOG.md` ย้ายรายการนี้ออกจาก Pending ไปยัง Changed
  - **ปัญหาที่พบและวิธีแก้ไข:** ระหว่างติดตั้งลงมือถือจริง `f7edc900` พบ `not enough space` จากหน่วยความจำภายในเครื่องเต็ม → ติดตั้งและเปิดแอปบน `emulator-5554` สำเร็จ และเผยแพร่ไฟล์ APK ทั้ง 3 ABI ขึ้นเว็บดาวน์โหลด `atten_install` (`versionCode: 2004`, คง `releaseDate: 2026-12-04`) แล้ว
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/services/technician_service.dart` ผ่าน (`No issues found!`), `flutter test test/technician_attendance_test.dart` ผ่านครบ **67/67 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบน `emulator-5554` แล้ว, อัปเดต `atten_install` และ push ขึ้น GitHub ทั้ง `origin` และ `cirrus` แล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 10:00–12:00
- **ปรับแอปให้ตรงกับ Backend ใหม่ (`?userId=`) และชี้ไป API ทดสอบชั่วคราว (`http://192.168.1.13:3000/api/v1/ems`):**
  - เปลี่ยน query param ใน `lib/services/technician_service.dart` (`_tryGetAssignments`) จาก `/work-assignments?teamMemberId=<selfUserId>` เป็น `/work-assignments?userId=<selfUserId>` พร้อมลบ null check ซ้ำซ้อนของ `currentUserName`
  - ชี้ `.env` (`API_BASE_URL_ANDROID`, `API_BASE_URL_WEB`, `API_BASE_URL_IOS`) ไปยัง `http://192.168.1.13:3000/api/v1/ems` ชั่วคราว และเปิด `android:usesCleartextTraffic="true"` ใน `android/app/src/main/AndroidManifest.xml` ชั่วคราวเพื่อให้ Android เชื่อมต่อ HTTP ในวง LAN ได้ *(ต้องคืนค่า HTTPS และ `usesCleartextTraffic="false"` ก่อนปล่อย production)*
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/services/technician_service.dart` ผ่าน (`No issues found!`), `flutter test test/technician_attendance_test.dart` ผ่านครบ **67/67 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `app-x86_64-release.apk` บน `emulator-5554` แล้ว (ยังไม่ push ขึ้น GitHub และไม่อัปเดต `atten_install` ตามที่ผู้ใช้แจ้ง); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 08:00–10:00
- **สร้าง `CHANGELOG.md` แบบร่าง (ยังไม่เผยแพร่):** รวบรวมการเปลี่ยนแปลงหลังปล่อย `1.0.0` (4 ธ.ค. 2026) ไว้ใต้หัวข้อ `Unreleased` แยก Added / Fixed / Changed / Pending พร้อมขั้นตอนตอนปล่อยเวอร์ชันใหม่ (เช่น `1.0.1`); ตามที่ผู้ใช้กำหนด `releaseDate` ในเว็บดาวน์โหลดคงเป็นวันปล่อยแรก `2026-12-04` และจะเผยแพร่ changelog เมื่อผู้ใช้อนุมัติเวอร์ชันใหม่เท่านั้น อัปเดต `PROJECT_STRUCTURE.md` แล้ว งานเอกสารเท่านั้น ไม่ได้แก้โค้ดหรือบิลด์ใหม่; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **แก้ลูป `RETRY` เมื่อ `selfieStorageKey` หมดอายุบนเซิร์ฟเวอร์ (`selfieStorageKey does not reference an uploaded file.`):**
  - เพิ่ม `AttendanceService.isMissingUploadedPhotoError` และ `AttendanceService.recoverFromMissingUploadedPhoto` ใน `lib/services/attendance_service.dart` เพื่อตรวจสอบกรณีเซิร์ฟเวอร์ตอบว่าไฟล์รูปเดิมตาม `selfieStorageKey` ไม่มีอยู่แล้ว: หากไฟล์รูปในเครื่อง (`photoFilePath`) ยังอยู่ จะล้าง `selfieStorageKey` และหมุน `uploadRequestId` ใหม่เพื่อให้แอปอัปโหลดรูปเดิมซ้ำอัตโนมัติ 1 ครั้ง; หากไฟล์รูปในเครื่องไม่อยู่แล้ว จะล้างคิว `ems.pendingAttendanceRequest.<userId>` ทิ้งทันทีเพื่อปลดล็อกให้กลับไปถ่ายรูปใหม่ได้
  - ปรับ `_checkIn` ใน `lib/screens/attendance_screen.dart` ให้เรียก `recoverFromMissingUploadedPhoto()` เมื่อเจอ error นี้ พร้อม guard `allowMissingPhotoRetry` กันวนลูป และแสดงข้อความ 3 ภาษาแนะนำให้กดลงเวลาใหม่เมื่อต้องถ่ายรูปใหม่
  - **ปัญหาที่พบและวิธีแก้ไข:** ชุดทดสอบใหม่ `test/attendance_selfie_recovery_test.dart` เดิมใช้ key `ems.pendingAttendance.<userId>` และ constructor แบบ positional บน `AttendanceApiException` → แก้เป็น key จริง `ems.pendingAttendanceRequest.<userId>` และ named parameter `message:` จนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (3 ไฟล์ที่แก้/เพิ่ม) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/attendance_selfie_recovery_test.dart test/attendance_screen_checkin_test.dart test/attendance_service_test.dart` ผ่านครบ **38/38 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบนทั้ง `f7edc900` (`app-arm64-v8a-release.apk`) และ `emulator-5554` (`app-x86_64-release.apk`) แล้ว, และอัปเดต APK + `version.json` (`versionCode: 2003`) ใน `atten_install` พร้อม push แล้ว; ตรวจ `README.md` แล้วภาพรวมโปรเจกต์ไม่เปลี่ยน
  - **หมายเหตุ:** บันทึกแจ้งเตือนฝั่ง Backend ที่กำลังจะย้าย `teamMemberId` → `userId` ตามรายงาน `teamMemberId_removal.txt` (ยังไม่ได้แก้ในแอปเพราะ Backend ล่าสุดยังไม่ deploy)

## บันทึกงานวันศุกร์ที่ 11 ธันวาคม 2026

### 13:00–15:00
- **เพิ่มการดึงและแสดงผล `nickname` จาก EMS API (`userProfile.nickname` / `nickname`):**
  - เพิ่ม `AuthService.extractNickname`, `AuthService.fullName`, `AuthService.preferredDisplayName` และ `RecentAccount.displayName` ใน `lib/services/auth_service.dart` เพื่ออ่านชื่อเล่นจากระดับบนสุดหรืออ็อบเจกต์ซ้อน (`userProfile`, `employee`, `profile`) และ fallback เป็นชื่อจริงหรือ `username` เมื่อไม่มี
  - ปรับการแสดงผลในจุดที่ต้องการความรวดเร็วเป็น `nickname` เป็นหลัก (`AppQuickDrawer`, `AttendanceScreen`, `SplashScreen`, `TechnicianJobsScreen`, `SavedAccountsScreen`, `TechnicianService`, `LeaveService`) ส่วน `ProfileScreen` แสดงทั้งชื่อจริงและชื่อเล่น (`ชื่อจริง (ชื่อเล่น)`) พร้อมแถว `Nickname` ในกลุ่ม `Account & Employment` และคงชื่อเต็มตามกฎหมายใน `LeavePdfBuilder`, `EarningsTrialTab`, `AppearanceSettingsScreen`
  - **ปัญหาที่พบและวิธีแก้ไข:** ชุดทดสอบใหม่ `test/nickname_display_test.dart` เดิมเรียก `SecureTokenStore.debugOverrideStorage` และ `AuthService.saveToken` ซึ่งไม่มีจริง → ปรับมาใช้ `SharedPreferences.setMockInitialValues({'ems.authToken': ...})` และ `dotenv.loadFromString(...)` ตามสถาปัตยกรรมจริงของ `SecureTokenStore` จนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ 84 `info` จาก SDK), `flutter test test/nickname_display_test.dart test/auth_service_test.dart test/leave_service_test.dart test/ui_refresh_test.dart test/technician_attendance_test.dart` ผ่านครบ **117/117 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งลง `emulator-5554` (`app-x86_64-release.apk`) แล้ว (ยังไม่ได้เชื่อมต่อมือถือจริงในรอบนี้), อัปเดต APK + `version.json` (`versionCode: 2002`) ใน `atten_install` และ push แล้ว; ตรวจ `README.md` แล้วภาพรวมโปรเจกต์ไม่เปลี่ยน

## บันทึกงานวันพฤหัสบดีที่ 10 ธันวาคม 2026

### 13:00–15:00
- **แผนงานรอทำใน Patch ถัดไป (ยังไม่เริ่มพัฒนา):**
  - **ระบบเบิกของ/วัสดุสำหรับช่างใน Work Order:** ให้ช่างสามารถกดเบิกของได้ตลอดเวลาภายใน Work Order นั้น (ยังไม่ทำในรอบนี้ เก็บไว้ทำใน Patch ถัดไป)
  - หมายเหตุ: อัปเดตเอกสารเท่านั้น ไม่ได้แก้โค้ด Dart หรือบิลด์ APK ใหม่ และตรวจ `README.md` แล้วภาพรวมโปรเจกต์ไม่เปลี่ยน

## บันทึกงานวันอังคารที่ 8 ธันวาคม 2026

### 13:00–15:00
- **เพิ่มระบบลาครึ่งวัน (ครึ่งวันเช้า / ครึ่งวันบ่าย `0.5 วัน`):**
  - เพิ่ม `LeaveDayOption` (`fullDay`, `halfMorning`, `halfAfternoon`) ใน `WorkTrialStore` (`lib/services/work_trial_store.dart`) และ `LeaveService` (`lib/services/leave_service.dart`): ส่ง `days: 0.5` และ `endDate == startDate` พร้อมคำนำหน้า `[Half-day Morning]` / `[Half-day Afternoon]` ใน `reason` เพื่อส่งเข้า `POST /leave` โดยไม่เปลี่ยน schema ของ Backend, อนุญาตให้บันทึกแบบร่างครึ่งวันเช้าและบ่ายในวันเดียวกันได้, และแปลงข้อมูลกลับมาแสดงผลถูกต้อง
  - เพิ่มตัวเลือก 3 ปุ่ม (`เต็มวัน` / `ครึ่งวันเช้า (0.5 วัน)` / `ครึ่งวันบ่าย (0.5 วัน)`) ใต้สวิตช์วันเดียวใน `LeaveTrialTab` (`lib/screens/leave_trial_tab.dart`), แสดงผลบนการ์ดใบลา (`leave_trial_tab.dart`, `leave_drafts_screen.dart`, `leave_approval_screen.dart`), และแสดง `0.5 (ครึ่งวันเช้า/บ่าย)` / `0.5 (Morning/Afternoon)` ใน PDF ใบลา (`leave_pdf_builder.dart`)
  - **ปัญหาที่พบและวิธีแก้ไข:** เทสต์ `half-day morning option` ใน `work_trial_screen_test.dart` เคยค้างเมื่อใช้ `trial-user` ร่วมกับเทสต์ก่อนหน้าใน `FakeAsync` → แยกใช้ user เฉพาะสำหรับเทสต์ครึ่งวันเช้าและเพิ่ม `ensureVisible` ช่องเหตุผลจนผ่านครบ
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (7 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/leave_service_test.dart test/work_trial_store_test.dart test/work_trial_screen_test.dart test/leave_approval_test.dart test/leave_pdf_builder_test.dart` ผ่านครบ **32/32 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบนทั้ง `f7edc900` (`arm64-v8a`) และ `emulator-5554` (`x86_64`) แล้ว, และอัปเดต APK + `version.json` ใน `atten_install` (`33908c3`) พร้อม push ขึ้น GitHub แล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันจันทร์ที่ 7 ธันวาคม 2026

### 08:00–10:00
- **เพิ่มข้อความแจ้งเตือนช่วงทดลองใช้งานบนหน้าประมาณการเงินเดือนและ Pay Simulator (`earnings_trial_tab.dart`, `pay_calculator_screen.dart`):**
  - เพิ่มแบนเนอร์ `Key('earnings-trial-disclaimer')` และ `Key('pay-simulator-trial-disclaimer')` ด้านบนของหน้าประมาณการค่าแรงและหน้าคำนวณค่าแรงเอง (รองรับ 3 ภาษา EN/TH/MY) เพื่อแจ้งว่าอยู่ในช่วงทดลองใช้งาน ตัวเลขอาจคลาดเคลื่อนได้ และให้อ้างอิงสลิป HR/บัญชีเป็นหลัก (ไม่กระทบสูตรคำนวณหรือ API)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (2 ไฟล์) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/work_trial_screen_test.dart test/pay_calculator_screen_test.dart` ผ่านครบ **11/11 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบน `emulator-5554` แล้ว (`f7edc900` ยังไม่พบใน `adb devices`), และอัปเดต APK + `version.json` ใน `atten_install` (`1b7077b`) พร้อม push ขึ้น GitHub แล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ถอยหน้าประวัติการทำงานช่างกลับเป็นแบบเดิม (`git revert 0ad1051`):**
  - นำ `TechnicianHistoryDetailScreen` และแกลเลอรีรูปภาพรายงานในประวัติออก กลับมาใช้การกดขยายดูข้อความรายละเอียดงาน/ปัญหาที่พบ/งานค้างต่อบนการ์ดเดิม เนื่องจากรูปภาพรายงานเก่าบนเซิร์ฟเวอร์โหลดไม่ได้ (ขึ้นไอคอนรูปแตก)
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (`lib/screens/technician_history_screen.dart`, `lib/services/technician_service.dart`) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **83/83 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบน `emulator-5554` แล้ว (มือถือ `f7edc900` ไม่ได้เชื่อมต่อระหว่างติดตั้ง), และอัปเดต APK + `version.json` ใน `atten_install` (`6c8db8e`) พร้อม push ขึ้น GitHub แล้ว; คืนค่า `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **เพิ่มหน้าดูรายละเอียดข้อความและรูปภาพที่ส่งในประวัติการทำงานช่าง (`TechnicianHistoryDetailScreen` + Zoom Gallery):**
  - ขยาย `TechnicianHistoryItem` (`lib/services/technician_service.dart`) ให้เก็บ `photoUrls`, `checkInSelfieStorageKey`, `checkOutSelfieStorageKey` จาก `photos` ของรายงานและข้อมูลกะ
  - ปรับ `TechnicianHistoryScreen` (`lib/screens/technician_history_screen.dart`) ให้เมื่อกดการ์ดประวัติที่มีรายงาน จะเปิดหน้าใหม่ `TechnicianHistoryDetailScreen` (อ่านอย่างเดียว ไม่มีปุ่มแก้ไขเพราะระบบแก้ไขใช้การตีกลับจากอีกฝั่ง) แสดงข้อมูลกะ ข้อความรายละเอียดงานที่ส่ง ปัญหาที่พบ งานค้างต่อ และรูปภาพที่ส่งทั้งหมด (พร้อมป้ายแยกรูป `เช็กอิน`/`เช็กเอาต์`) โดยกดที่รูปเพื่อเปิด `_HistoryPhotoViewerScreen` ปัดเลื่อนและซูมเต็มจอได้
  - **ปัญหาที่พบและวิธีแก้ไข:** รอบแรกใช้การกางการ์ดในหน้าเดิมและผู้ใช้ต้องการให้กดแล้วเด้งไปหน้ารายละเอียดแยก → ย้ายเป็นหน้า `TechnicianHistoryDetailScreen` พร้อมคง `Key` และข้อความที่เทสต์เดิมตรวจสอบไว้ครบถ้วน
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` (`lib/screens/technician_history_screen.dart`) ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/technician_history_photos_test.dart test/report_revision_test.dart` ผ่านครบ **18/18 ข้อ** (และชุดเต็มรวม `technician_attendance_test.dart` ผ่าน **85/85 ข้อ** ก่อนถอดปุ่มแก้ไขฉบับร่างในหน้าอ่านอย่างเดียว), บิลด์ Release split-per-ABI สำเร็จ, ติดตั้งเปิดบน `emulator-5554` แล้ว (มือถือ `f7edc900` ไม่ได้เชื่อมต่อระหว่างติดตั้ง), และอัปเดต APK + `version.json` ใน `atten_install` (`7387cac`) พร้อม push ขึ้น GitHub แล้ว; อัปเดต `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## บันทึกงานวันเสาร์ที่ 5 ธันวาคม 2026

### 13:00–15:00
- อัปเดต APK ทั้งสาม ABI และ checksum ในเว็บดาวน์โหลดจาก Release บิลด์ล่าสุด พร้อม push repo atten_install ที่ commit `ee24b52` ตรวจ SHA-256 ของไฟล์ทั้งสามที่ดาวน์โหลดจากเว็บจริงตรงกับบิลด์แล้ว; README โปรเจกต์แอปไม่มีเนื้อหาที่ต้องเปลี่ยน ยังไม่ได้ทดสอบ workflow รายงานกับ Backend จริง

- ติดตั้งและเปิด Release APK arm64 จากบิลด์ที่ผ่านเทสต์ 288 ข้อบนมือถือ RMX3371 สำเร็จตามคำขอ ตรวจ README แล้วไม่ต้องเปลี่ยนเนื้อหาเพิ่มเติม ยังไม่ได้ทดสอบเช็กอินและส่งรายงานจริงบนมือถือ

- เพิ่มการแสดงรูป Check-in และ Check-out ของ work session แยกป้ายในหน้ารายงาน พร้อมแนบ storage key ของรูปที่มีใน `photos` ตามด้วยรูปผลงานเดิม ก่อนหน้านี้แอปส่งรูปไปกับกะแต่ไม่เก็บ field ไว้ในโมเดลรายงาน หากข้อมูลรูปไม่ครบให้ตรวจรายละเอียดกะผ่าน API และแสดงสถานะเมื่อโหลดไม่ได้ โดยรูปผลงานยังต้องแนบอย่างน้อย 1 รูป
- หน้าแก้รายงานตีกลับรักษารูปเดิมแม้พรีวิวไม่ได้ แสดงป้ายเช็กอิน/เช็กเอาต์เมื่อจับคู่กับข้อมูลกะได้ และนับรูปผลงานแยกจากรูปลงเวลา จึงเพิ่มรูปผลงานได้สูงสุด 4 รูปตามเดิม รายงานอาจมีรูปลงเวลา 2 รูปบวกผลงาน 4 รูป
- ทดสอบ mapping, request จำลอง, แสดงป้าย, แนบรูปเดิม, รูปโหลดไม่ขึ้น และแก้รายงานผ่านแล้ว analyzer ไม่มี error/warning เหลือ SDK deprecation info; เทสต์ทั้งชุดผ่าน 288 ข้อ ข้าม 1 ข้อ บิลด์ Release และติดตั้งเปิดบน emulator-5554 แล้ว ตรวจและอัปเดต README กับ DESIGN
- ยังไม่ได้ทดสอบส่งจริงด้วยบัญชีช่างหรือเปิดรูปบน Ship Repair ต้องยืนยันกับ Backend ว่ายอมรับ attendance storage keys ใน report photos และสิทธิ์ผู้ดูรายงานโหลดรูปได้ รวมถึงจำนวนรูปสูงสุด ภาพ emulator รอบนี้เป็นหน้า Attendance ของบัญชี Office ไม่ใช่ภาพหน้ารายงานช่าง บิลด์ยังใช้ Debug signing ตามข้อจำกัดเดิม
### 10:00–12:00 (ต่อเนื่องหลัง 12:00)
- แก้การเก็บโทเคนเมื่อ secure storage ล้มเหลว โดยหยุดบันทึกโทเคนใหม่ลง SharedPreferences ในแอปจริง แยกบัญชีล่าสุดจากตัวโทเคน และจำสถานะออกจากระบบไว้เมื่อที่เก็บเข้ารหัสลบไม่สำเร็จ โทเคนแบบเก่าจะย้ายหรือล้างเมื่ออ่านบัญชีนั้น หากย้ายไม่ได้ต้องเข้าสู่ระบบใหม่
- หากโหลดประวัติใบลาล้มเหลวหรือรูปแบบข้อมูลไม่ถูกต้อง ให้แสดงสถานะและปุ่มลองใหม่ พร้อมระงับการส่งจนกว่าจะตรวจประวัติได้ โดยยังบันทึกแบบร่างได้
- เมื่อผลส่งใบลาไม่แน่นอน ให้จำสถานะค้างแยกตามบัญชีและไม่ส่งซ้ำอัตโนมัติ แสดงให้รีเฟรชประวัติและยืนยันผลกับ HR ก่อนปลดล็อก เมื่อรายงานช่างค้าง ให้ตรวจรายงานที่ผูกกับกะ หากพบว่าได้รับแล้วให้ยืนยันจบและลบแบบร่างในเครื่อง หากไม่พบให้ผู้ดูแลยืนยันก่อนเปิดส่งใหม่ พร้อมตรวจ API อีกครั้งก่อนปลดล็อก
- ตรวจ analyzer ไม่มี error/warning มี SDK deprecation info; เทสต์ทั้งชุดผ่าน 283 ข้อ ข้าม 1 ข้อ โดยจำลอง API และ secure storage; บิลด์ Release split-per-ABI และติดตั้งเปิดบน emulator-5554 สำเร็จ ตรวจ README และอัปเดตจำนวนเทสต์แล้ว
- ยังต้องให้ Backend ยืนยัน idempotency หรือเงื่อนไขป้องกันซ้ำของคำขอใบลาและรายงานสำหรับหลายเครื่อง การยืนยันด้วยผู้ดูแลไม่รับประกันการส่งพร้อมกัน และยังไม่ได้ทดสอบ workflow กับ API จริงหรือบนมือถือในรอบนี้ บิลด์เครื่องนี้ยังใช้ Debug signing ตามข้อจำกัดเดิม
### 08:00–10:00
- **ยกระดับ `README.md` เต็มรูปแบบ (Animated Hero + Shift Lifecycle + Architecture Blueprint SVG) + อัปโหลดขึ้น GitHub (`cirrus/main` และ `origin/main`):**
  - อัปเกรด `docs/assets/readme-hero.svg` (`1200×320`) เพิ่มแอนิเมชัน sonar pulse, การ์ดสถานะ `ON SITE · WO-0042` และ stack pills
  - สร้าง `docs/assets/readme-shift-flow.svg` (`1200×210`) แสดงขั้นตอนงานช่าง 4 จังหวะ (`ASSIGNED → ON SITE → ON BREAK → REPORT`) และ `docs/assets/readme-architecture.svg` (`1200×250`) แสดงสถาปัตยกรรม Flutter Client + Encrypted Storage + EMS REST API + Android Native Engine (งานเอกสารและ SVG เท่านั้น ไม่ได้แก้โค้ด Dart หรือบิลด์ APK ใหม่)
- **อัปเกรด `README.md` + เพิ่มภาพโชว์ 3 ธีม (`docs/assets/readme-themes.svg`) + อัปโหลดขึ้น GitHub (`cirrus/main` และ `origin/main`):**
  - เพิ่ม badge **Download APK** และลิงก์ไปยังพอร์ทัลดาวน์โหลด `https://atten-install.vercel.app/` ใน `README.md`
  - สร้าง `docs/assets/readme-themes.svg` (`1200×240`) แสดงตัวอย่าง 3 ธีม (`Marine Default`, `Pure White`, `Obsidian Black`) พร้อมรหัสสีและตัวอย่างการ์ดงานช่าง
  - อัปเดตเนื้อหาโมดูลและแผนภาพให้ตรงกับฟีเจอร์ล่าสุด (แจ้งเตือนงานใหม่เบื้องหลัง/ทุกแท็บ, กันกดซ้ำ, กู้คืนรายงานตีกลับ) — งานเอกสารและรูป SVG เท่านั้น ไม่ได้แก้โค้ด Dart หรือบิลด์ APK ใหม่

## บันทึกงานวันศุกร์ที่ 4 ธันวาคม 2026

### 15:00–17:00
- แก้การส่งใบลาที่สำเร็จแล้วแต่โหลดประวัติใหม่ล้มเหลวจนดูเหมือนส่งไม่สำเร็จ: เก็บรายการที่ได้รับไว้ แสดงผลส่งสำเร็จและแจ้งให้รีเฟรชประวัติภายหลัง ลดการกดส่งซ้ำโดยเข้าใจผิด
- กรณี Backend ปฏิเสธรายงานเพราะต้องยืนยันสถานะงาน ให้ล้างสถานะรอยืนยันก่อนตรวจสถานะ และตั้งสถานะใหม่ก่อนส่งซ้ำเมื่อยืนยันสำเร็จ ป้องกันการติดค้างเมื่อคำขอถูกปฏิเสธแน่นอน โดยยังไม่ส่งซ้ำเมื่อผลคำขอไม่แน่นอน เพราะยังไม่มีหลักฐานว่า Backend รองรับ idempotency สำหรับรายงาน
- ตรวจ analyzer เฉพาะไฟล์ที่เปลี่ยน ไม่มี error/warning (มี deprecation info); ทดสอบทั้งชุดผ่าน 272 ข้อ ข้าม 1 ข้อ; build Release split-per-ABI และติดตั้งเปิดบน emulator-5554 กับมือถือ RMX3371 สำเร็จ ใช้ API จำลองในการทดสอบ ยังไม่ได้ตรวจ workflow จริงสองเครื่อง บิลด์บนเครื่องนี้ใช้ Debug signing ตามการตั้งค่าปัจจุบัน ตรวจ README และปรับจำนวนเทสต์แล้ว
- Requirement เบิกเงินล่วงหน้า ยอดวันลาคงเหลือ และสิทธิ์หัวหน้าช่างยังเป็นงานรอ ตามที่ผู้ใช้สั่งยังไม่เริ่มทำ
### 13:00–15:00
- **เพิ่มหน้าเว็บสำหรับดาวน์โหลดแอป (`https://atten-install.vercel.app/`):** จัดทำหน้า Download เผื่อไว้สำหรับการติดตั้ง/แจกจ่ายแอปฝั่งผู้ใช้ภายนอก (บันทึกเอกสารเท่านั้น ไม่ได้แก้ไขโค้ดใน repo หรือบิลด์ APK ใหม่ และตรวจ `README.md` แล้วภาพรวมโปรเจกต์ไม่เปลี่ยน)

### 10:00–12:00
- ติดตั้งและเปิด Release บนมือถือ RMX3371 หลังเชื่อมต่อสาย USB ตามคำขอ ใช้ APK arm64 จากบิลด์ที่ผ่านเทสต์ 269 ข้อในรอบเดียวกัน; ตรวจ README แล้วไม่มีเนื้อหาที่ต้องเปลี่ยนเพิ่มเติม ยังไม่ได้ทดสอบการใช้งานจริงพร้อมกันสองเครื่อง

- ลดการส่งรายงานซ้ำจากเครื่องเดียว: ปิดปุ่มส่งตั้งแต่เริ่มบันทึกแบบร่าง ก่อนหน้านี้มีช่วงรอที่กดส่งซ้ำได้ หากบันทึกไม่สำเร็จให้ปลดปุ่มและแจ้งผู้ใช้
- เมื่อเริ่มงานแล้ว API ตอบ 409 ให้โหลดสถานะใหม่และแจ้งตรวจสอบก่อนลองอีกครั้ง โดยไม่ระบุสาเหตุที่ยังยืนยันไม่ได้ ทดสอบด้วย API จำลอง; ยังไม่ยืนยันการป้องกันคำขอพร้อมกันข้ามเครื่องหรือ API แสดงและออกจากระบบอุปกรณ์ ต้องให้ Backend ยืนยัน
- ตรวจ analyzer ไม่มี error/warning (มี deprecation info), ชุดทดสอบผ่าน 269 ข้อ ข้าม 1 ข้อ, build Release split-per-ABI และติดตั้งเปิดบน emulator-5554 สำเร็จ ยังไม่ได้ทดสอบพร้อมกันด้วยสองเครื่องจริง ตรวจ README และปรับจำนวนเทสต์แล้ว
### 08:00–10:00
- บิลด์ Release จาก commit `ed464c4` และติดตั้งเปิดบนมือถือ RMX3371 สำเร็จตามคำขอ โดยใช้ผล analyzer และเทสต์ 268 ข้อ ข้าม 1 ข้อจากรอบแก้ไขก่อนหน้า ตรวจ README แล้วไม่มีเนื้อหาที่ต้องเปลี่ยน การติดตั้งไม่ได้ทดสอบ workflow จริงเพิ่มเติม
- ตามที่ผู้ใช้ยืนยันให้นำกล่องแจ้งเตือนและปุ่มยืนยัน Check Out ย้อนหลังออกจากหน้า Attendance หลังเกิดรายการค้างเก่าที่ทำให้เข้าใจผิด ทดสอบแบบจำลองกับ Office และช่างแล้วว่าไม่เปิดกล่องและไม่ส่งคำขอยืนยันย้อนหลัง ทั้งยังคงการลงเวลาและประวัติเดิมไว้ ตรวจ analyzer ไม่มี error/warning ทดสอบทั้งชุดผ่าน 268 ข้อ ข้าม 1 ข้อ บิลด์ Release และติดตั้งเปิดบน emulator-5554 แล้ว ตรวจ README และอัปเดต DESIGN กับ PROJECT_STRUCTURE รายการก่อนหน้าด้านล่างเป็นประวัติของเวอร์ชันก่อนการนำออก
- ปรับจังหวะส่งรายงานใหม่ให้แอนิเมชันโหลดแสดงอย่างน้อย 900 ms และค้างสถานะสำเร็จ 1 วินาทีบนอุปกรณ์ตามที่ขอ โดยข้ามเวลารอเมื่อเปิด Reduce Motion การส่ง API เริ่มตามเดิมและแสดงสำเร็จหลังได้รับผลสำเร็จ
- แก้กล่อง Leave Check-Out เดิมบอกว่าเป็น “เมื่อวาน” แม้ API ส่งวันเก่า และรีเฟรชทำให้เตือนวันเดิมซ้ำ เปลี่ยนข้อความให้แสดงวันที่จริง เพิ่มปุ่มตรวจสอบภายหลัง และไม่เปิดซ้ำวันเดิมเมื่อรีเฟรชภายในหน้าจอเดียวกัน โดยไม่ยืนยันรายการแทนผู้ใช้ ภาพที่ได้รับระบุวันที่ 21 พ.ย. จึงยังยืนยันไม่ได้ว่า Backend ประเมินรายการค้างถูกต้องหรือไม่
- ตรวจ analyzer ไม่มี error/warning เทสต์กรณีวันเก่าและรีเฟรชผ่าน 7 ข้อ เทสต์ทั้งชุดผ่าน 268 ข้อ ข้าม 1 ข้อ บิลด์ Release และติดตั้งเปิดบน emulator-5554 แล้ว ตรวจ README และอัปเดต DESIGN แล้ว หลังติดตั้งไม่พบกล่องรายการค้างบนหน้าจอ จึงยังไม่ได้ตรวจ popup ด้วยรายการจริง และยังไม่ได้ส่งรายงานจริงเพื่อดูความเร็วแอนิเมชัน
- เพิ่มหน้าต่างกลางจอแสดงงานที่มอบหมายและยังรับได้เมื่อเปิดหรือกลับเข้าแอป พร้อมจำนวนงานและปุ่มดูงาน เดิมแจ้งเฉพาะงานที่เพิ่งเพิ่มจึงไม่เตือนงานเดิมเมื่อเปิดใหม่ แยกข้อความงานที่รออยู่จากงานใหม่และหลีกเลี่ยงหน้าต่างซ้อน หากมีรายงานค้างจะให้จัดการรายงานก่อนแล้วจึงตรวจเตือนใหม่
- เทสต์แจ้งเตือนเปิดแอปและกลับเข้าแอปด้วยข้อมูลจำลอง ผ่านเทสต์ทั้งชุด 267 ข้อ ข้าม 1 ข้อ และ analyzer ไม่มี error/warning รอบแรกพบเทสต์ auth ไม่เริ่ม Flutter binding จึงเพิ่มในตัวทดสอบ และเทสต์รูปแบบร่างเจอไฟล์ชั่วคราวถูกใช้งาน จึงรันชุดใหม่แบบทีละไฟล์จนผ่าน บิลด์ Release และติดตั้งเปิดบน emulator-5554 แล้วตามที่ขอ ยังไม่ได้ยืนยัน popup ด้วยงานจริง ตรวจและอัปเดต README กับ DESIGN แล้ว

## บันทึกงานวันพฤหัสบดีที่ 3 ธันวาคม 2026

### 15:00–17:00
- **แจ้งเตือนงานใหม่เข้าทั้งนอกแอป (Android Background Polling) และ Pop-up ในแอปทุกแท็บ:**
  - เพิ่ม `NewJobTracker` (`lib/services/new_job_tracker.dart`) จำ baseline รายการงานที่เช็กอินได้แยกตาม `userId` ใน `SharedPreferences` (`ems.knownJobIds.<userId>`) เพื่อจับงานใหม่รวมถึงกรณีงานเดิมถูกมอบหมายจาก `isMine: false → true`, เพิ่ม `NewJobPopupDialog` (`lib/widgets/new_job_popup_dialog.dart`) แสดงรหัสงาน ชื่องาน ชื่อเรือ เตือนสแกนเข้างาน และปุ่ม `ดูงานนี้` / `ไว้ทีหลัง` พร้อมสั่นและเสียงเตือน, เชื่อมเข้า `AttendanceScreen` และ `MainShell` (โพลต่อเมื่ออยู่แท็บ History/Pay & Leave/Profile), และเพิ่ม `NewJobPollReceiver.kt` (`android/app/src/main/kotlin/com/cirrusgroup/ems/NewJobPollReceiver.kt`) + `MainActivity.kt` + `AndroidManifest.xml` สำหรับโพลเบื้องหลังผ่าน `AlarmManager` และขอสิทธิ์ `POST_NOTIFICATIONS` ล่วงหน้าบน Android 13+ (ล้าง credential อัตโนมัติเมื่อปิดสวิตช์หรือออกจากระบบ)
  - **ปัญหาที่พบและวิธีแก้ไข:** เดิม `AttendanceScreen` เก็บ `_knownTechJobIds` รวมทุกงานในบริษัททำให้งานที่เปลี่ยนเป็นของตัวเองไม่เด้ง และ in-memory cache ค้างข้ามเทสต์เมื่อ `SharedPreferences` ถูกรีเซ็ต → ยึด baseline จาก `SharedPreferences` โดยตรง, ปรับ assertion ใน `test/new_job_alerts_test.dart`, และเพิ่มป้ายกำกับ `SettingsScreen`
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test test/new_job_alerts_test.dart test/technician_attendance_test.dart test/settings_screen_test.dart` ผ่านครบ **73/73 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งลง `f7edc900` (`arm64-v8a`) กับ `emulator-5554` (`x86_64`) แล้ว; อัปเดต `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **เพิ่ม Hero Banner SVG เฉพาะโปรเจกต์ (`docs/assets/readme-hero.svg`) และปรับ `README.md` ระดับ Flagship + อัปโหลดขึ้น GitHub (`cirrus/main` และ `origin/main`):** สร้างแบนเนอร์ SVG โทน Cirrus Navy/Teal พร้อมโลโก้ 6 บล็อก `cirrus GROUP`, แถบสรุป 4 คอลัมน์, ตาราง 2×2, `<details>` สำหรับ Architecture/Quick Start และ GitHub `[!NOTE]` callout (งานเอกสาร/รูปประกอบเท่านั้น ไม่ได้แก้โค้ด Dart หรือบิลด์ APK ใหม่)
- **ยกระดับ `README.md` (Grid 2×2 + Mermaid Architecture) + อัปโหลดขึ้น GitHub (`cirrus/main` และ `origin/main`):** ปรับ `README.md` ให้สมดุล (~82 บรรทัด) เพิ่ม badge `Tests 261 passing`, การ์ด 2×2 (`Smart Attendance` / `Field Technician Flow` / `Pay & Leave Suite` / `Hardened & Multilingual`), และแผนภาพ `Mermaid` 5 โหนด (งานเอกสารเท่านั้น ไม่ได้แก้โค้ดหรือบิลด์ APK ใหม่)
- **กระชับ `README.md` ให้สั้นและคมขึ้น + อัปโหลดขึ้น GitHub (`cirrus/main` และ `origin/main`):** ปรับเนื้อหา `README.md` ให้สั้นลงเหลือ ~45 บรรทัดโดยคงโลโก้ Cirrus Group, badges โทน Navy/Teal, ตาราง Capabilities 4 แถว, Quick Start/Build และสารบัญเอกสาร (งานเอกสารเท่านั้น ไม่ได้แก้โค้ดหรือบิลด์ APK ใหม่)
- **การ์ดงานช่างต่อเนื่องครบ 4 จังหวะ + Shared-Element Transition เปิดหน้ารายงาน (ข้อ 1):**
  - รวมการ์ดงานบนหน้า Attendance (`lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`) ให้รหัสงาน ชื่อเรือ และชื่องานอยู่ตำแหน่งหัวการ์ดเดิมตลอดทั้ง 4 สถานะ (เลือกงาน/เริ่มกะ → กำลังทำงานพร้อมตัวจับเวลาและปุ่มพัก/จบกะ → พักเบรกพร้อมกรอบสีอำพันและปุ่มทำต่อ → รายงานค้างส่ง) และเชื่อมหัวการ์ดเข้ากับหน้ารายงาน (`lib/screens/technician_report_screen.dart`) ด้วย shared-element `Hero` transition
  - **ปัญหาที่พบและวิธีแก้ไข:** ระหว่างขยาย `Hero` เข้าหน้ารายงานพบ RenderFlex overflow ชั่วขณะใน `flightShuttleBuilder` → ปรับให้ค่อยๆ เผยเนื้อหาตามพื้นที่ของการ์ดระหว่างเปลี่ยนหน้าจนผ่านครบทั้งหมด
  - **ผลตรวจ:** `flutter analyze --no-fatal-infos` ผ่าน (0 error, 0 warning, เหลือเฉพาะ SDK `info`), `flutter test` ทั้งชุดผ่าน **261 ข้อ (ข้าม 1 ข้อ)**, บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิดบน `f7edc900` กับ `emulator-5554` แล้ว; อัปเดต `DESIGN.md` และตรวจ `README.md` แล้ว

### 13:00–15:00
- เพิ่มแสงสีเขียวตามขอบแถบนำทางระหว่างเปลี่ยนแท็บ ให้จุดลงเวลาและเส้นเชื่อมเปลี่ยนตามสถานะ และเปลี่ยนภาพแนบจาก dialog เป็นหน้าดูรูปที่ขยายจาก thumbnail และย่อกลับ พร้อมซูมและลดการเคลื่อนไหว ใช้ตัวอย่าง 21st.dev ใน DESIGN เป็นแนวทาง ตรวจ README แล้ว ทดสอบผ่าน 261 ข้อ ข้าม 1 ข้อ รวมเปิดภาพจากแบบร่างแล้วกลับมาพบรูปและข้อความเดิม ตรวจวิดีโอสลับแท็บจาก Release บน emulator และเปิดแอปบน RMX3371 หลังติดตั้งสำเร็จทั้งสองเครื่อง ยังไม่ได้วัด FPS
- ปรับรายการงาน รายละเอียด และฟอร์มรายงานเป็นแนว Marine Workshop เดิมงานตามกำหนดกับรายงานตีกลับใช้สีใกล้กัน จึงแยกงานตามกำหนดเป็นฟ้าเทา งานกำลังทำเป็นเขียว และรายงานตีกลับเป็นอำพัน พร้อมแสดงเหตุผลล่าสุดก่อนเปิดหน้าแก้ไข เพิ่มไอคอนหัวข้อและวงความคืบหน้ารอบโลโก้เมื่อส่งรายงาน ปุ่มหลัก/รองใช้การยุบตอนกด การ์ดรอข้อมูลหยุด ticker เมื่อเปิดลดการเคลื่อนไหว และแถบพักงานตัดบรรทัดตามพื้นที่
  - ตรวจภาพสามหน้าด้วยข้อมูลจำลอง เทสต์ทั้งแอป 261 ข้อผ่าน ข้าม 1 ข้อ ตรวจการแสดงเหตุผลและเปิดรายงานเดิมแยกอีกครั้งผ่าน Analyzer ไม่มี error/warning บิลด์ Release พร้อมติดตั้งและเปิดบน emulator-5554 และ RMX3371 สำเร็จ รอบนี้ไม่ได้สร้างรายงานในระบบจริงหรือวัดเฟรมเรต ตรวจ README แล้วและอัปเดต DESIGN
- ปรับหน้ารายการงานให้การ์ดรายงานตีกลับเด่นขึ้น เพิ่มพื้นที่แตะตัวกรองเป็น 48 px และแสดงข้อความเมื่อค้นหาไม่พบหรือไม่มีงานตามสถานะ พร้อมปุ่มกลับไปดูทั้งหมด ปัญหาเดิมคือหน้าว่างใช้ข้อความเดียวกันทุกตัวกรอง ทำให้เข้าใจสถานะผิด เพิ่มการระบุสถานะตัวกรองสำหรับระบบอ่านหน้าจอและตรวจปุ่มล้างตัวกรองด้วย widget test
- หน้ารายงานรองรับข้อความยาวในส่วนข้อมูลงาน และแจ้งขั้นตอนการส่งให้ระบบอ่านหน้าจอ ตรวจ README แล้วและอัปเดต DESIGN; analyzer ไม่มี error/warning, เทสต์ทั้งแอปผ่าน 261 ข้อ ข้าม 1 ข้อ, บิลด์ Release และติดตั้ง emulator-5554 กับ RMX3371 สำเร็จ ตรวจหน้าว่างภาษาไทยด้วยภาพ widget test จำลอง บัญชีที่เปิดบน emulator เป็น Office จึงยังไม่ได้ตรวจหน้าช่างด้วยข้อมูลงานจริง และยังไม่ได้วัดเฟรมเรต

### 10:00–12:00
- **ปรับโฉม `README.md` ให้เป็นทางการและทันสมัย + อัปโหลดขึ้น GitHub ทั้ง Organization และส่วนตัว:**
  - ออกแบบ `README.md` ใหม่ให้กระชับและเป็นระเบียบ (โลโก้ `lib/assets/cirrus_group_logo.png`, badges Flutter/Dart/Android/EN|TH|MY โทน Navy/Teal, ตาราง Core Capabilities 4 กลุ่ม, Quick Start & Release Build, สารบัญเอกสาร, และ Notes & Scope) — งานเอกสารเท่านั้น ไม่ได้แก้โค้ดหรือบิลด์ APK ใหม่ และ push ขึ้น `cirrus/main` กับ `origin/main` แล้ว
- บน RMX3371 เมื่อกดยืนยันออกแล้วเปิดจากไอคอน Android ดึงหน้า Attendance เดิมกลับมา ปรับเฉพาะปุ่มยืนยันออกให้ปิด task ผ่าน MainActivity ตรวจ Release ทั้งมือถือและ emulator โดยกดยืนยันออก เปิดใหม่ จับภาพหน้า Welcome และตรวจว่าไปถึง Attendance ด้วยบัญชีเดิม เทสต์ผ่าน 260 ข้อ ข้าม 1 ข้อ analyzer ไม่มี error/warning อัปเดต README และ DESIGN
- เดิมกดย้อนกลับจากแท็บไหนก็ถามว่าจะปิดแอปทันที ปรับให้ History, Pay & Leave และ Profile กลับ Attendance ก่อน แล้วจึงถามเมื่อกดย้อนกลับจาก Attendance ตรวจลำดับ Profile → Attendance → กล่องยืนยันบน emulator และเพิ่มการตรวจลำดับนี้ใน widget test ทดสอบผ่าน 260 ข้อ ข้าม 1 ข้อ วิเคราะห์โค้ดผ่าน อัปเดต README และ DESIGN พร้อมติดตั้ง Release บน emulator กับมือถือ RMX3371
- เปลี่ยนการกดย้อนกลับสองครั้งที่หน้าหลักเป็นกล่องยืนยันก่อนปิดแอป ลดการเผลอออกเมื่อกดซ้ำ หลังยืนยันแสดงวงแหวนรอบโลโก้ 900 ms หรือออกทันทีเมื่อเปิดลดการเคลื่อนไหว ตรวจบน emulator ว่ายกเลิกแล้วอยู่หน้า Attendance และยืนยันแล้วกลับหน้า Home ของ Android เทสต์ผ่าน 260 ข้อ ข้าม 1 ข้อ Analyzer ไม่มี error/warning ติดตั้ง Release บน emulator และมือถือ RMX3371 แล้ว อัปเดต README, DESIGN และ PROJECT_STRUCTURE
- หัวข้อและป้ายหน้าเครดิตเคยใช้ IBM Plex Sans Thai ทุกภาษา จึงแก้ให้ใช้ฟอนต์จากธีมเดียวกับชื่อทีม ตรวจ README แล้ว ทดสอบผ่าน 260 ข้อ ข้าม 1 ข้อ และติดตั้ง Release บน Emulator กับมือถือ RMX3371 แล้ว
- **หน้าเครดิตลับ:** แตะรายการเวอร์ชัน Cirrus EMS ใน Settings 10 ครั้งติดกันเพื่อเปิดหน้าแสดง Jirawat Janjobtam (หัวหน้าโปรเจกต์) และ Yossakron Janduang (ผู้พัฒนา) ใช้ธีมกรมท่า/เขียว เส้นวงโคจรและอนิเมชันเปิดหน้า โดยอ้างอิงการจัดการ์ดจาก 21st.dev และปิดแอนิเมชันเมื่อเปิด Reduce Motion ปัญหาที่พบจากภาพ Emulator คือไอคอนแถบสถานะมืดบนพื้นเข้ม จึงกำหนดสีไอคอนให้สว่างเฉพาะหน้านี้
  - ชื่อใช้ฟอนต์ตามภาษาของแอป เพิ่มแสงกวาดรอบวงและจังหวะการ์ดเลื่อน/ขยายเข้าหน้า ตรวจ analyzer ผ่านโดยไม่มี error/warning ทดสอบ Settings 12 ข้อผ่าน รวมแตะ 10 ครั้ง ย้อนกลับ หน้าจอเล็ก ฟอนต์ขยาย และ Reduce Motion เทสต์ทั้งแอปผ่าน 260 ข้อ ข้าม 1 ข้อสำหรับจับภาพ UI บิลด์ Release และติดตั้งลง emulator-5554 กับมือถือ f7edc900 สำเร็จ เปิดหน้าลับตรวจภาพบน Emulator แล้ว ตรวจ README และอัปเดต DESIGN, PROJECT_STRUCTURE, AGENTS แล้ว
- **แก้ปัญหา Bottom Navigation หายเมื่อกด Profile จากเมนูมุมขวาบน:** เพิ่ม callback `onOpenProfile` ใน `AttendanceScreen` (`lib/screens/attendance_screen.dart`) และส่ง `_selectTab(3)` จาก `MainShell` (`lib/screens/main_shell.dart`) เพื่อให้สลับไปแท็บ Profile ภายใน shell แทนการ push `ProfileScreen` ทับบาร์ล่าง (ตรวจ `flutter analyze` 0 error/warning, `flutter test test/ui_refresh_test.dart`, บิลด์ Release split-per-ABI และติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)
- **ขยาย Flow ยืนยัน Leave Check-Out วันถัดไป + กฎปิดรับหลัง 23:00 น. ให้ครอบคลุมช่างที่ไม่มีงาน (`_usesOfficeAttendanceFlow`):**
  - เพิ่ม getter `_usesOfficeAttendanceFlow` ใน `lib/screens/attendance_screen.dart`: เป็น `true` สำหรับบัญชี Office (`!_isTechnician`) และสำหรับช่างที่ไม่มีงานค้าง/ไม่มี Job ในวันนั้น (`jobs.isEmpty && activeSession == null && breakSession == null && pendingReportSession == null`)
  - ให้ช่างที่ไม่มีงานดึง `hr.attendance_windows` (`fetchAttendanceWindows`), เด้ง Popup บังคับยืนยัน Leave Check-Out เมื่อวาน (`office-pending-checkout-dialog`), บันทึกป้ายใน History, และปิดรับการสแกนตรงหลัง 23:00 น. เหมือน Office ทุกประการ
  - เพิ่ม/อัปเดตเทสต์ใน `test/office_pending_checkout_test.dart` (มีงานไม่เด้ง, ไม่มีงานเด้งและยืนยันได้, ไม่มีงานปิดรับหลัง 23:00 น.)
  - ผลตรวจ: `flutter analyze` (2 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/office_pending_checkout_test.dart test/technician_attendance_test.dart` ผ่านครบ (**61/61 ข้อ**), บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 08:00–10:00
- **แก้ความทนทานของ Office checkout และการเตือนรายงาน:** เมื่อยืนยัน checkout ย้อนหลังล้มเหลวสามารถปิดกล่องหรือลองใหม่ได้ และกรณี session หมดอายุส่งกลับหน้าเข้าสู่ระบบ เพิ่มการตรวจรายการค้างระหว่าง polling เพื่อรองรับการเปิดแอปข้ามวัน และแก้ข้อความปิดรับให้ตรงกับเวลาที่ API กำหนด ปัญหาที่พบคือโหลดข้อมูลช่างล้มเหลวอาจยกเลิกเตือนรายงาน จึงคงการเตือนเดิมเมื่อไม่ทราบสถานะ เพิ่มการตั้งเตือนใหม่หลัง Android รีสตาร์ต และป้องกันการยกเลิกชนกับ receiver
  - ตรวจ analyzer ไฟล์ที่เกี่ยวข้องผ่าน ไม่มี error/warning เหลือ SDK deprecation ระดับ info ชุดทดสอบงานช่างและลงเวลา 67 ข้อผ่าน และทดสอบ Office/ตารางเตือนซ้ำ 6 ข้อผ่าน รวมกรณี API ล้มเหลวแล้วลองใหม่ บิลด์ Release split-per-ABI ผ่าน ติดตั้งและเปิดบน emulator-5554 สำเร็จ ตรวจ README แล้ว
  - ข้อจำกัด: ป้ายลืมเช็กเอาต์ยังเก็บเฉพาะเครื่อง ต้องมีข้อมูลจาก Backend เพื่อแสดงข้ามอุปกรณ์ และการส่งรายงานจากเว็บขณะแอปปิดยังอาจทำให้เตือนซ้ำจนแอปตรวจสถานะใหม่ Android อาจหน่วงเวลาเตือน และยังไม่ได้ทดสอบแจ้งเตือนจริงหลังรีสตาร์ต
- **ระบบยืนยัน Leave Check-Out วันถัดไป (เฉพาะฝั่ง Office) + คุมเวลาปิดรับหลัง 23:00 น. / `hr.attendance_windows` + ป้ายใน History:**
  - เพิ่ม `recordConfirmedForgotCheckout`, `getConfirmedForgotCheckouts` และ `isPastOfficeCutoff` ใน `lib/services/attendance_service.dart` (ใช้เวลา `endTime` ของ window `leave`/`leave_out` จาก `GET /attendance/windows` และคุมไม่เกิน `23:00 น.` ตามเวลาไทย)
  - เพิ่ม Popup บังคับยืนยันวันถัดไปเฉพาะบัญชี Office (`!isTechnician`) ใน `lib/screens/attendance_screen.dart` (`office-pending-checkout-dialog`): แจ้งเตือนเมื่อวานลืมเช็คเอาท์ → กด `ตกลง` → แสดงหน้าโหลด `MarinePortholeLoader` ยืนยัน `resolvePendingCheckout` → บันทึกวันที่ลืมเช็คเอาท์และรีเฟรชให้เช็คอินวันนี้ได้ทันที (และปิดปุ่มลงเวลา Office หลัง `23:00 น.`)
  - เพิ่มป้าย `ลืมสแกนออก · ยืนยันย้อนหลัง` (`history-forgot-checkout-badge-<workDate>`) บนการ์ดรายวันใน `lib/screens/history_screen.dart`
  - เพิ่ม `test/office_pending_checkout_test.dart` (4 ข้อ); ผลตรวจ: `flutter analyze` 0 error/0 warning, `flutter test test/office_pending_checkout_test.dart test/ui_refresh_test.dart test/attendance_screen_checkin_test.dart test/technician_attendance_test.dart` ผ่านครบ (**75/75 ข้อ**), บิลด์ Release split-per-ABI และติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **แจ้งเตือนเด้งบนแถบแจ้งเตือน Android เมื่อช่างลืมส่งรายงาน:**
  - เพิ่ม `ReportReminderReceiver.kt` (`android/app/src/main/kotlin/com/cirrusgroup/ems/ReportReminderReceiver.kt`), ลงทะเบียนใน `AndroidManifest.xml`, เพิ่ม MethodChannel `schedulePendingReportReminder` / `cancelPendingReportReminder` ใน `MainActivity.kt`, และเชื่อมกับ `WorkTimerNotificationService` + `AttendanceScreen` + `TechnicianReportScreen` + `ProfileScreen`
  - ตั้งเวลาปลุกด้วย `AlarmManager.setAndAllowWhileIdle`: **แจ้งเตือน 3 ครั้งใน 2 ชม. แรก** (`+40`, `+80`, `+120 นาที`) จากนั้น **ทุกๆ 30 นาที** (`+150`, `+180`, ...) สูงสุด 24 ชม. และยกเลิกอัตโนมัติทันทีเมื่อส่งรายงานหรือออกจากระบบ
  - เพิ่ม unit tests `test/report_reminder_schedule_test.dart` ตรวจสูตรเวลาทั้งหมด
- **นำส่วน `Pending Checkout` / `Confirm Leave Checkout` ออกจากหน้า Attendance:** ลบ `_pendingCheckoutSection` และ `_confirmPendingCheckout` ใน `lib/screens/attendance_screen.dart` (ไม่แสดงปุ่ม `Confirm Leave Checkout` และไม่แตะ `AttendanceService` หรือ Backend เนื่องจาก Backend ปิดอยู่)
- **ปรับปรุงการแจ้งเตือนเมื่อเซิร์ฟเวอร์ล่ม/ติดต่อไม่ได้ (`SplashScreen` + `MainShell`):**
  - ออกแบบ `_connectionErrorContent` ใน `lib/screens/splash_screen.dart` ใหม่เป็นการ์ดกระจกฝ้าสีเข้ม (`splash-connection-error-card`) ป้าย `SERVER OFFLINE`, ข้อความชี้แจงว่าบัญชีปลอดภัยและเซิร์ฟเวอร์อาจปิดปรับปรุง, เวลาที่ตรวจล่าสุด, ปุ่มหลักสีเขียวน้ำทะเล `ลองอีกครั้ง` (`Retry`) และปุ่มลัด `ตรวจสอบสถานะเซิร์ฟเวอร์` (`DeviceCheckScreen`)
  - อัปเดต `_NetworkHealthBanner` ใน `lib/screens/main_shell.dart` ให้แจ้งชัดว่าติดต่อเซิร์ฟเวอร์ EMS ไม่ได้ (เน็ตหลุดหรือเซิร์ฟเวอร์ปิดปรับปรุง) และกดเปิดหน้า `DeviceCheckScreen` ได้ทันที
- **ปัญหาที่พบและวิธีแก้ไข:**
  - `flutter analyze` พบ `DeviceCheckScreen` ยังไม่ได้ import ใน `main_shell.dart` และ `_refreshStatusOnly` ไม่ได้ถูกใช้งานหลังลบ `_confirmPendingCheckout` → เพิ่ม import และลบ `_refreshStatusOnly` ออก (เหลือ 0 error, 0 warning)
  - `test/splash_screen_test.dart` แตะปุ่ม `Retry` ไม่โดนบนจอ `800×600` เพราะกล่องโลโก้ `210px` ดันปุ่มเลยขอบล่าง → ย่อขนาดโลโก้เป็น `88px` เฉพาะตอน `connectionUnavailable` และห่อ `SingleChildScrollView` จนผ่านครบ 100%
- **จัดรูปแบบ `TASK_STATUS.md` เป็นช่วงเวลา 2 ชม. (`08:00–10:00`, `10:00–12:00`, `13:00–15:00`, `15:00–17:00`) พร้อมระบุวันและวันที่ชัดเจน:** อัปเดตกติกาใน `AGENTS.md` และเริ่มใช้ตั้งแต่วันพฤหัสบดีที่ 3 ธันวาคม 2026
- **ผลตรวจ:** `flutter analyze` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/report_reminder_schedule_test.dart test/technician_attendance_test.dart test/splash_screen_test.dart` ผ่านครบ (**63/63 ข้อ**), บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; อัปเดต `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## README ภาษาอังกฤษ (3 ธันวาคม 2026)

- ย่อ README ให้เหลือภาพรวม ฟีเจอร์ การตั้งค่า API คำสั่งรันและทดสอบ และข้อจำกัดสำคัญ เดิมรายละเอียดเชิงลึกและประวัติงานทำให้หน้าแรกยาว จึงอ้างอิงเอกสารสถานะ โครงสร้าง และดีไซน์สำหรับรายละเอียดเพิ่มเติม
- ตรวจเนื้อหากับ README เดิม สถานะงาน และ configuration ของโปรเจกต์ การเปลี่ยนแปลงเป็นเอกสาร จึงไม่ได้รันทดสอบหรือบิลด์แอปใหม่

## Motion ของงานช่างและประสิทธิภาพการสลับแท็บ (2 ธันวาคม 2026)

- **บังคับแนบรูปอย่างน้อย 1 รูปในหน้ารายงานช่าง:**
  - ปรับ `TechnicianReportScreen` (`lib/screens/technician_report_screen.dart`) ให้บังคับแนบรูปภาพการทำงานอย่างน้อย 1 รูปก่อนส่งรายงาน พร้อมป้ายเตือน `report-photo-required-hint` และหัวข้อ `WORK PHOTOS * (... · MIN 1)` และเพิ่ม `LocalPhotoStore.debugDeleteOverride` (`lib/services/local_photo_store.dart`) สำหรับเทสต์; ปัญหาที่พบ: เทสต์ส่งรายงาน 3 ข้อเดิมไม่มีรูปและ `LocalPhotoStore.delete` ติด disk I/O ใน `FakeAsync` → อัปเดตเทสต์แนบรูป + stub `debugDeleteOverride` และเพิ่มเทสต์บังคับรูป
  - ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ (**71/71 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ ติดตั้งลง `f7edc900` และ `emulator-5554` แล้ว และ push ขึ้น `Cirrusmarinegroup/cirrus-ems-app` (`main`); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ล็อก Log Out และ Switch Account ระหว่างรับงาน:**
  - ปรับ `ProfileScreen` (`lib/screens/profile_screen.dart`) และ `AttendanceScreen._logout` (`lib/screens/attendance_screen.dart`) ให้บล็อกการออกจากระบบและสลับบัญชีโดยสมบูรณ์ (แสดงเฉพาะปุ่ม `ตกลง` ไม่มีปุ่มดำเนินการต่อ) เมื่อช่างมีสถานะ `ON SITE` (`activeSession`), อยู่ในช่วง `พักเบรก` (`breakSession`), หรือมี `รายงานการทำงานค้างส่ง` (`pendingReportSession`) พร้อมแสดงแบนเนอร์เตือนและไอคอนแม่กุญแจบนหน้าโปรไฟล์
  - ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/technician_attendance_test.dart test/ui_refresh_test.dart` ผ่านครบ (**65/65 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ ติดตั้งลง `f7edc900` และ `emulator-5554` แล้ว และ push ขึ้น `Cirrusmarinegroup/cirrus-ems-app` (`main`); ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

- **หน้า Brand Transition หลัง Login สไตล์โลโก้ Cirrus Group + 21st.dev:**
  - สร้าง `CirrusBrandTransitionScreen` (`lib/screens/cirrus_brand_transition_screen.dart`) แสดงโลโก้ `cirrus` 6 บล็อกสีฟ้า-เขียวน้ำทะเล (`c i r r u s`) พร้อมคำว่า `G R O U P` ด้านล่างแบบ responsive (กัน text scaling ล้นจอ) ด้วยจังหวะ 2.1 วิ (ชะลอและค้างให้เห็นโลโก้ชัดขึ้น): บล็อกพลิก/เด้งเข้าซ้าย→ขวา (21st.dev `Reveal Text #2491`), ข้อความ `GROUP` ค่อยๆ ชัดและบีบระยะตัวอักษรพร้อมแสง diagonal sheen วิ่งผ่านบล็อก (`Soft Blur In #19835` feel), และเปิดเข้าสู่ `MainShell` ด้วย `brandCircleRevealTransition` (`lib/widgets/session_transition.dart`, radial iris clip 620ms ตามแนวทาง 21st.dev `Shader Reveal Transition — Circle #24215`)
  - เชื่อมเข้า `LoginScreen._login()` (`lib/screens/login_screen.dart`) บนอุปกรณ์จริง (ข้ามตรงเข้า `MainShell` อัตโนมัติใน Reduce Motion และ widget test เพื่อไม่กระทบเทสต์เดิม)
  - ปัญหาที่พบและวิธีแก้: ตอนแรกอ้างอิงชื่อ package ผิดเป็น `cirrus_ems_mobile` ในไฟล์เทสต์ `test/cirrus_brand_transition_test.dart` → แก้เป็น `cirrus_app` ตาม `pubspec.yaml` แล้วผ่านสมบูรณ์
  - ผลตรวจ: `flutter analyze` (4 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/cirrus_brand_transition_test.dart test/ui_refresh_test.dart` ผ่านครบ (**13/13 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ และติดตั้งเปิด `.MainActivity` บน `f7edc900` และ `emulator-5554` แล้ว; อัปเดต `DESIGN.md`, `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

- การเปิดรายละเอียดจากรายการ Job Code ขยายขอบจากการ์ดที่แตะและย้อนกลับได้ ตัวกรองสถานะแตะซ้ำเพื่อกลับไปดูทั้งหมด การ์ดเริ่มงาน พัก และรายงานค้างเลื่อนเปลี่ยนตามสถานะ กล่องรายงานตีกลับแสดงเหตุผลล่าสุดจากผู้ตรวจ
- เดิมตัวโหลดคลื่นสร้าง widget ใหม่ทุกเฟรมและหน้าที่ซ่อนยังมี animation ticker ทำงาน เปลี่ยนคลื่นเป็น CustomPainter ที่วาดตาม ticker และพัก ticker ของแท็บที่ซ่อน การส่งรายงานเริ่มอัปโหลดทันทีเมื่อยืนยันและแสดงผลสำเร็จหลัง service ตอบกลับ
- วิเคราะห์ `lib` ผ่าน มีเพียง SDK deprecation ระดับ info ทดสอบทั้งชุดผ่าน 239 ข้อ ข้าม 1 ข้อ และรันชุดช่าง/รายงานซ้ำผ่าน 68 ข้อหลังเพิ่มการตรวจแตะตัวกรองซ้ำและเหตุผลในกล่องแจ้งเตือน บิลด์ Release ทั้งสาม ABI ติดตั้งและเปิดบน RMX3371 และ Pixel Emulator แล้ว ตรวจ README และอัปเดต DESIGN แล้ว
- วัดช่วงเวลาระหว่างเฟรมที่ SurfaceFlinger แสดงจริงระหว่างแตะสลับ Profile, History และ Attendance 9 ครั้ง ก่อน → หลัง บนมือถือ 120 Hz ค่ากลาง 8.35 → 8.34 ms, P95 8.50 → 8.51 ms (หลังแก้ 692 ช่วง) บน Emulator 60 Hz ค่ากลาง 17.33 → 17.01 ms, P95 37.05 → 32.44 ms (หลังแก้ 317 ช่วง) บางเฟรมยังเกินงบ 16.7 ms ผลเป็นตัวอย่างจากการสลับแท็บ การกดส่งรายงานตรวจด้วย mock และไม่ได้ส่งรายงานจริงในการวัดครั้งนี้

- **ปุ่มคู่ Break / Check Out แบบ Responsive และจังหวะส่งรายงาน:**
  - ปรับหน้า `TechnicianJobActionZone` (`lib/widgets/technician_attendance_section.dart`) ขณะช่างอยู่ในสถานะ `ON SITE` ให้ปุ่ม **`พักเบรก` (`Take a Break`)** เด่นและใหญ่กว่าชัดเจน (`FilledButton` สีอำพัน `#D97706` ตัวอักษรขาว, สัดส่วนกว้าง 60% เทียบกับ `CHECK OUT` 40% แบบ `OutlinedButton`, สูงขั้นต่ำ `102px` บนจอกว้าง และวางบนสุดขนาด `70px` บนจอแคบ `<320px` หรือฟอนต์ XL) เพื่อลดการกดสลับผิดพลาด; ปัญหาที่พบ: เทสต์ `technician_attendance_test.dart` เดิม cast ปุ่มเป็น `OutlinedButton` → แก้เป็น `ButtonStyleButton` ผ่านครบ **53/53 ข้อ**
  - ปรับจังหวะอนิเมชันส่งรายงานใน `TechnicianReportScreen._submit` (`lib/screens/technician_report_screen.dart`): รอคลื่น `MarinePortholeLoader` แสดงอย่างน้อย 650ms และค้างเครื่องหมายติ๊กถูกสำเร็จ 750ms บนอุปกรณ์จริง (ข้ามอัตโนมัติใน Reduce Motion และ widget test)
  - ผลตรวจ: `flutter analyze` (`technician_attendance_section.dart`) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ (**53/53 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ ติดตั้งลง `f7edc900` และ `emulator-5554` แล้ว และเตรียมอัปโหลดขึ้น `https://github.com/Cirrusmarinegroup/cirrus-ems-app`; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ความทนทานต่ออินเทอร์เน็ต & Network/API Debug Diagnostics:**
  - สร้าง `NetworkStatusService` + `ResilientHttpClient` (`lib/services/network_status_service.dart`) และเชื่อมเข้า `createApiClient()` (`lib/services/api_client_factory.dart`): auto-retry อัตโนมัติ 1 ครั้งสำหรับ `GET`/`HEAD` เมื่อเกิด transient network error หรือ HTTP `502`/`503`/`504` (ไม่ retry `POST`/`PATCH` เพื่อกันส่งซ้ำ), ติดตามสถานะเน็ตแบบ real-time (`online` / `degraded` / `offline`), และบันทึก API log ล่าสุด 30 รายการ (เฉพาะ path, ไม่เก็บ query/token)
  - เพิ่มแบนเนอร์แจ้งเตือนอินเทอร์เน็ตขาด/ไม่เสถียรพร้อมปุ่ม `ลองใหม่` (`network-health-banner`) ด้านบนสุดของ `MainShell`
  - ขยาย `AppStrings.friendlyError` รองรับ `broken pipe`, `connection closed`, `os error`, HTTP `429`, และ `500`
  - เพิ่มการ์ด **Network & API Debug Log** ใน `DeviceCheckScreen` แสดงสถานะเน็ตสด, latency (ms), ป้าย `RETRY`, พร้อมปุ่มคัดลอก/ล้าง log
  - ผลตรวจ: `flutter analyze` (6 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test` ทั้งแอปผ่าน (**246 ข้อ ข้าม 1 ข้อ** รวม `test/network_resilience_test.dart`), บิลด์ Release split-per-ABI สำเร็จ และติดตั้งลง `f7edc900` และ `emulator-5554` แล้ว; อัปเดต `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **Global Error Boundary + App Error Log & กันพลาดหน้าแก้รายงานตีกลับ:**
  - เพิ่ม `ErrorLogService` (`lib/services/error_log_service.dart`) และเชื่อม `FlutterError.onError` / `PlatformDispatcher.instance.onError` / Release `ErrorWidget.builder` ใน `lib/main.dart` เพื่อดักจับ uncaught error โดยไม่ให้หน้าแดงค้าง พร้อมลบ Bearer/JWT อัตโนมัติ (เก็บสูงสุด 20 รายการ) และดู/คัดลอก/ล้างได้ในการ์ด **App Error Log** ใน `DeviceCheckScreen`
  - เพิ่มกล่องยืนยัน `Discard unsaved edits?` (`revision-discard-dialog`) ใน `TechnicianHistoryScreen._revise` (ทั้งปุ่ม `Cancel`, ปุ่ม `×`, และการกด/ปัด Back) เมื่อช่างแก้ข้อความหรือรูปค้างไว้แล้วเผลอออก รวมถึงกล่องยืนยันก่อนลบบัญชีที่บันทึกไว้ใน `ProfileScreen` และ `SavedAccountsScreen`
  - ผลตรวจ: `flutter analyze` (6 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test` ทั้งแอปผ่าน (**241 ข้อ ข้าม 1 ข้อ** รวม `test/error_log_service_test.dart` และเทสต์ discard dialog ใน `test/report_revision_test.dart`), บิลด์ Release split-per-ABI สำเร็จ และติดตั้งลง `f7edc900` และ `emulator-5554` แล้ว; อัปเดต `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน
- **ปรับ Pull-to-Refresh & รีเฟรชครบทุกแท็บ (`Attendance`, `History`, `Earnings`, `Profile`)**: เพิ่ม helper `runWithMinRefreshDuration` (`lib/widgets/marine_motion_loaders.dart`, ขั้นต่ำ 550ms บนอุปกรณ์จริงและข้ามใน Reduce Motion / widget test) พร้อมหมุนไอคอนรีเฟรช 360° ใน `HistoryScreen` และ `ProfileScreen` (ตรวจ `flutter analyze` + `flutter test` และติดตั้ง Release APK ลง `f7edc900` และ `emulator-5554` แล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

## ยกระดับ Motion & แจ้งเตือนครบทุกหน้า (2 ธันวาคม 2026)

- **Dynamic Island Toast ครบทุกจุด** (`lib/widgets/dynamic_island_toast.dart`): เพิ่มโทนสี 4 แบบ (`info` / `success` / `warning` / `error`) และนำไปใช้แทน `SnackBar` ใน `AttendanceScreen` (เริ่มงาน, พักเบรก, กลับเข้าทำงาน, ครบโควต้าพักอัตโนมัติ) และ `ProfileScreen` (สลับบัญชีไม่สำเร็จ)
- **PayWalletCard 3D Holo Card** (`lib/widgets/pay_wallet_card.dart`): เพิ่มการเอียงการ์ด 3D ตามนิ้วสัมผัส (`onPanUpdate` → `rotateX`/`rotateY`) พร้อมแสงสะท้อน holographic foil ไล่เฉดตามมุมสัมผัสและการพลิกการ์ด (ปิดอัตโนมัติใน Reduce Motion)
- **NotificationsScreen กดเปิดงาน/รายงานได้ทันที** (`lib/screens/notifications_screen.dart`): กดรายการแจ้งเตือนรายงานตีกลับแล้วเปิด `TechnicianHistoryScreen(revisionReportId: ...)` เพื่อแก้ไขได้ทันที พร้อมลูกศรนำทาง
- ผลตรวจ: `flutter analyze` (5 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/notifications_and_schedule_test.dart test/technician_attendance_test.dart test/work_trial_screen_test.dart test/ui_refresh_test.dart` ผ่านครบ (**75/75 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ, ติดตั้ง `app-x86_64-release.apk` (`Success`) และรีสตาร์ทเปิด `com.cirrusgroup.ems/.MainActivity` บน `emulator-5554` แล้ว; อัปเดต `DESIGN.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## แจ้งเตือนงานใหม่ Dynamic Island Toast สไตล์ 21st.dev (2 ธันวาคม 2026)

- สร้าง `DynamicIslandToast` (`lib/widgets/dynamic_island_toast.dart`) ตามแนวทาง **21st.dev `Dynamic Island` (`id: 12160`) + `Hover-Fill Dismiss Alert` (`id: 26711`)** แทน `SnackBar` แบนๆ เดิมเวลาพบงานใหม่ใน `AttendanceScreen`: เด้งสปริงจากด้านบน (`easeOutBack`), กระดิ่งสั่น, ป้าย `งานใหม่` + รหัสงาน + รายละเอียดฟอนต์ `IBMPlexSansThai` อ่านง่าย, ปุ่มลัด `ดูงาน` (เลือกงานให้ทันที), ปัดขึ้นเพื่อปิด และวงแหวนนับถอยหลังรอบปุ่มปิด (5.5 วิ)
- ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/notifications_and_schedule_test.dart test/technician_attendance_test.dart` ผ่านครบ (**58/58 ข้อ**), บิลด์ Release split-per-ABI สำเร็จ, ติดตั้ง `app-x86_64-release.apk` (`Success`) และรีสตาร์ทเปิด `com.cirrusgroup.ems/.MainActivity` บน `emulator-5554` แล้ว; อัปเดต `DESIGN.md`, `PROJECT_STRUCTURE.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## นาฬิกา LiveClock สไตล์ 21st.dev Animate Digits (2 ธันวาคม 2026)

- อัปเกรด `LiveClock` (`lib/widgets/live_clock.dart`) ตามแนวทาง **21st.dev `Animate Digits` (`id: 20071` โดย `unlumen`)**: แยกอนิเมชันรายหลัก (`HH:MM:SS`) ให้สไลด์ + เฟด + scale เบาๆ เฉพาะตัวเลขหลักที่เปลี่ยนในแต่ละวินาที (280ms, คงเครื่องหมาย `:` นิ่ง, ล็อก `tabularFigures` ไม่ขยับความกว้าง, ห่อ `RepaintBoundary` และปิดอัตโนมัติใน Reduce Motion / widget test)
- ผลตรวจ: `flutter analyze lib/widgets/live_clock.dart` ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/ui_refresh_test.dart test/attendance_screen_checkin_test.dart` ผ่านครบ **17/17 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้ง `app-x86_64-release.apk` (`Success`) และเปิด `com.cirrusgroup.ems/.MainActivity` บน `emulator-5554` แล้ว; อัปเดต `DESIGN.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## ปุ่มลงเวลา 21st.dev Border Beam และสถานะบันทึกแล้ว (2 ธันวาคม 2026)

- ปรับ `TimeActionButton` (`lib/widgets/time_action_button.dart`) ขณะกำลังประมวลผลให้ใช้แอนิเมชันจาก **21st.dev `Border Beam` (`id: 34377` โดย `appica-dev`)** (`_BorderBeamProcessingPainter`): ลำแสงดาวหางวิ่งวนรอบขอบวงกลม (1500ms) พร้อมแสงสะท้อนฝั่งตรงข้าม, วงคลื่นโซนาร์กระจายออก, แถบโค้งความคืบหน้า 3 ระดับ (`38% → 68% → 90%`), ข้อความกริยากำลังทำงานชัดเจน (`กำลังเช็คอิน...` / `กำลังเช็คเอาท์...` / `กำลังเริ่มงาน...` / `กำลังจบงาน...`) + แคปซูลจุด 3 ขั้น และย้ายข้อความขั้นตอนสด (`กำลังเตรียมการ...` / `กำลังเปิดกล้อง...` / `กำลังอัปโหลดรูปภาพ...` / `กำลังบันทึกเวลา...`) ใน `AttendanceScreen` เข้ามาโชว์ที่แคปซูลใต้ปุ่มโดยตรง (ไม่แสดงซ้ำสองจุด)
- เพิ่มสถานะ **Cirrus Navy/Teal Verified Disc** (`completed: true`) เมื่อบันทึกเวลารอบนั้นแล้ว (`alreadyCompleted` ใน `AttendanceScreen`): เปลี่ยนจากวงกลมขาวจืดเป็นวงกลมขอบ teal ชั้นเดียวสะอาดตา + วงกลมไอคอน Deep Navy ติ๊กถูกสี teal เข้าชุดกับ Hero Card และ Bottom Nav พร้อมจุดสี teal ในแคปซูลด้านล่าง (ตัดวงแหวนซ้อนและแสง shimmer เฉียงออกให้เรียบหรู)
- ปรับจังหวะรีเฟรชหน้าลงเวลา (`AttendanceScreen._loadInitial`): เพิ่มเวลาแสดงผลขั้นต่ำ 550ms เมื่อผู้ใช้กดปุ่มรีเฟรช (ไม่แว็บหายเร็วเกินไป), ห่อ `body` ด้วย `AnimatedSwitcher` (220ms) และหมุนไอคอนรีเฟรช 360° (`AnimatedRotation`) พร้อมเคารพ Reduce Motion
- ผลตรวจ: `flutter analyze` (`time_action_button.dart`, `attendance_screen.dart`) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK), `flutter test test/ui_refresh_test.dart test/attendance_screen_checkin_test.dart` ผ่านครบ **17/17 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ, ติดตั้ง `app-x86_64-release.apk` (`Success`) และเปิด `com.cirrusgroup.ems/.MainActivity` บน `emulator-5554` แล้ว; อัปเดต `DESIGN.md` และตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## อุดช่องโหว่ความปลอดภัย แก้บั๊ก และลด Human Error (2 ธันวาคม 2026)

- **ความปลอดภัย (P0) & Session Leak (P1):**
  - `AuthService.removeRecentAccount()` และ `_recordRecentAccount()` (`lib/services/auth_service.dart`): ล้าง `savedToken` ด้วย `.copyWith(clearToken: true)` เสมอก่อนบันทึกลง `SharedPreferences` ไม่ให้ token ที่ hydrate จาก `SecureTokenStore` หลุดลง plaintext
  - `AuthService._clearLocalSession()`: รีเซ็ต `NotificationHistoryStore.unreadCountNotifier.value = 0` เมื่อ logout ไม่ให้ตัวเลขแจ้งเตือนค้างข้ามบัญชี
  - `MainShell` & `NotificationsScreen`: ซิงก์รายงานตีกลับเข้า `NotificationHistoryStore` (รองรับ fallback `updated_at` และ `displayJobCode`), รีเฟรช unread count ทุกสิทธิ์เมื่อเข้าแอป, และเพิ่มกล่องยืนยันก่อนล้างประวัติแจ้งเตือนทั้งหมด
- **แก้ Crash, Race Condition และ Logic Edge-Case:**
  - `TechnicianJobsScreen` (`lib/screens/technician_jobs_screen.dart`): แก้ `nav.pop(picked)` ที่ผิดชนิดเป็น `nav.pop(TechnicianJobSelectionResult.selected(picked))` พร้อมกันกดซ้ำ (`_navigating`) ไม่ให้ crash เมื่อเลือกงานจากหน้าตารางงาน
  - `DailyBreakQuotaStore` (`lib/services/daily_break_quota_store.dart`) & `AttendanceScreen` (`lib/screens/attendance_screen.dart`): สืบทอดสถานะพักที่ยังไม่ปิดข้ามเที่ยงคืนเวลาไทย (UTC+7) และล้างเมื่อจบพัก, ซิงก์โควต้าพักทันทีเมื่อกลับจาก background/สลับแท็บ/poll, เพิ่ม retry 20 วิเมื่อ auto-resume ล้มเหลวชั่วคราว, กัน race กับ `_autoResumingBreak` และยกเลิก `_breakAutoResumeTimer` เมื่อกด resume/จบกะ/logout
- **ลด Human Error & UI Guards (P2):**
  - `ProfileScreen`: ย้าย `TechnicianService.clearCachedDashboard()` และ `WorkTimerNotificationService.cancel()` เข้าไปทำเฉพาะเมื่อ `switchToAccount` สำเร็จ (และเช็ค `ctx.mounted` ก่อน `setSheetState`)
  - `TechnicianHistoryScreen`: เพิ่ม `_revising` guard กันเปิดหน้าแก้ซ้ำซ้อน, ลบรูปเดิมด้วย object reference แทน loop index `i`, เพิ่ม `pickingPhoto` guard + เช็คโควต้า 4 รูปหลัง `await` และ fallback `updated_at`
  - `TechnicianScheduleScreen`: กรองงานปิด/รอปิดออก, เพิ่มตัวกรอง `My Jobs` / `All Team` (ค่าเริ่มต้น `My Jobs`), รองรับงานแบบระบุแค่วันที่ (`All day`) และงานข้ามหลายวัน, normalize เวลา BKK ไม่ปน UTC/local, และกันกดซ้ำ `_openingJob`
  - `TimeActionButton`: รีเซ็ต `_pressed = false` เมื่อไม่ interactive และเช็ค `AppPreferencesService.hapticsEnabled` ก่อนสั่น
- **ผลตรวจ:** `flutter analyze` (14 ไฟล์ที่แก้และเทสต์) ผ่าน (0 error, 0 warning, เหลือ `info` deprecation จาก SDK 11 จุด), `flutter test` ทั้งแอปผ่าน **238 ข้อ ข้าม 1 ข้อ** (รวม regression tests ใหม่ใน `test/auth_service_test.dart`, `test/notifications_and_schedule_test.dart`, `test/technician_attendance_test.dart`), บิลด์ Release split-per-ABI สำเร็จ (`armeabi-v7a` 21.0MB, `arm64-v8a` 22.8MB, `x86_64` 24.3MB), ติดตั้ง `app-x86_64-release.apk` (`Success`) และเปิด `com.cirrusgroup.ems/.MainActivity` บน `emulator-5554` เรียบร้อยแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## ศูนย์ประวัติการแจ้งเตือนและตารางงานช่างรายสัปดาห์ (2 ธันวาคม 2026)

- เพิ่ม `NotificationHistoryStore` (`lib/services/notification_history_store.dart`), `NotificationBellButton` (`lib/widgets/notification_bell_button.dart`) และหน้า `NotificationsScreen` (`lib/screens/notifications_screen.dart`): เก็บประวัติการแจ้งเตือนแยกตามผู้ใช้ใน `SharedPreferences` (สูงสุด 50 รายการ, งานใหม่ที่เข้า, แจ้งเตือนครบพักเบรก 1 ชม. อัตโนมัติ) พร้อมปุ่มกระดิ่ง + จุดแดงนับจำนวนที่ยังไม่อ่านบน AppBar ของทั้ง 3 แท็บหลัก (`Attendance`, `History`, `Pay & Leave`)
- เพิ่มหน้า `TechnicianScheduleScreen` (`lib/screens/technician_schedule_screen.dart`): ตารางงานช่างฟีลตารางเรียน แถบ 7 วัน จ.–อา. พร้อมจุดสีบอกวันที่มีกะ, สลับมุมมอง `รายวัน ↔ สัปดาห์`, แสดงงานต่อเนื่อง/ไม่ระบุเวลาด้านล่าง และกดเปิดหน้า `TechnicianJobDetailScreen` ได้ทันทีจากไอคอนปฏิทินบน `AttendanceScreen` และ `TechnicianJobsScreen`
- ปัญหาที่พบ → วิธีแก้: (1) ชื่อฟิลด์เวลาใน `TechnicianJob` เป็น `scheduleStart`/`scheduleEnd` และ `TechnicianJobsScreen` ใช้ `selectedJobId` + `TechnicianJobSelectionResult(cleared, job)` → ปรับเรียกใช้ให้ตรง, (2) เทสต์ใหม่ระบุ `AppThemeMode.defaultNavy` ที่ไม่มี → เปลี่ยนเป็น `ThemeService.currentMode`
- ผลตรวจ: `flutter analyze` (9 ไฟล์) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/notifications_and_schedule_test.dart` (**3/3 ข้อ**) และ `test/technician_attendance_test.dart test/ui_refresh_test.dart` (**63/63 ข้อ**) ผ่านครบ, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; อัปเดต `README.md`, `DESIGN.md` และ `PROJECT_STRUCTURE.md` แล้ว

## ยกระดับตัวโหลดทั่วแอปด้วยชุดอนิเมชันจาก 21st.dev (2 ธันวาคม 2026)

- สร้าง `lib/widgets/marine_motion_loaders.dart` รวม 2 ตัวโหลดธีม Cirrus Marine ที่ดึงแนวทางจาก 21st.dev (`MarineWaveBarsLoader` แนว `Wave` id 18235 / `Signal Bars` id 24461 และ `MarinePortholeLoader` แนว `Liquid Wave Spinner` id 27518 ห่อ `RepaintBoundary` และหยุดใน Reduce Motion / widget test)
- แทนที่ `CircularProgressIndicator` แบบเดิมใน `PrimaryCtaButton`, `PrimaryActionButton` (เพิ่ม `AnimatedSwitcher`), หน้ากำลังส่งรายงาน `TechnicianReportScreen` (`MarinePortholeLoader` ไล่ระดับน้ำตาม `_uploadProgress` แล้ว morph เป็นติ๊กถูก), และสถานะโหลดเริ่มต้นของ `AttendanceScreen`, `WorkTrialScreen`, `LeaveDraftsScreen`, `SavedAccountsScreen`
- ผลตรวจ: `flutter analyze` (8 ไฟล์) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test` ทั้งแอปผ่าน **231 ข้อ ข้าม 1 ข้อ**, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน และอัปเดต `DESIGN.md` + `PROJECT_STRUCTURE.md` แล้ว

## ปุ่มลงเวลา 21st.dev Liquid Wave และซ่อนอัตราค่าแรงรายวันทดลอง (2 ธันวาคม 2026)

- ปรับ `TimeActionButton` (`lib/widgets/time_action_button.dart`) โดยดึงแนวทางและโค้ดจาก 21st.dev `Liquid Wave Spinner` (`id: 27518` โดย `shadcnspace`) มาแปลงเป็น Flutter (`_LiquidWavePainter`): ตัดวงแหวนหมุนๆ ทิ้งทั้งหมด เปลี่ยนเป็นช่องหน้าต่างเรือ Deep Navy ที่มีคลื่นน้ำ 2 ชั้นไหลสวนทางกัน + ฟองอากาศลอยขึ้น โดยระดับน้ำค่อยๆ สูงขึ้นตามขั้นตอนจริง (`38% → 68% → 90%`) พร้อมไอคอนและแคปซูลสถานะ 3 จุดแบบ morph (รองรับ Reduce Motion และไม่ค้างใน widget test)
- ซ่อนบล็อกข้อความ `อัตราค่าแรงรายวันทดลอง` (`THB 300.00 / 8 ชม.` / `THB 37.50/ชม.`) ใน `EarningsTrialTab` (`lib/screens/earnings_trial_tab.dart`) เมื่อยังไม่มีเรทต่อชม. หรือฐานเงินเดือนจริงจากระบบ (คงสูตรคำนวณเดิมและคงปุ่ม `รีเฟรช` ชิดขวาไว้ครบ)
- ผลตรวจ: `flutter analyze` (`time_action_button.dart`, `earnings_trial_tab.dart`) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/ui_refresh_test.dart test/technician_attendance_test.dart` ผ่าน **63/63 ข้อ** และ `flutter test test/work_trial_screen_test.dart test/payroll_management_test.dart` ผ่าน **14/14 ข้อ**, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน และอัปเดต `DESIGN.md` แล้ว

## ยกระดับอนิเมชันปุ่มลงเวลา / เริ่มงาน (`TimeActionButton`) (2 ธันวาคม 2026)

- ปัญหา: ตอนกดลงเวลาเข้า-ออกหรือเริ่มงาน/เลิกงาน ปุ่มวงกลมกลางจอแสดงแค่ `CircularProgressIndicator` ธรรมดาและซ่อนข้อความขั้นตอนการทำงานด้านล่าง → เปลี่ยนเป็นวงแหวนเรดาร์เข็มทิศเดินเรือ (`_MarineActionLoadingPainter`: ขีดเข็มทิศ 12 ตำแหน่ง + ลำแสง orbital gradient พร้อมจุด beacon + คลื่นโซนาร์ 2 ชั้น), ไอคอนตรงกลางหายใจนุ่มและเปลี่ยนตามขั้นตอนจริง (กล้อง / อัปโหลด / พิกัด GPS / พัก / กลับเข้างาน) และแสดงแคปซูลสถานะสดพร้อมจุด teal กะพริบ + `AnimatedSwitcher` ใต้ปุ่มตลอดการประมวลผล ใช้ได้ทั้งลงเวลาและเริ่มงาน/เลิกงาน
- ผลตรวจ: `flutter analyze lib/widgets/time_action_button.dart` ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/ui_refresh_test.dart test/technician_attendance_test.dart` ผ่านครบ **63/63 ข้อ**, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน และอัปเดต `DESIGN.md` แล้ว

## ปรับอนิเมชันธีม Cirrus Marine / ซ่อมเรือและเรือยอชต์ (2 ธันวาคม 2026)

- ปรับ `SplashScreen` (`_SonarOrbitalPainter` + `_MarineWaveHorizonPainter`): เพิ่มขีดเข็มทิศเดินเรือ 12 ตำแหน่ง (ทิศหลัก N/E/S/W ยาวและชัดกว่า), ลำแสง radar sweep wedge โปร่งแสงหมุนรอบโลโก้ และคลื่นทะเล 2 ชั้นเลื่อนช้าๆ ที่ขอบล่าง (ห่อ `RepaintBoundary` และหยุดนิ่งเมื่อเปิด Reduce Motion)
- ปรับ `JobCompletedDialog` (`_RingSweepPainter` + `_MarineWakePainter` + `_ConfettiPainter`): เพิ่มขีดเข็มทิศเดินเรือ 12 ตำแหน่งรอบวงแหวน, คลื่นหัวเรือ (yacht bow-wake arcs) 2 ข้างกวาดออกใต้ badge ตอนจบงาน และเปลี่ยนอนุภาคจากกระดาษปาร์ตี้เป็น **เข็มทิศเพชร (compass diamonds) + ละอองน้ำ + สะเก็ดโลหะ** ในโทนสีทะเล/ทองเหลือง (Teal, Emerald, Marine Brass, Seafoam, Deep Navy)
- ผลตรวจ: `flutter analyze` (`splash_screen.dart`, `job_completed_dialog.dart`) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/splash_screen_test.dart test/technician_attendance_test.dart test/report_revision_test.dart` ผ่านครบ **73/73 ข้อ**, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน และอัปเดต `DESIGN.md` แล้ว

## ปรับชื่อแท็บใบลาและแก้ฟอนต์ช่องล็อกอิน (2 ธันวาคม 2026)

- ปัญหาที่พบ → วิธีแก้: (1) ชื่อแท็บ `Local leave` / `ใบลาในเครื่อง` เป็นคำเก่าตั้งแต่รุ่นทดลองก่อนเชื่อม HR DB → เปลี่ยนเป็น `Leave` / `ใบลา` / `Cuti` ใน `work_trial_screen.dart` และอัปเดตเทสต์ที่เกี่ยวข้อง, (2) ช่องกรอก Username/Password ใน `login_screen.dart` ระบุ `fontFamily: 'IBM Plex Sans Thai'` (มีเว้นวรรค) ทำให้หาฟอนต์ไม่เจอและเด้งไปใช้ `BebasNeue` ตัวพิมพ์ใหญ่ → แก้เป็น `'IBMPlexSansThai'` ให้ตรงกับที่ลงทะเบียนไว้
- ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/work_trial_screen_test.dart test/ui_refresh_test.dart` ผ่านครบ **17/17 ข้อ**, บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## โควต้าพักเบรกช่างวันละไม่เกิน 1 ชม. และกลับเข้าทำงานอัตโนมัติ (2 ธันวาคม 2026)

- เพิ่ม `DailyBreakQuotaStore` (`lib/services/daily_break_quota_store.dart`) เก็บยอดเวลาพักสะสมรายวันต่อผู้ใช้ตามเวลาไทย (UTC+7, สูงสุด 3600 วินาที/วัน) ใน `SharedPreferences`; ช่างกด **Take a Break** ได้ทุกเวลาและแบ่งพักหลายรอบได้โดยแสดงเวลาที่เหลือบนปุ่ม, ระหว่างพักแสดงตัวนับถอยหลังสด (`_BreakCountdownPill`), เมื่อครบ 1 ชม./วัน ระบบเรียก `POST /work-sessions/:id/resume` กลับเข้าทำงานอัตโนมัติและล็อกปุ่ม Take a Break จนขึ้นวันใหม่ (ไม่แก้ Backend API; หากปิดแอปสนิท ระบบจะตัดกลับทันทีเมื่อเปิดแอปกลับมา)
- ปัญหาที่พบ → วิธีแก้: (1) เดิมปุ่ม `Take a Break` ซ่อนเมื่อมี `lunch_out` → ปลดเงื่อนไขให้กดพักได้เรื่อยๆ ตามโควต้า 1 ชม./วัน, (2) เทสต์ใหม่เรียก `resumeBreakOverride` ที่ไม่มี → เปลี่ยนเป็น `TechnicianService.debugOverrideClient(MockClient(...))`
- ผลตรวจ: `flutter analyze` (4 ไฟล์) ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ **52/52 ข้อ** (รวมเทสต์สะสมเวลาพัก/รีเซ็ตวันใหม่, ปุ่มล็อกเมื่อครบ 1 ชม., และ auto-resume), บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน และอัปเดต `PROJECT_STRUCTURE.md` แล้ว

## แก้ PDF ใบลาภาษาไทยล้น 2 หน้าให้จบใน 1 หน้า (2 ธันวาคม 2026)

- ปัญหาที่พบ → วิธีแก้: รายการประเภทการลา 8 ช่องเรียงแนวตั้งเดี่ยว + ระยะขอบ/ช่องไฟสูง ทำให้ส่วนลงชื่อผู้อนุมัติล้นไปหน้า 2 → ปรับช่องประเภทการลาเป็นตาราง 2 คอลัมน์ (4×2) ทั้งแบบฟอร์มไทยและอังกฤษ และกระชับขอบ/ช่องไฟแนวตั้งของหน้าไทย (คง `pw.MultiPage` เพื่อให้เหตุผลยาวมากยังขึ้นหน้าใหม่ได้ไม่พัง)
- ผลตรวจ: `flutter analyze lib/services/leave_pdf_builder.dart test/leave_pdf_builder_test.dart` ผ่าน (**No issues found!**), `flutter test test/leave_pdf_builder_test.dart` ผ่านครบ **6/6 ข้อ** (รวมเทสต์ตรวจจำนวนหน้า = 1 หน้าทั้งเหตุผลปกติและเหตุผล 3 บรรทัด + ป้ายยกเลิก), บิลด์ Release split-per-ABI สำเร็จและติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## ยกระดับ motion หลังจบงาน (2 ธันวาคม 2026)

- ปรับ `JobCompletedDialog` เป็นลำดับ 1.8 วิ ใช้ controller เดียว ไม่วนซ้ำ: glow bloom + วงแหวนกวาดรอบ badge → badge เด้ง elastic → เครื่องหมายถูกวาดเส้นทีละช่วง (Haptic เบาตอนวาดเสร็จ) → shockwave 2 ชั้น + confetti แบบฟิสิกส์ (แรงต้านอากาศ, แรงโน้มถ่วง, พลิกแบบ 3D, 3 รูปทรง) → หัวข้อ/ข้อความ/ปุ่มไล่ขึ้นทีละชั้น; งาน `in_progress` ใช้ประกายดาวกะพริบแทน confetti; Haptic เคารพ `AppPreferencesService.hapticsEnabled` และ reduce motion ข้ามไปสถานะสุดท้ายทันที
- ปัญหาที่พบ → วิธีแก้: จาก keyframe ที่จับภาพ วงแหวนตอนจบยังจางครึ่งวง และ confetti กระจายแคบ → ให้ไล่ความทึบเป็นวงเต็มเมื่อกวาดครบ และเพิ่มความเร็วเริ่มต้น/ปรับแรงต้าน; key, ข้อความ และปุ่มเดิมคงไว้ทั้งหมด ไม่แตะ service/API
- ภาพ keyframe จากการ render ใน test: `.oil-ui/screenshots/job-complete-motion-burst.png`, `job-complete-motion-final.png`, `shift-saved-motion-sparkle.png` (ตัวอักษรเป็นกล่องเพราะ test ไม่โหลดฟอนต์)
- ผลตรวจ: `flutter analyze lib/widgets/job_completed_dialog.dart` ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK), `flutter test` ทั้งแอปผ่าน **227 ข้อ ข้าม 1 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ (`armeabi-v7a` 20.9MB, `arm64-v8a` 22.7MB, `x86_64` 24.1MB), ติดตั้ง `x86_64` และเปิดแอปบน `emulator-5554` แล้ว; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## ส่งแก้รายงานโดยไม่ค้างเหตุผลและรักษารูปเดิม (2 ธันวาคม 2026)

- ปัญหา: แอปต่อข้อความ `[ขอแก้ไข / Revision Required]` กลับเข้า `workDescription` ทำให้ข้อความค้างในระบบ → ตัดเฉพาะบรรทัดที่มี marker ก่อน PATCH ทั้งในหน้าแก้และชั้น service โดยยังแสดงเหตุผลให้ช่างอ่านก่อนส่ง และคงรายละเอียดงานที่อยู่หลังบรรทัดนั้น
- ปัญหา: รูปเดิมหนึ่งรูปเคยหายหลังส่งรายงาน ตามข้อมูลจากเพื่อน; จากโค้ดที่ตรวจ preview ล้มเหลวไม่ได้ลบรูปโดยตรง แต่การลบรูปเดิมไม่มีขั้นยืนยัน → เพิ่มการยืนยันก่อนลบ คง URL และ caption ของรูปที่เหลือเมื่อมีการเพิ่ม/ลบรูป และไม่ส่งฟิลด์ `photos` หากไม่ได้แก้รูป หาก API ไม่ส่ง `photos` หรือส่งรูปแบบที่แอปไม่รู้จักจะไม่เปิดแก้รูปเพื่อป้องกันส่งทับข้อมูล
- ตรวจ README และ DESIGN แล้ว; ยังไม่กู้รูปที่หายจาก DB และยังต้องตรวจร่วมกับ Backend/เพื่อนในระบบจริงหลังส่งรายงาน
- ผลตรวจหลังรวมงาน: `flutter analyze lib/services/technician_service.dart lib/screens/technician_history_screen.dart test/report_revision_test.dart` ผ่าน (0 error/warning, เหลือ info deprecation จาก SDK และ unnecessary_import ในไฟล์เทสต์), `flutter test` ทั้งแอปผ่าน **227 ข้อ ข้าม 1 ข้อ**, บิลด์ Release split-per-ABI สำเร็จ (`armeabi-v7a` 20.9MB, `arm64-v8a` 22.7MB, `x86_64` 24.1MB) และติดตั้งลงอุปกรณ์ที่เชื่อมต่อแล้ว

## ตรวจรายงานตีกลับและรูปแนบ (2 ธันวาคม 2026)

- ปัญหา: กดส่งข้อความเดิมได้และหน้ารายการยังค้างหลังส่ง → ตรวจว่ารายละเอียดหรือรูปเปลี่ยนจริงก่อน PATCH; เมื่อส่งสำเร็จกลับรายการ ลบรายการที่ยืนยันแล้ว และกัน response เก่าทับสถานะใหม่ รายงานที่ตีกลับรอบใหม่ใช้ `updatedAt` ใหม่จึงแสดงได้อีก
- แก้การแสดงรูป storage URL ที่ชี้ IP เครื่อง dev โดยแปลงเป็น API ปัจจุบันเฉพาะเส้นทาง storage และแนบ token เฉพาะ URL storage ของ API; รูปที่สิทธิ์ไม่ถึงอาจยังขึ้นไม่ได้ ค่า URL เดิมในฐานไม่ถูกแก้เพียงเพราะเปิดดู
- เพิ่ม retry GET รายงานหนึ่งครั้งเมื่อ network/timeout หรือ 5xx ไม่ retry 401/403 และไม่ retry PATCH; เพิ่มจุดแดงบน Profile/Settings โดยอิงรายงานของบัญชีปัจจุบัน และล้างเมื่อเปลี่ยนบัญชีหรือรายงานส่งสำเร็จ ตรวจ README และ DESIGN แล้ว
- ผลตรวจ: `flutter test` ผ่าน 224 ข้อ ข้าม 1 ข้อ; analyze ไฟล์ที่แก้ไม่มี warning/error เหลือ info deprecation จาก SDK; build Release split-per-ABI สำเร็จ ติดตั้ง x86_64 และเปิดใหม่ใน `emulator-5554` รายการบัญชีที่เปิดอยู่แสดงงานตีกลับ 0 จึงยังไม่ได้ยืนยันรูปเดิมและการส่งซ้ำกับ API จริงหลังแก้รอบนี้

## แจ้งเตือนและแก้รายงานตีกลับ (2 ธันวาคม 2026)

- ปัญหา: เว็บส่งรายงานกลับแต่แอปไม่มีสัญญาณและรายงานที่ไม่มี session อาจไม่ปรากฏในประวัติ → ตรวจ `GET /technician-reports` ทุก 10 วินาทีขณะเปิดแอป กรอง draft ของบัญชีปัจจุบันที่มีข้อความ Revision Required แล้วแสดงกล่องกลางจอ เปิดรายงานใบเดิมโดยตรงได้ และเพิ่มกลุ่ม/ตัวกรองงานตีกลับในหน้า Job Code; ปิดแจ้งเตือนแล้วไม่เด้งซ้ำในรอบที่เปิดแอป แต่จะแจ้งอีกเมื่อเปิดแอปใหม่หากยังเป็น draft
- เพิ่มแก้ข้อความ ถ่ายหรือเลือกรูป ลบรูป และส่งรายงานเดิมผ่าน PATCH โดยคงรูปเดิมที่ไม่ได้ลบ จำกัดรูปใหม่รวมไม่เกิน 4 รูป หากรูปเดิมมีรูปแบบที่แอปอ่านไม่ได้จะไม่แก้รูปนั้น; แก้การ dispose controller ก่อน animation ปิด dialog เสร็จที่พบจาก widget test
- ปรับหน้ากำลังส่งให้มีสถานะกลางจอและปรับหน้าจบงานให้เรียบขึ้น ตรวจ README, DESIGN และ PROJECT_STRUCTURE แล้ว การตรวจ 10 วินาทีเป็น foreground polling ไม่ใช่ push และขึ้นกับการเชื่อมต่อและรูปแบบข้อความจากเว็บ ยังต้องทดสอบ workflow จริงกับฝั่งเพื่อน รวมทั้งการอัปโหลดรูปและสถานะกะหลังส่งซ้ำ
- ตรวจพบจาก emulator ว่าแจ้งเตือนแสดงจริงในบัญชีที่เปิดอยู่ แต่ Job Code เดิมกดไม่ได้เมื่อไม่มีงานเปิด → เปิดทางเข้ารายการแม้ไม่มีงาน พร้อมทดสอบกรณีดังกล่าว; ชุดทดสอบทั้งหมดก่อนแก้ทางเข้า 219 ข้อผ่าน ข้าม 1 ข้อ และชุดทดสอบช่าง/รายงานหลังแก้ผ่าน 56 ข้อ; analyze ไฟล์ที่เปลี่ยนไม่มี error/warning เหลือ info deprecation จาก SDK
- จากภาพผู้ใช้ หน้าแก้รายงานใน dialog แคบเกินไป → เปลี่ยนเป็นหน้าเต็มจอ ขยายพื้นที่ข้อความและรูป และเพิ่มแอนิเมชันยืนยันหลัง PATCH สำเร็จ รองรับลดการเคลื่อนไหว; ทดสอบ revision หลังเปลี่ยน 7 ข้อผ่าน และ analyze ไฟล์หน้าจอไม่มี error/warning
- Build Release split-per-ABI สำเร็จ ติดตั้ง x86_64 ใน `emulator-5554` และเปิดแอปใหม่ ตรวจเห็นแจ้งเตือนจริงและกดเปิดหน้าแก้เต็มจอได้ ภาพแนบเดิมหนึ่งในสองรูปโหลดตัวอย่างไม่สำเร็จ ยังไม่ได้ตรวจสาเหตุหรือทดลองส่งรายงานจริง
- ผู้ใช้พบเหตุผลขอแก้ไขปะปนในช่องรายละเอียดงาน → แยกข้อความตั้งแต่ marker `[ขอแก้ไข / Revision Required]` เป็นกล่องอ่านอย่างเดียว คงข้อความทุกครั้งแล้วต่อกลับใน `workDescription` ก่อนส่ง เนื่องจาก Backend ยังเก็บรวมฟิลด์เดียว; หากมีข้อความอื่นหลัง marker ก็จะแสดงในกล่องนี้ด้วย ตรวจ widget test หลายรอบผ่านและ analyze ไม่มี error/warning
- ปรับ motion ส่วนกลางตามคำขอทั่วแอป: หน้าใหม่ slide/fade พร้อมหน้าเดิมเคลื่อน, แท็บ fade/rise โดยเก็บ state, ปรับจังหวะ entry ที่ใช้ร่วมกัน, เพิ่ม transition ระหว่างขั้นตอนส่งและเอฟเฟกต์ยืนยันรายงาน/จบงาน ใช้ reduce motion ตามระบบ; ยังไม่ได้ตรวจ motion ทุกหน้าหรืออุปกรณ์จริง
- ผลตรวจหลังปรับ motion และแยกเหตุผล: `flutter test` ผ่าน 220 ข้อ ข้าม 1 ข้อ; analyzer ไฟล์ที่เปลี่ยนไม่มี warning/error เหลือ info deprecation จาก SDK
- Build Release split-per-ABI ล่าสุดสำเร็จ ติดตั้ง x86_64 และเปิดใหม่บน `emulator-5554` ตรวจพบกล่องรายงานตีกลับแสดงจริง แต่การกดเปิดรายงานรอบล่าสุดขึ้น `Unable to load report` และยังไม่ทราบ HTTP status หรือสาเหตุ จึงยังยืนยันหน้าแยกเหตุผลกับข้อมูลจริงและ workflow ส่งซ้ำไม่ได้; API ตอบ 401 เมื่อทดสอบโดยไม่ส่ง token ซึ่งยืนยันเพียงว่า endpoint ตอบสนอง ไม่ยืนยันสิทธิ์บัญชีจริง
- เปิดแอปและลองอีกครั้งแล้วเปิดรายงานจาก API จริงได้ เห็นเหตุผลแยกจากรายละเอียดบน emulator รูปเดิมหนึ่งรูปยังโหลดตัวอย่างไม่ได้; ยังไม่ทราบสาเหตุการโหลดรายงานล้มเหลวครั้งก่อน และยังไม่ได้ทดลอง PATCH ส่งรายงานจริงหรือประเมิน motion ทุกหน้าด้วยสายตา

## แก้รายงาน draft และสลับบัญชี (2 ธันวาคม 2026)

- ปัญหา: รายงานที่ผู้ตรวจส่งกลับเป็น draft แก้จากแอปไม่ได้ → เพิ่มป้าย draft และแก้ข้อความจากประวัติของช่าง โดยอ่านรายงานล่าสุดและส่ง `PATCH /technician-reports/:id` พร้อม `workDescription` และ `status: submitted` ไม่ส่งฟิลด์รูปเพื่อคงรูปเดิม ตรวจสถานะและ `updatedAt` ก่อนส่ง แต่ Backend ยังไม่ได้ยืนยันการตรวจพร้อมกันแบบ atomic; ยังไม่ทดสอบส่งรายงานจริง
- ข้อจำกัด: หน้า History ยังผูกกับ session และแสดงรายงานที่จับคู่ได้เท่านั้น; ยังแก้รูปแนบไม่ได้และยังไม่เปิดแก้สำหรับ Admin; ไม่มี push notification และไม่ได้ยืนยัน route ที่ deploy จริง รายงาน draft ไม่ได้แปลว่าถูกขอแก้ไขทุกใบ
- ปัญหา: เมื่อเลือกบัญชีใหม่ แอปเรียก `POST /auth/logout` แม้ต้องการเก็บ session; Backend source ล่าสุดทำให้ token ของบัญชีนั้นใช้ไม่ได้ → งดเรียก logout เมื่อสลับบัญชี แต่ logout จริงยังเรียกเหมือนเดิม ปรับระยะไม่ใช้งานเป็น 3 วัน; token Backend source ล่าสุดอายุ 24 ชม. ไม่มีหลักฐาน refresh จึงยังรับประกัน 3 วันไม่ได้และ token ที่ถูกยกเลิกแล้วต้อง login ใหม่
- ตรวจ `README.md` และ `PROJECT_STRUCTURE.md` แล้ว อัปเดตความสามารถและข้อจำกัด; ชุดทดสอบทั้งหมดก่อนแก้ logout ผ่าน 213 ข้อ ข้าม 1 ข้อ และหลังแก้ logout ทดสอบ auth/revision ผ่าน 24 ข้อ; analyze 5 ไฟล์ไม่มี warning/error เหลือ SDK deprecation 3 รายการ ยังไม่ได้ทดสอบสลับบัญชีจริงครบ 3 วันหรือ workflow รายงานจริง
- Build Release split-per-ABI สำเร็จ ติดตั้ง x86_64 ใน `emulator-5554` และสั่งเปิดแอปแล้ว ยังไม่ได้ตรวจการใช้งานจริงหลังติดตั้ง

## รวมโค้ด Backend API Contract Alignment จาก `main` (`e966136`) (2 ธันวาคม 2026)

- ดึง commit `e966136` จาก `origin/main` ลงเครื่องโดยเก็บงานค้าง 20 ไฟล์ครบ (`pubspec.lock` merge ผ่านเรียบร้อย): ฝั่ง Backend ปรับ `technician_service.dart` ให้ยิงตรงเข้า `/work-sessions/...` และ `_getHistoryFromNestApi` (ตัด route `/technician/*` ที่ 404 ทิ้ง), ส่ง `?userId=` ใน `GET /work-sessions/active` และ `?teamMemberId=` ใน `GET /work-assignments`, ส่ง `latitude`/`longitude`/`accuracy`/`selfieStorageKey` เป็นฟิลด์ DTO จริงตอน checkout, ส่ง `{'jobStatus': jobStatus}` ตัวเดียวใน `confirm-job-status`, และตัด `GET /team-members` + `_getReferenceData` ส่วนเกินในหน้า History; เพิ่มคอมเมนต์ใน `payroll_service.dart` และเพิ่ม `api_app_test.md`
- ปัญหาที่พบ → วิธีแก้: มีไฟล์ขยะ `tatus` (ผล `git diff` ที่มี ANSI code) ติดมาใน commit ของฝั่ง Backend → ลบไฟล์ `tatus` ออกจากเครื่องแล้ว
- ผลตรวจ: `flutter analyze lib/services/technician_service.dart lib/services/payroll_service.dart` ผ่าน (**No issues found!**), `flutter test test/technician_attendance_test.dart test/payroll_management_test.dart` ผ่านครบ **57/57 ข้อ**; ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

## แนบรูปการทำงานจากในเครื่องในหน้ารายงานช่าง (1 ธันวาคม 2026)

- เพิ่ม `image_picker` (`^1.2.4`) และปุ่ม **เลือกจากเครื่อง (`From Device`)** ข้างปุ่มถ่ายรูปใน `TechnicianReportScreen` รองรับเลือกหลายรูปพร้อมกัน (`pickMultiImage` / `pickImage`), ย่อขนาดสูงสุด `1600px` คุณภาพ `85%`, จำกัดไม่เกิน 4 รูป, บันทึกถาวรลง draft ผ่าน `LocalPhotoStore` และอัปโหลดผ่าน pipeline เดิม (ไม่แก้ Backend)
- ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ 49 ข้อ (รวมเทสต์แนบรูปจากเครื่องและจำกัดสูงสุด 4 รูป); ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## แยกโหมดช่างออกจาก Admin (1 ธันวาคม 2026)

- ปัญหา: บัญชี `Admin` เห็นช่อง Job Code และงานค้างทั้งหมดในหน้า Attendance → ปรับ `AuthService.hasTechnicianRole()` ให้เปิดโหมดช่างเฉพาะ role `Technician` และเพิ่ม `AuthService.hasTechnicianHistoryAccess()` / `canViewTechnicianHistory()` เพื่อให้ `Admin` และ `Technician` ยังดู **Job & Report History** ใน Settings และ Quick Drawer ได้ตามเดิม
- ผลตรวจ: `flutter analyze` (4 ไฟล์) ผ่าน (0 error/warning), `flutter test test/technician_attendance_test.dart test/settings_screen_test.dart` ผ่านครบ 58 ข้อ; ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## ปรับความลื่น 60/120fps (1 ธันวาคม 2026)

- ปรับ `MainActivity.kt` ให้ล็อก `preferredDisplayModeId` และ `preferredRefreshRate` สูงสุดซ้ำใน `onResume()` (กันระบบสลับกลับ 60Hz เมื่อพับจอ), เพิ่ม `cacheExtent: 600` และครอบการ์ด Work Ticket ด้วย `RepaintBoundary` ใน `TechnicianJobsScreen` และครอบส่วนแอนิเมชันฉลองใน `JobCompletedDialog` ด้วย `RepaintBoundary`
- ผลตรวจ: รัน `flutter analyze` (2 ไฟล์), `flutter test test/technician_attendance_test.dart` (48 ข้อ), บิลด์ Release APK (`--split-per-abi --obfuscate`) และติดตั้งลงทั้งมือถือ `f7edc900` และ `emulator-5554`; ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## ปิดช่องโหว่และจุดเสี่ยง Human Error / UI Race (1 ธันวาคม 2026)

- ปัญหาที่พบ: (1) การแตะการ์ด `in_progress` Work Order จากลิสต์สามารถเลือกงานโดยข้ามเงื่อนไข `>= 08:00` / เช็คอิน / `OT Bonus` ในหน้า Job Details ได้, (2) การแตะซ้ำเร็วๆ ในลิสต์หรือหน้ารายละเอียดอาจ push/pop ซ้ำ, (3) การกด Back ในหน้ารายงานเมื่อพิมพ์ข้อความค้างไว้ (ไม่มีรูป) อาจออกโดยไม่บันทึก draft ทันที, (4) หน้าใบลาสามารถกดส่งขอลาย้อนหลังหรือช่วงวันที่ผิดลำดับเข้า HR โดยไม่เตือนก่อน → บังคับงาน `in_progress` เข้าหน้า Job Details เสมอ, เพิ่มตัวล็อก `_navigating` และ `_popped` (`_safePop`) กันแตะซ้ำ, บันทึก draft ทันทีใน `PopScope` ก่อนออกจากหน้ารายงาน, และเพิ่มการเช็กวันสิ้นสุด < วันเริ่มต้น + กล่องยืนยันลานับย้อนหลังใน `LeaveTrialTab._submitToHr()` (ไม่กระทบ Backend/API)
- ผลตรวจ: `flutter analyze` (3 ไฟล์) ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart test/work_trial_screen_test.dart` ผ่านครบ 54 ข้อ; ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## ปรับจังหวะส่งรายงาน, ตรวจสอบกับเซิร์ฟเวอร์ และฉลองแยกสถานะงาน (1 ธันวาคม 2026)

- ปัญหา: ตอนกดส่งรายงานเปลี่ยนหน้าเร็วเกินไปจนไม่เห็นจังหวะตรวจสอบเซิร์ฟเวอร์ และงานสถานะ `in_progress` ขึ้นแค่ SnackBar ธรรมดา → เพิ่ม 4 ขั้นตอนแบบมีจังหวะพอดีมือใน `TechnicianReportScreen` (`ตรวจสอบการเชื่อมต่อ` → `ส่งรายงาน` → `ยืนยันกับเซิร์ฟเวอร์` → `ส่งรายงานสำเร็จแล้ว ✓` พร้อมปุ่มสีเขียว+สั่น Haptic); อัปเกรด `JobCompletedDialog` ด้วย **Pulse Ring + Sparkle/Confetti 28 ชิ้น + Elastic Pop + Haptic** และแยกข้อความเป็น **`บันทึกรายงานประจำรอบแล้ว!`** (`Shift Report Saved!`) สำหรับงาน `in_progress` โดยรีเฟรชหน้าหลักก่อนเปิด dialog
- ผลตรวจ: `flutter analyze` (4 ไฟล์) ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ 48 ข้อ (รวมเทสต์ `JobCompletedDialog` ของ `in_progress`); ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## เงื่อนไขงาน `in_progress` หลัง 08:00 น., เช็คอินก่อน และ OT Bonus หลัง 17:00 น. (1 ธันวาคม 2026)

- ปัญหา: งานสถานะ `in_progress` ยังไม่มีเงื่อนไขเวลาและตรวจการเช็คอินประจำวันก่อนกดทำต่อ → เชื่อม `alreadyClockedIn` จาก `TechnicianJobActionZone` สู่ `TechnicianJobsScreen` และ `TechnicianJobDetailScreen`, บังคับต้องเช็คอินเข้างานวันนี้แล้วและหลัง `08:00` น. (เวลาไทย UTC+7) จึงกดปุ่ม `Continue This Job` ได้ (ทั้งในหน้า Job Details และ `AttendanceScreen._technicianCheckIn()`), และหลัง `17:00` น. แสดงแบนเนอร์และปุ่ม **`Continue This Job (OT Bonus)`** สี amber
- ผลตรวจ: `flutter analyze` (4 ไฟล์) ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ 47 ข้อ (รวมเทสต์ 07:30, 09:00 ไม่เช็คอิน, 09:00 เช็คอินแล้ว, และ 17:30 OT Bonus); ตรวจ README แล้วภาพรวมไม่เปลี่ยน

## ปรับดีไซน์ Work Ticket, ตัวกรองชิดซ้าย และปุ่มหน้า Job Details (1 ธันวาคม 2026)

- ปัญหา: การ์ดพื้นขาวเรียบก่อนหน้าดูจืด ขาดมิติ และปุ่มกรองไม่ชิดขอบซ้าย; ส่วนการ์ด `AmbientPanel` พื้นน้ำเงินเดิมซ้ำกับหลายหน้า → ปรับการ์ดงานที่มอบหมายเป็น **Work Ticket / Boarding Pass** (`AppColors.surface` มีเงานุ่ม + แถบหัวการ์ดสีเต็มด้านบน: teal gradient สำหรับ `IN PROGRESS` และ amber gradient สำหรับ `SCHEDULED`) พร้อม **กล่องเวลากะด้านขวา (`date` + `HH:mm–HH:mm`)** ให้สมดุลซ้าย-ขวา, จัด **ตัวกรองสถานะ (`All`, `In Progress`, `Scheduled`) ชิดซ้าย** ตรงแนวช่องค้นหา, และปรับหน้า Job Details ของงาน `in_progress` เป็นป้าย `IN PROGRESS` + ปุ่ม `Continue This Job` (`เลือกเพื่อทำงานนี้ต่อ`)
- ผลตรวจ: `flutter analyze lib/screens/technician_jobs_screen.dart test/technician_attendance_test.dart` ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/technician_attendance_test.dart` ผ่านครบ 46 ข้อ; บิลด์ Release APK (`--split-per-abi --obfuscate`) สำเร็จ (`app-armeabi-v7a-release.apk` 20.7 MB, `app-arm64-v8a-release.apk` 22.5 MB, `app-x86_64-release.apk` 23.9 MB), ติดตั้ง `x86_64` ลง `emulator-5554` และตรวจภาพจริง `.oil-ui/screenshots/job-ticket-after.png` กับ `.oil-ui/screenshots/job-detail-after.png` แล้ว สมดุลและอ่านง่าย; ตรวจ README แล้วภาพรวมไม่เปลี่ยน และอัปเดต DESIGN แล้ว

## เอกสารขอแสดงสถานะงานในรายงาน (1 ธันวาคม 2026)

- ปัญหา: ส่งรายงานแล้วไม่ได้หมายความว่างานเสร็จเสมอ แต่หน้าผู้ตรวจอาจไม่แสดงสถานะที่ช่างเลือก → จัดทำ `problem/WORK_REPORT_PROGRESS_FOR_BACKEND.md` อธิบายความต่างระหว่างสถานะรายงานกับสถานะงาน พร้อมตัวอย่าง session และคำถามให้ทีมเว็บ/Backend ตรวจ ไม่แก้ API หรือพฤติกรรมแอป
- ตรวจ README แล้วภาพรวมไม่เปลี่ยน และเพิ่มเอกสารใน PROJECT_STRUCTURE; รอบเอกสารนี้ไม่ได้รันทดสอบหรือ build เพิ่ม สถานะเว็บและ contract ที่ยังไม่ยืนยันระบุเป็นคำถามในเอกสาร

## สถานะพักงานและเมนูตั้งค่า (1 ธันวาคม 2026)

- ปัญหา: session พักใน Backend ยังมี status active พร้อม `currentSegmentType=break` แต่แอปตรวจสถานะพักแบบเก่า จึงยังแสดง On Site; และมีหน้าถามเช็กเอาต์ซ้ำหลังกดยืนยันพัก → อ่าน segment แยกพักจากทำงาน และตัดคำถามซ้ำที่ใช้คำผิดออก
- พักและกลับเข้าทำงานใช้ route `/work-sessions/:id/break` และ `/resume` ใน session เดิมตาม Backend ไม่สร้างเช็กอินใหม่; แสดงเวลานับตั้งแต่เช็กอินตามจริงซึ่งรวมเวลาพัก ไม่อ้างเป็นชั่วโมงสุทธิ เพราะ API ที่ตรวจไม่มีเวลาทำงานสุทธิของ segment
- เพิ่มทางเข้า Settings ในเมนูสามขีดตามคำขอ ตรวจและอัปเดต README แล้ว
- ทดสอบ `flutter test` ทั้งชุดผ่าน 204 ข้อ ข้าม 1 ข้อ รวมทดสอบเปลี่ยนสถานะพัก/กลับเข้า session เดิมและเปิด Settings จากเมนู; analyze ไม่มี error/warning มีเฉพาะ SDK deprecation info ยังไม่ได้ทดสอบกดพักหรือกลับงานจริงหลังแก้
- Build Release สำเร็จ ติดตั้ง x86_64 และเปิดใหม่บน emulator-5554 ตรวจภาพ session จริงที่พักอยู่พบ `ON BREAK` และ `RESUME WORK`; หลังจากนั้นเห็นหน้า On Site แต่ไม่ได้เป็นผู้กดกลับงานเอง จึงไม่สรุปผลการกดจริงจากการตรวจนี้

## ยืนยันรายงานและประวัติงานช่าง (1 ธันวาคม 2026)

- ปัญหา: หลังส่งรายงานอาจเสียเครือข่ายจนไม่ทราบว่าบันทึกแล้วหรือไม่ → เก็บสถานะส่งแยกตามผู้ใช้และ session และตรวจ `GET /technician-reports` ว่ามีรายงานสถานะที่ส่งแล้วซึ่งตรงทั้ง session และกะก่อนยืนยันสำเร็จ; หากยังยืนยันไม่ได้ เก็บแบบร่างไว้และตรวจซ้ำโดยไม่ POST ซ้ำ เก็บรูปบนเครื่องและสถานะรูปที่อัปโหลดแล้วในแบบร่าง ข้อจำกัดคือหาก API ไม่แสดงรายงานที่ส่งแล้ว แอปจะคงสถานะรอตรวจและต้องให้ผู้ดูแลตรวจ
- ปัญหา: ประวัติกะขึ้น `JOB` และ `/work-sessions/my-sessions` ถูกนำไปค้นเป็น UUID → ใช้ `GET /work-sessions` ที่มีอยู่ จับชื่อและเลขจาก `scheduledJobId`, ตรวจรายการที่ไม่พบด้วย route รายละเอียด และซ่อนเฉพาะเมื่อได้ 404; ข้อมูลที่ยังไม่ยืนยันว่าลบยังเก็บแสดง
- ตรวจ API จริงพบกะ Bom V.2 `WO-000018-BV-1HF9` สถานะ scheduled แต่ไม่พบ assignment กะนั้นใน `GET /work-assignments`; เว็บแสดงในปฏิทินแต่ API กะไม่มีฟิลด์เจ้าของที่ยืนยันได้ จึงยังไม่จับคู่ด้วยชื่อ ต้องให้ Backend ยืนยันแหล่งการมอบหมาย ส่วนกะ `2T9H` และ `2FOT` พบรายงานสถานะ submitted แล้ว
- ตรวจ API รายงานล่าสุดด้วย UUID ทดสอบพบว่ารับชื่อฟิลด์ `scheduledJobId` แต่ยังปฏิเสธ `jobCode`; ไม่ได้เพิ่มฟิลด์ที่ API ไม่รับหรือทดสอบสร้างรายงานจริงเพิ่มเติม ตรวจและอัปเดต README แล้ว
- Analyze ไฟล์ที่เกี่ยวข้องไม่มี error/warning มี SDK deprecation info; `flutter test` ทั้งชุดผ่าน 201 ข้อ ข้าม 1 ข้อ ครอบคลุมตรวจจับงานที่ลบ, รหัสกะ, กู้รูป และไม่ส่งรายงานซ้ำ
- Build Release แยก ABI สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน emulator-5554 แล้ว ยังไม่ได้ทดสอบส่งรายงานจริงหลังปรับการตรวจยืนยัน

## แจ้งงานที่ถูกนำออกและตรวจงานถี่ขึ้น (1 ธันวาคม 2026)

- กรณี session กะที่จบแล้วไม่มีการมอบหมายและ API อ่านรายการมอบหมายได้ครบตามเงื่อนไข แอปแจ้งว่างานไม่ถูกมอบหมายให้ผู้ใช้แล้ว โดยไม่อ้างว่าใครลบ; แจ้งหนึ่งครั้งต่อ session ในอายุหน้าจอ และไม่แจ้งหากโหลดรายการไม่สำเร็จ
- ปรับรอบตรวจงานช่างจาก 30 เป็น 10 วินาทีเมื่อหน้า Attendance ทำงาน เพื่ออัปเดตงานใหม่และรายการที่เปลี่ยน ไม่ใช่ push แบบทันทีและอาจช้ากว่านี้ตามเครือข่าย; หยุดตรวจระหว่างเปิดรายงานหรือกำลังทำรายการ
- ทดสอบโหมดช่าง 38 ข้อผ่าน รวมข้อความแจ้งและ API โหลดล้มเหลว; analyze ไม่มี error/warning มี SDK deprecation info ตรวจ README แล้วภาพรวมไม่เปลี่ยน
- Build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน emulator-5554 แล้ว; ยังไม่ได้ทดสอบการเปลี่ยนมอบหมายสดกับ Backend จริงในรอบนี้

## ปลดล็อกรายงานของกะที่ยกเลิกมอบหมาย (1 ธันวาคม 2026)

- ตรวจ API จริงพบ session ที่เช็กเอาต์ยังอ้างถึง Scheduled Job เดิม แต่ไม่พบการมอบหมายกะนั้นแล้ว ทำให้แอปแสดง `JOB` และบังคับรายงาน → หากโหลดรายการมอบหมายสำเร็จและมีน้อยกว่า 200 รายการ แอปจะไม่บังคับรายงานของกะที่ไม่ได้มอบหมายให้ผู้ใช้ และไม่บังคับ session ที่ API ระบุชัดว่าไม่มีทั้งรหัสใบงานและกะ เก็บ session และแบบร่างไว้; หากโหลดรายการไม่สำเร็จหรือมีรายการมากจะไม่อนุมานว่ายกเลิกมอบหมาย
- ทดสอบจำลองโหมดช่าง 37 ข้อผ่าน รวมกรณีโหลดรายการไม่สำเร็จ; analyze ไม่มี error/warning มี SDK deprecation info ตรวจ README แล้วภาพรวมไม่เปลี่ยน ยังไม่ได้ยืนยันบน emulator หลังติดตั้ง
- Build Release สำเร็จ ติดตั้งและเปิดแอปบน emulator-5554 แล้ว ตรวจภาพหลังติดตั้งพบหน้า Attendance ไม่ถูกบังคับเปิดรายงานค้าง

## คืน scheduledJobId ในรายงาน (1 ธันวาคม 2026)

- ตามคำขอ คืนฟิลด์ `scheduledJobId` คู่กับ `workSessionId` ใน payload รายงานกะ หลังทดลองไม่ส่งแล้ว Backend ตอบเงื่อนไขลงเวลา; API ที่ตรวจก่อนหน้านี้ปฏิเสธฟิลด์ดังกล่าว จึงยังไม่ยืนยันการส่งสำเร็จและต้องรอ Backend ตรวจ contract ตรวจและอัปเดต README แล้ว
- ทดสอบโหมดช่าง 35 ข้อผ่าน analyze ไม่มี error/warning มี SDK deprecation info; Build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปบน emulator-5554 แล้ว

## ทดลองส่งรายงานกะด้วย session (1 ธันวาคม 2026)

- ปัญหา: API ตอบ `property scheduledJobId should not exist` → ตามคำขอทดลองส่ง `workSessionId` โดยไม่ส่ง `scheduledJobId` ใน `POST /technician-reports` และปฏิเสธก่อนส่งหากงานกะไม่มี session; การเช็กอินยังส่ง scheduledJobId ตามเดิม
- ทดสอบจำลองโหมดช่าง 35 ข้อผ่าน รวมชื่อฟิลด์เช็กอิน/รายงานและการแจ้ง error; analyze ไม่มี error/warning มี SDK deprecation info ตรวจและอัปเดต README แล้ว ยังไม่ได้ยืนยันกับ production ว่าส่งสำเร็จหรือ Backend ผูกรายงานกับกะได้ถูกต้อง
- Build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน emulator-5554 แล้ว

## เปิด Scheduled Job เพื่อทดสอบ (1 ธันวาคม 2026)

- ตามคำขอผู้ใช้ ปลดล็อกการเลือกและเริ่ม Scheduled Job ที่มอบหมายและยังไม่ปิด เพื่อทดสอบ flow จนถึงการส่งรายงาน โดยคงการแยกชนิด ID และแสดง error หาก Backend ปฏิเสธ; API รายงานที่ตรวจครั้งก่อนยังไม่รับ scheduledJobId จึงอาจส่งไม่ผ่านและค้างขั้นตอนรายงาน การทำรายการจริงอาจสร้าง session จริง
- ทดสอบโหมดช่างจำลอง 35 ข้อผ่าน รวม payload และกรณี Backend ปฏิเสธรายงาน; analyze ไม่มี error/warning มี SDK deprecation info ตรวจและปรับ README แล้ว ยังไม่ได้ทดสอบ flow จริงบน production
- Build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน emulator-5554 แล้ว

## ตัวกรองประวัติงานช่าง (1 ธันวาคม 2026)

- ปัญหา: ปุ่มสถานะกดซ้ำแล้วยกเลิกไม่ได้ และปุ่มช่างย้ายแถวเมื่อความกว้างปุ่มที่เลือกเปลี่ยน → กดสถานะเดิมหรือ My Jobs ซ้ำเพื่อกลับไปแสดงทั้งหมด และแยกตัวกรองสถานะกับช่างเป็นคนละกลุ่ม
- Widget test ตรวจการกดซ้ำและตำแหน่งปุ่ม พร้อมชุดทดสอบช่างรวม 35 ข้อผ่าน; analyze ไม่มี error/warning มี SDK deprecation info ตรวจ README แล้วภาพรวมไม่เปลี่ยน
- Build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปบน emulator-5554 แล้ว ยังไม่ได้ตรวจภาพหน้าประวัติหลังติดตั้ง

## หน้าใบลาและหัวข้อแถบเมนู (1 ธันวาคม 2026)

- ปัญหา: หน้าใบลาแสดงข้อความยอดวันลาที่ยังไม่มีข้อมูล → นำแถบและข้อความยอดคงเหลือออก คงคำอธิบายว่านับวันปฏิทินรวมวันหยุด โดยไม่เปลี่ยนการส่งใบลา
- ปัญหา: หัวข้อหน้าลงเวลาใช้รูปแบบตัวอักษรเฉพาะ ต่างจากแท็บอื่น → ใช้รูปแบบ AppBar จากธีมกลางเหมือนแท็บอื่น ไม่เปลี่ยนการทำงาน
- Analyze สองไฟล์ไม่มี error/warning มี SDK deprecation info; ทดสอบใบลา/Pay 9 ข้อ และ UI 11 ข้อผ่าน ตรวจ README แล้วภาพรวมไม่เปลี่ยน
- Build Release แยก ABI สำเร็จ ติดตั้ง x86_64 และเปิดแอปบน emulator-5554 แล้ว ยังไม่ได้ตรวจเปรียบเทียบภาพทุกแท็บหลังติดตั้ง

## แก้สคริปต์เปิด Emulator (1 ธันวาคม 2026)

- ปัญหา: เครื่องหมาย `&` ในคำสั่งตั้งชื่อหน้าต่างถูก cmd ตีความเป็นตัวแบ่งคำสั่ง ทำให้ขึ้น `'Android' is not recognized` → escape เครื่องหมาย และปรับข้อความเตือน health check ไม่ให้สรุปว่าอินเทอร์เน็ตมีปัญหาเพียงอย่างเดียว
- ตรวจคำสั่ง title ด้วย cmd สำเร็จ และตรวจ API `/health` ได้ HTTP 200 หลังจากก่อนหน้านี้ตอบ 502; ไม่ได้เปิด emulator อีกตามที่ผู้ใช้ปิดไว้ ไม่ได้เปลี่ยนโค้ดแอป จึงไม่ได้ build APK ตรวจ README แล้ววิธีใช้งานไม่เปลี่ยน

## แก้การโหลดประวัติรายงานช่าง (1 ธันวาคม 2026)

- ตาม contract ล่าสุด การอ่าน `GET /technician-reports` คืน array และไม่ใช้ query → เลิกเติม `limit`/`page` และอ่านผลครั้งเดียวทั้งใน dashboard และ history ป้องกันดึงซ้ำเมื่อมี 200 รายการขึ้นไป; ทดสอบจำลองโหมดช่าง 34 ข้อผ่าน รวมตรวจว่าไม่มี query, analyze ไม่มี error/warning มี SDK deprecation info; ตรวจ README แล้วภาพรวมไม่เปลี่ยน ยังไม่ได้ตรวจ API จริงซ้ำ
- Build Release แยก ABI สำเร็จ ติดตั้ง x86_64 ลง emulator-5554 และสั่งเปิดแอปใหม่แล้ว
- ปัญหา: หน้า History เรียก `GET /technician-reports/my-reports` ก่อน ทำให้ Backend นำ `my-reports` ไปค้นในคอลัมน์ UUID → ใช้ `GET /technician-reports` ที่มีอยู่โดยตรง และแสดง session ของช่างทั่วไปเฉพาะที่ยืนยัน ID เจ้าของตรงกับบัญชี; session ที่ไม่มี ID เจ้าของจะไม่แสดงเพื่อป้องกันการแสดงผิดคน
- ทดสอบจำลองโหมดช่าง 34 ข้อผ่าน รวมการตรวจ route และกรองเจ้าของ; analyze ไม่มี error/warning มี SDK deprecation info เท่านั้น ตรวจ README แล้วภาพรวมไม่เปลี่ยน ทั้งนี้ยังไม่ได้ยืนยันรายการจริงหรือสิทธิ์กรองฝั่ง server และยังไม่แก้ข้อจำกัดการส่งรายงาน Scheduled Job
- Backend แจ้งเพิ่มเติมว่า `GET /technician-reports` ใช้ JWT หา TeamMember และกรองรายงานตาม technician ID โดยไม่ต้องให้แอปส่ง ID; เป็นข้อมูล contract ที่แจ้งมา ยังไม่ได้ทดสอบสิทธิ์บน production รอบนี้ Build Release แยก ABI สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน emulator-5554 แล้ว

## ปรับข้อความหน้าตั้งค่า (1 ธันวาคม 2026)

- ปัญหา: ข้อความไทยและอังกฤษบางรายการยาวและอ่านไม่เป็นธรรมชาติ → ปรับชื่อและคำอธิบายเรื่องการสั่น เสียง ล็อกค่าแรง การเตือนงาน แคช และประวัติงานให้อ่านง่ายขึ้น โดยคงการทำงานและภาษาอื่นเดิม
- ตรวจ `flutter analyze --no-fatal-infos lib/screens/settings_screen.dart` ไม่มี error/warning มี SDK deprecation info; `flutter test` ผ่าน 193 ข้อ ข้าม 1 ข้อ ตรวจ README แล้วไม่ต้องเปลี่ยนภาพรวมหรือวิธีรัน
- Build Release แบบแยก ABI สำเร็จ ติดตั้ง x86_64 และสั่งเปิดแอปใหม่บน emulator-5554 แล้ว; ยังไม่ได้ตรวจภาพหน้าตั้งค่าหลังติดตั้ง

## ผลล่าสุด — แสดง Scheduled Job ที่มอบหมาย (30 พฤศจิกายน 2026)

- 1 ธันวาคม 2026: ปรับหน้ารายการและรายละเอียดงานให้วันที่และเวลาอ่านง่าย พร้อมแสดงข้อความว่ากะดูรายละเอียดได้อย่างเดียวและเหตุใดยังเริ่มไม่ได้ ปัญหาคือเดิมแสดงเวลา ISO ดิบและสถานะไม่ชัด → แปลงเวลาแบบมีเขตเวลาเป็นเวลาไทย UTC+7, ระบุกรณีข้อมูลไม่มีเขตเวลา และคงข้อมูลดิบเมื่ออ่านรูปแบบไม่ได้ โดยไม่แตะ API หรือเงื่อนไขรับงาน
- ตรวจด้วย `flutter test` ทั้งชุดผ่าน 193 ข้อ ข้าม 1 ข้อ รวมกรณีข้ามวันและข้อมูลเวลาไม่สมบูรณ์; analyze ไฟล์ที่เกี่ยวข้องไม่มี error/warning มีเพียง SDK deprecation info; build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปบน emulator-5554 แล้ว บัญชีที่เปิดอยู่ไม่มีกะที่มอบหมาย จึงตรวจหน้ากะจริงด้วยภาพหลังติดตั้งไม่ได้ ส่วนข้อความและรูปแบบเวลาตรวจด้วย widget test; ตรวจ README และอัปเดตคำอธิบายแล้ว

- 1 ธันวาคม 2026: ปรับ Work Session self check-in ตามข้อมูล Backend v212 ปัญหาที่พบคือ API จริงตอบ 400 เพราะ payload เดิมส่ง `teamMemberId` และ `createdBy` ซึ่งไม่ได้รับแล้ว → เรียก `POST /work-sessions/check-in` โดยตรง ส่ง ID ตามชนิดงานและหลักฐานที่มี ให้ Backend ใช้ตัวตนจาก JWT; ถอดการเก็บ ID สำหรับ payload เดิมโดยคงการจับคู่ข้อมูลเพื่อแสดงรายการ
- ตรวจ API production ด้วย UUID ที่ไม่ถูกต้องโดยไม่สร้าง Session: payload เดิมถูกปฏิเสธด้วยข้อความว่าทั้งสองฟิลด์ไม่ควรมี ส่วน payload ใหม่ผ่านการตรวจชื่อฟิลด์แต่ยังได้ 400 จาก UUID ทดสอบ ผลนี้ไม่ยืนยันการเช็กอินจริง; ทดสอบโหมดช่าง/attendance/check-in 66 ข้อผ่าน รวม 409 กรณียังไม่มีสแกนเช้าที่นับได้ และ analyze ไม่มี warning/error มีเพียง SDK deprecation info; build Release สำเร็จ ติดตั้ง x86_64 และเปิดแอปบน emulator-5554 แล้ว
- ตรวจ API รายงานจริงซ้ำยังตอบว่าไม่รับฟิลด์ระบุกะงาน จึงยังไม่ปลดล็อก Scheduled Job หรืออ้างว่า workflow ถึงส่งรายงานใช้งานได้ครบ ตรวจ README และปรับคำอธิบาย check-in แล้ว

- 1 ธันวาคม 2026: ลบชื่อเส้นทางสรุปและสลิปเดิมออกจากเอกสารและ log ตามคำขอ ปัญหาคือชื่อที่เลิกใช้ยังปรากฏในประวัติ → เปลี่ยนเป็นคำอธิบายทั่วไปโดยคงผล HTTP และประวัติการแก้ไว้ ไม่เปลี่ยนโค้ดหรือ API ตรวจ README แล้วภาพรวมไม่เปลี่ยน; ค้นไฟล์ที่ติดตามใน Git แล้วไม่พบชื่อทั้งสองในเนื้อหาปัจจุบัน
- ตรวจการเชื่อมต่อ API: `.env` ใน workspace และใน APK x86_64 ที่สร้างล่าสุดระบุ HTTPS API ภายนอกทั้ง Android/Web/iOS; ค่าเริ่มต้นใน `AuthService` ตรงกัน และเรียก `/auth/me` โดยไม่ใส่ token ได้ HTTP 401 แสดงว่าเซิร์ฟเวอร์ตอบรับ แต่ยังไม่ยืนยันทุก route หรือบัญชีผู้ใช้จริง โค้ดรองรับ compile-time override; ใน `lib` ไม่พบ localhost แต่ repository ยังเก็บ Local Bridge และประวัติไว้ ไม่ได้หมายความว่าแอปใช้ Bridge นั้น

- 1 ธันวาคม 2026: เตรียมอัปเดต GitHub โดยไม่รวมไฟล์ต้นแบบ Blender ตามคำขอ ปัญหาที่พบคือเทสต์ History/Pay เทียบเดือนปฏิทินกับวันเริ่มรอบเงินเดือน ทำให้ล้มเมื่อขึ้นเดือนใหม่ → ปรับ stub ในเทสต์ให้แยกเดือนปฏิทินและรอบเงินเดือน 26–25 โดยไม่เปลี่ยนพฤติกรรมแอป ผลตรวจ `flutter test` ผ่าน 190 ข้อ ข้าม 1 ข้อ; analyze `lib` และเทสต์ที่แก้ไม่มี warning/error มี SDK deprecation info ตรวจ README และอัปเดตวันที่แล้ว

- ปรับ payload เช็กอินงาน: ก่อนหน้านี้ fallback ส่งชนิด ID ถูกแล้ว แต่ไม่ได้แนบรูปและพิกัดลง Work Session โดยตรง → ส่ง `selfieStorageKey`, พิกัดที่มี และ `startNow` ไปยัง `POST /work-sessions/check-in` พร้อมปฏิเสธประเภทงานที่ไม่รู้จักก่อนส่ง request; Scheduled Job ยังล็อกเพื่อรอ API รายงาน ไม่ได้ทดสอบเริ่มงานจริงบน production
- ตรวจ validation ของ route จริงด้วย UUID ที่ไม่ถูกต้อง: Backend ไม่ปฏิเสธฟิลด์รูป พิกัด และ `startNow` แต่ผลนี้ยังไม่ยืนยันการบันทึกจริง ผลทดสอบจำลองโหมดช่าง/attendance/check-in ผ่าน 65 ข้อก่อนปรับ lint และรันโหมดช่างซ้ำผ่าน 30 ข้อ; analyze ไม่มี warning/error มีเพียง SDK deprecation info; build Release ติดตั้ง x86_64 และเปิดบน emulator-5554 แล้ว ตรวจและอัปเดต README แล้ว

- เพิ่มเทสต์จำลองลำดับ Scheduled Job check-in → check-out → ยืนยันสถานะ → ส่งรายงาน โดยตรวจว่าการส่งกะใช้ `scheduledJobId` และเมื่อ API ตอบ 400 แอปแจ้งข้อผิดพลาด ไม่รายงานว่าส่งสำเร็จ ปัญหาที่พบคือเทสต์เดิมยังไม่ครอบคลุมผลปฏิเสธหลังเช็กเอาต์ ผลตรวจ `test/technician_attendance_test.dart` ผ่าน 29 ข้อ; analyze มีเฉพาะ SDK deprecation info; build Release ติดตั้งและเปิดบน emulator-5554 แล้ว ตรวจ README แล้วไม่มีผลต่อภาพรวม
- ข้อจำกัด: เทสต์นี้ใช้ MockClient ไม่ใช่ Test/Staging จริง; configuration ที่ตรวจพบมีเฉพาะ production จึงยังไม่ได้สร้าง Session หรือรายงานทดสอบจริง และยังคงล็อก Scheduled Job ไว้

- แก้ตัวเลขแจ้งงาน: เดิมนับเฉพาะงานที่เริ่มได้ จึงไม่นับ Scheduled Job ที่แสดงแบบดูอย่างเดียว → ให้นับงานเปิดที่มอบหมายแก่บัญชีปัจจุบัน รวมกะที่ดูอย่างเดียว โดยไม่ปลดล็อกการเช็กอิน ทดสอบแยกงานคนอื่นและงานปิดแล้ว; test โหมดช่างผ่าน 28 ข้อ, analyze ไม่มี error/warning (มี SDK deprecation info), build Release และติดตั้ง emulator-5554 สำเร็จ ตรวจภาพพบป้ายแดง 3 งาน
- ตรวจ production โดยส่งข้อมูลทดสอบที่มี UUID ไม่ถูกต้องไป `POST /technician-reports` ได้ `400` พร้อม `property scheduledJobId should not exist` จึงยืนยันได้ว่า route จริงยังไม่รับฟิลด์นี้ ไม่ได้สร้างรายงาน ทั้งนี้ GitHub Backend เป็นตัวอย่าง ไม่ยืนยันว่า source กับ production เป็น revision เดียวกัน

- งานรายงานกะ (กำลังเตรียม): แก้แอปให้เตรียมส่ง `scheduledJobId` แทน `workOrderId` เมื่อเป็น Scheduled Job ไปยัง `POST /work-sessions/check-in` และอ่าน Session กลับตามชนิดเป้าหมาย; รูปรายงานใช้ category `technician-report` และส่ง `photos` เป็น `{url: ...}` ตาม DTO แทนการส่ง string ปัญหาคือเดิม ID กะถูกส่งเป็น Work Order ทำให้ foreign key error แอปลอง route เช็กอินที่ไม่มี และรูปรายงานใช้หมวดลงเวลา/รูปแบบไม่ตรง Backend
- เตรียมร่าง `problem/backend_scheduled_job_report_draft.patch` จาก Backend revision `ec02378e3779cf42ae0ee4a87b97ee3f63edaa29` โดยใช้ route เดิม รองรับ Session ของกะพร้อมตรวจเจ้าของ สถานะ และรายงานซ้ำ; unit test เฉพาะร่าง Backend ผ่าน 3 ข้อ แต่ `tsc --noEmit` ทั้ง repository ไม่ผ่านจาก error ในโมดูลอื่น ยังไม่ได้ทดสอบกับฐานข้อมูลจริง ตรวจ authorization ของการเริ่มกะ (Backend ปัจจุบันยังไม่บังคับการมอบหมาย) หรือ deploy ร่างนี้ จึงยังไม่เปิดปุ่มเริ่ม Scheduled Job ในแอป
- ตรวจแอปหลังแก้รายงาน: ทดสอบโหมดช่างและ attendance service ผ่าน 56 ข้อ; analyze ไฟล์ที่เกี่ยวข้องไม่มี warning/error มี SDK deprecation info เท่านั้น; build Release split-per-ABI สำเร็จ ติดตั้ง x86_64 และเปิดบน emulator-5554 แล้ว รูปรายงานที่ส่งเป็น URL ต้องตรวจการเรียกไฟล์แบบ authenticated กับ Backend/เว็บจริง และการอัปโหลดหมวดรายงานไม่มี attendance idempotency key จึงต้องระวังไฟล์ค้างหากเครือข่ายขัดข้อง

- ปัญหา: แอปอ่านเฉพาะ Work Order จึงไม่แสดงกะหลายรายการที่ Backend สร้างใต้ใบงานเดียวกัน → อ่าน `GET /work-orders/scheduling` ร่วมกับ `GET /work-assignments` และแยกกะด้วย Scheduled Job ID; แสดงเฉพาะกะที่พบการมอบหมายตรงกับบัญชีปัจจุบัน ไม่ใช้ชื่อย่อหรือรหัสท้ายในการระบุเจ้าของ
- กะเหล่านี้ยังดูได้อย่างเดียว: Backend revision `ec02378e3779cf42ae0ee4a87b97ee3f63edaa29` บังคับ Session ให้มีเป้าหมายเดียว และการสร้างรายงานช่างยังต้องใช้ Session ที่ผูก Work Order จึงยังไม่เปิดให้เริ่มกะจน Backend รองรับรายงานจาก Scheduled Job
- เงินเดือน: ตรวจ API จริงของบัญชี admin และ m แล้ว `GET /compensation/current` ตอบ `current: null`; โค้ด Pay Estimate มีการอ่านและแสดงฐานเงินเดือนตาม route นี้อยู่แล้ว จึงยังไม่มีตัวเลขจริงให้แสดงสำหรับสองบัญชีที่ตรวจ ไม่ใช้ข้อมูลบัญชีอื่นหรือค่าจำลอง
- ภาพทดสอบรอบแรกพบว่าการ์ดกะยังแตะเพื่อเลือกเช็กอินได้ แม้หน้ารายละเอียดล็อกไว้ → เปลี่ยนการแตะการ์ดให้เปิดรายละเอียด พร้อมตรวจซ้ำก่อนเลือกและก่อนเริ่มงานที่หน้า Attendance
- ตรวจ README และเพิ่มคำอธิบายกะงาน ผลตรวจ: `flutter test` ทั้งชุดก่อนแก้ทางแตะผ่าน 184 ข้อ ข้าม 1 ข้อ; หลังแก้รันทดสอบโหมดช่างและเช็กอินผ่าน 32 ข้อ และ analyze ไฟล์ที่แก้ไม่มี warning/error มีเพียง SDK deprecation info. Build Release split-per-ABI สำเร็จ ติดตั้ง x86_64 และสั่งเปิดแอปบน emulator-5554 สำเร็จ

## ก่อนหน้า — ปรับ Pay และ Leave ตาม Backend (30 พฤศจิกายน 2026)

ตรวจ source ของ `ems-backend` revision `ec02378e3779cf42ae0ee4a87b97ee3f63edaa29` แล้วปรับ `PayrollService` ไปใช้ `GET /compensation/current?employeeId=<user.id จาก GET /auth/me>` และอ่าน wrapper `{current: ...}` ตามจริง ตรวจ `employeeId` ใน response ก่อนใช้ และแสดง `baseSalary` เป็นรายเดือนเฉพาะ `compensationType=salary` + `paymentFrequency=monthly`; hourly compensation ใช้เป็นเรทต่อชั่วโมง ส่วนชนิด/ความถี่อื่นไม่ถูกแสดงเป็นเงินเดือนรายเดือน ปัญหาที่พบคือ route/รูปแบบที่บันทึกไว้เดิมยังเป็น `/compensation` และ parser อาจเอายอดรายสัปดาห์ไปแสดงเป็นรายเดือน → เปลี่ยนเป็น route ปัจจุบันและยึด type/frequency ของ Backend

ถอดคำขอข้อมูลสรุปและสลิปเดิม รวมถึง E-Payslip PDF ที่คำนวณในเครื่องออกจากหน้า Pay พร้อมลบ `payslip_pdf_builder.dart`; biometric copy เหลือ Pay Estimate เท่านั้น ปัญหาคือ endpoints เดิมไม่รองรับใน API ที่ตรวจ และ PDF เดิมเป็นการประมาณการ ไม่ใช่สลิปทางการ → นำคำขอและ UI ทั้งหมดออก

ปรับ Leave ให้ตรง DTO จริง: `/leave?employeeId=...`, `POST /leave` พร้อม `employeeId`/`createdBy`, และ reviewer payload ใช้ `reviewedBy` ที่จำเป็นกับ `reviewNote`; แสดงประเภทตาม enum Backend ไม่เรียก `/leave/my-balances` หรือ `/leave/types` และไม่คำนวณยอดคงเหลือจากประวัติ ปัญหาที่พบคือ endpoint balance/types ไม่มี และชื่อ reviewer note เดิมไม่ตรง DTO → ใช้ route/field ที่มีจริงและระบุยอดส่วนบุคคลว่ายังไม่พร้อม

### ข้อจำกัดที่ยังค้าง

- ผล Production ที่บันทึกไว้ก่อนหน้านี้ของ `GET /compensation/current` เป็น `{current:null}` จึงยังไม่มีเงินเดือนจริงให้แสดงในบัญชีที่ตรวจ ต้องมี compensation row และ permission `payroll.read`; source route ยังไม่ตรวจ ownership ของ `employeeId` ฝั่ง server เป็นประเด็นที่ Backend ต้องแก้
- `GET /leave/balances` คืนข้อมูลรวมโดยไม่รับ employee ID และไม่มี `remaining`; source ไม่มี route ยกเลิกคำขอ การแสดงยอดวันลาหรือยกเลิกคำขอที่ส่งแล้วจึงยังทำไม่ได้
- ไม่มีการแก้ Backend หรือฐานข้อมูลในงานนี้; ตัวอย่างเงินเดือนจาก DB local ไม่ถูกนำมาใช้ในแอป

ตรวจ README และอัปเดต `DESIGN.md`, `PROJECT_STRUCTURE.md`, `AGENTS.md` รวมทั้งรายงานวิเคราะห์ Backend สองไฟล์ให้ตรงกับ code/DTO ปัจจุบัน

ผลตรวจรอบนี้: `flutter analyze --no-fatal-infos lib/ test/` ผ่าน ไม่มี warning/error (เหลือ SDK deprecation `info` 66 รายการ); `flutter test --no-pub` ผ่าน 182 tests และ skip 1 ข้อ เพิ่ม `leave_service_test.dart` ตรวจ route/query และ DTO ของผู้ขอ/ผู้อนุมัติ ปรับ fixture เงินเดือนเดิมที่ยังเรียก `/compensation` ให้ใช้ response ปัจจุบันจาก `/compensation/current` แล้ว tests ผ่านครบ

Build Release แบบ split-per-ABI สำเร็จทั้ง armeabi-v7a, arm64-v8a และ x86_64; ติดตั้ง `app-x86_64-release.apk` ลง `emulator-5554` และเปิดแอป ตรวจภาพหน้า Pay Estimate หลังติดตั้งพบ `BASE SALARY / MONTH — NOT SET` และ fallback `THB 300.00 / 8H` ตรงกับข้อมูล API ที่ตรวจไว้ก่อนหน้าว่า `current: null` เก็บภาพที่ `.oil-ui/screenshots/pay_backend_contract_after.png` Build แสดงคำเตือน native ELF เรื่อง DWARF symbols แต่จบสำเร็จ

---

## ต้นแบบ Blender สำหรับพิจารณา

### 30 พฤศจิกายน 2026 — ใช้เงินเดือนจาก API ปัจจุบันเท่านั้น

ปรับ `PayrollService` ให้ยืนยันผู้ใช้ปัจจุบันผ่าน `GET /auth/me` ก่อนอ่าน `GET /compensation/current?employeeId=<user.id>` และตรวจ `employeeId` ใน `current` response; ไม่จับคู่ด้วยชื่อ ปรับ `EarningsTrialTab` ให้ใช้ผล API ล่าสุดและล้างยอดเดิมเมื่อ API ว่าง/ผิดพลาด จึงไม่ใช้ salary จาก cache หรือค้างยอดของบัญชีก่อนหน้า ปัญหาที่พบคือ route `/compensation` ที่บันทึกในรอบแรกไม่ตรงรูปแบบ route ปัจจุบัน และ fixture เก่าพึ่ง cache → เปลี่ยนเป็น `/compensation/current` พร้อม mock ที่ส่งยอดผ่าน wrapper `current` ปรับหัวเอกสาร `sql/PAYROLL_API_SPEC.md` ให้ระบุว่าเป็นข้อเสนอ ไม่ใช่ Production contract

การตรวจ Production ที่บันทึกไว้ก่อนหน้านี้พบว่า `/compensation` คืน array ว่างสำหรับบัญชีที่ตรวจ และ `/compensation/current` คืน `current: null`; จึงยังไม่มีค่าจริงให้แสดงจนกว่า route จะส่ง salary มา หน้าแสดง `Not set` ในกรณีนี้ ส่วน fallback 300 บาท/8 ชั่วโมงใช้กับค่าประมาณการเท่านั้น ไม่ใช่ฐานเงินจริง ทดสอบเพิ่มให้ cached salary คนละยอดกับ API และกรณี API ว่าง; ชุดที่เกี่ยวข้องผ่าน 15 ข้อ และชุดเต็มผ่าน 178 ข้อ ข้าม 1 ข้อ Analyzer ไม่มี warning/error มี SDK deprecation info 1 รายการ ตรวจ README และอัปเดตคำอธิบายกับ PROJECT_STRUCTURE แล้ว

Release build แบบ split per ABI สำเร็จทั้ง 3 สถาปัตยกรรม และติดตั้ง `app-x86_64-release.apk` ลง `emulator-5554` สำเร็จ เปิดหน้า Pay Estimate ตรวจแล้วเห็น `BASE SALARY / MONTH — NOT SET` ตามผล API ที่ไม่มีรายการ เก็บภาพไว้ที่ `.oil-ui/screenshots/base_salary_pay_after.png` ระหว่าง build มีคำเตือน ELF native library เรื่อง DWARF symbols ที่ไม่ได้ obfuscate แต่ build จบด้วย exit code 0

### 30 พฤศจิกายน 2026 — แสดงฐานเงินเดือนจาก Backend และถอดรายการสลิปเดิม (บันทึกการเชื่อมครั้งแรก)

ปรับการอ่านข้อมูลเงินเดือนให้รองรับชื่อฟิลด์ของ Backend (`baseSalary`, `base_salary`, `salary`) จาก `GET /compensation` และแสดงฐานเงินเดือนรายเดือนบนหน้า Pay Estimate โดยตรง ส่วนรายการสลิปและสรุปเงินเดือนเดิมที่ Backend ตอบ `400` ถูกถอดทั้งคำขอ รุ่นข้อมูล และส่วนแสดงผล; E-Payslip PDF ที่คำนวณในแอปยังคงอยู่ ปัญหาที่พบคือเส้นทางสลิปและสรุปใช้งานไม่ได้และทำให้หน้าเรียก API ที่ไม่รองรับ จึงตัดเส้นเหล่านั้นออกและใช้ `/compensation` สำหรับฐานเงินเดือนเท่านั้น

ผลตรวจ Production ที่บันทึกไว้ก่อนหน้านี้พบว่า `GET /compensation` คืน array ว่างสำหรับบัญชีที่ตรวจ จึงยังไม่มีเงินเดือนจริงให้แสดงจนกว่า Backend จะส่งข้อมูล; หน้าแสดง `Not set` และใช้ fallback เดิมโดยไม่ยืมข้อมูลจากฐาน local หรือบัญชีอื่น ตรวจ README และอัปเดตเอกสารที่เกี่ยวข้องแล้ว `flutter analyze` สองไฟล์ผ่านโดยไม่มี warning/error (เหลือ SDK deprecation `info` 1 รายการ), Build Release split-per-ABI สำเร็จและติดตั้ง APK x86_64 ลง `emulator-5554`; จับภาพหน้าจอ Pay Estimate หลัง build แล้ว รอบนี้ไม่ได้รัน tests

### 30 พฤศจิกายน 2026 — เชื่อมข้อมูลการจ้างงานหลังบัตร Pay

ตรวจฐาน PostgreSQL `cirrus_02` บนเครื่องพบฐานเงินเดือน แผนก ประเภทการจ้างงาน และวันเริ่มงานของรหัส 260831 และ 2609261 แต่ยังไม่ยืนยันว่าเป็นฐานเดียวกับ production จึงไม่คัดลอกยอดเงินเดือนมาใส่แอป ตรวจ API จริงพบว่า `GET /team-members/:userId` ส่งประเภทการจ้างงานและวันเริ่มงานของทั้งสองบัญชี พร้อมแผนกของ M ส่วนแผนก Admin ว่าง และ response ไม่ส่งฐานเงินเดือน

ปรับ PayrollService ให้ดึงรายละเอียดเฉพาะ user ID ที่เข้าสู่ระบบและตรวจ ID ใน response ก่อนแสดง แก้หน้าบัตรให้ใช้ข้อมูลที่มีและไม่ล้างด้วยฟิลด์โปรไฟล์ว่าง ปรับเวลา UTC วันเริ่มงานให้ตรงวันประเทศไทย เพิ่มเทสต์ข้อมูลบัญชีตนเอง/ID ไม่ตรงและการแสดงวัน ผล analyzer ไม่มี error/warning (มี SDK deprecation info), tests เฉพาะ 12 ข้อและทั้งแอป 177 ข้อผ่าน ข้าม 1 ข้อในชุดเต็ม ตรวจ README และอัปเดตคำอธิบายแล้ว อัปเดตไฟล์ `problem/pay_card_backend_diagnostic_2026-11-30.txt` พร้อมผลตรวจฐาน local ส่วนเงินจริงยังรอ API production ส่งค่า

Build Release split per ABI สำเร็จ ติดตั้ง x86_64 และเปิดแอปใหม่บน `emulator-5554` ตรวจหลังบัตรบัญชี Admin พบ `FULL-TIME` และ `06 OCT 2026` ส่วนเงินเดือนกับแผนกยังไม่แสดงตาม response ที่ตรวจ เก็บภาพ `.oil-ui/screenshots/pay_card_employment_after.png` บัญชี M ตรวจข้อมูลจาก API และ widget tests แต่ยังไม่ได้ตรวจภาพหลังบัตรของ M บน emulator

### 30 พฤศจิกายน 2026 — ป้องกันฐานเงินเดือนถูกล้างหลังโหลดข้อมูลโปรไฟล์

จัดทำ `problem/pay_card_backend_diagnostic_2026-11-30.txt` ภาษาอังกฤษสำหรับทีม Backend ครอบคลุมฐานเงินเดือนและข้อมูลหลังบัตรทั้งสี่ช่อง ปัญหาคือ production responses ที่ตรวจไม่ส่ง salary และยังไม่ยืนยันแหล่งข้อมูลจริง จึงบันทึก endpoint, ผลตรวจ, ความต่าง user ID/employee ID และข้อมูลที่ต้องขอยืนยัน แยกฐาน local จาก production ตรวจไฟล์แล้วไม่พบรหัสผ่าน/token และตรวจ README แล้วภาพรวมไม่เปลี่ยน รอบเอกสารนี้ไม่ได้รัน tests เพิ่ม

แก้ `earnings_trial_tab.dart` ให้คงฐานเงินเดือนที่โหลดได้จาก Payroll เมื่อ response โปรไฟล์ไม่มีฟิลด์ `salary` เดิมการโหลดโปรไฟล์ที่กลับมาทีหลังอาจล้างฐานเงินเดือนเป็น null แม้ Payroll โหลดสำเร็จ เพิ่ม widget test จำลองลำดับดังกล่าว ผ่านชุดทดสอบทั้งหมด 176 ข้อ ข้าม 1 ข้อ และ analyzer พบเฉพาะ SDK deprecation info ไม่มี error/warning

ตรวจ API production ด้วย Admin และ M แล้ว `/compensation` ส่ง array ว่าง และ `/compensation/current?employeeId=...` ส่ง `current: null` ทั้งเมื่อทดสอบ user ID และ employee ID ที่พบในฐาน local ส่วน `/auth/me` และรายละเอียดผู้ใช้ที่ตรวจไม่มีฟิลด์ salary จึงยังแสดงฐานเงินจริงบน production ไม่ได้ ต้องยืนยันแหล่งและ response กับทีม Backend ฐาน `cirrus_02` บนเครื่องมีค่า `core.employees.salary` แต่ยังไม่ได้ยืนยันว่าเป็นฐานเดียวกับ production ตรวจ README แล้วภาพรวมไม่เปลี่ยน

Build Release แบบ split per ABI สำเร็จ ติดตั้ง x86_64 ลง emulator-5554 แล้วปิดและเปิดแอปใหม่ ยังไม่ได้ยืนยันการแสดงเงินเดือนจริงจาก production เพราะ response ที่ตรวจยังไม่มีค่า

### 30 พฤศจิกายน 2026 — หยุดคำขอ payroll summary ที่ Backend ปฏิเสธ

ปรับหน้า Pay Estimate ไม่ให้เรียกเส้นทางสรุปเงินเดือนเดิมระหว่างโหลดข้อมูล เพราะ Backend นำชื่อเส้นทางไปค้นเป็น UUID และตอบ 400 โดยยังคงการประมาณค่าแรงเดิม ในเวลาที่บันทึกยังต้องตรวจเส้นทางสลิปเดิม; ส่วนสลิปและ PDF ถูกถอดภายหลังตามผลตรวจ Backend ในรายการล่าสุด ตรวจ README แล้วภาพรวมและวิธีรันไม่เปลี่ยน

Analyzer ไฟล์หน้าจอผ่านโดยไม่มี error/warning (มี SDK deprecation info) และ `flutter test` ผ่าน 175 ข้อ ข้าม 1 ข้อ

Build Release split per ABI สำเร็จ ติดตั้ง x86_64 ลง `emulator-5554` และสั่งปิดเปิดแอปใหม่แล้ว ยังไม่ได้ยืนยันข้อมูล payroll จริงผ่านบัญชีพนักงาน

### 30 พฤศจิกายน 2026 — ตรวจและแก้การบันทึก token สำหรับสลับบัญชี

ปรับ `AuthService._recordRecentAccount` ให้อ่านและล้างบัญชีที่หมดอายุก่อนบันทึก token ใหม่ ปัญหาเดิมคือการอ่านบัญชีเก่าหลังเขียน token อาจลบ token ใหม่เมื่อรายการเดิมไม่ใช้งานเกิน 5 วัน โดยเฉพาะเมื่อใช้ secure storage ตรวจ analyzer ไฟล์ที่แก้ผ่าน 0 error/warning และชุดทดสอบทั้งหมดผ่าน 175 ข้อ ข้าม 1 ข้อ ชุด Auth ผ่าน 20 ข้อ การตรวจนี้ยังไม่ครอบคลุม secure storage บน Android จริงโดยตรง

ตรวจ token ที่ API ออกจริงพบอายุ 24 ชั่วโมง และ response เข้าสู่ระบบไม่มี refresh token แอปยังตรวจ token กับ Backend ก่อนสลับ จึงรับประกันสลับโดยไม่ใส่รหัสครบ 5 วันไม่ได้เมื่อ token หมดอายุ ต้องให้ Backend รองรับ session ที่มีอายุเหมาะสมหรือกลไก refresh ที่ปลอดภัยก่อน ตรวจ README และปรับวันที่ล่าสุดแล้ว

Build Release split per ABI สำเร็จ ติดตั้ง x86_64 ลง `emulator-5554` แล้วสั่งปิดและเปิดแอปใหม่ ยังไม่ได้ทดสอบการสลับบัญชีครบ 5 วันบนอุปกรณ์จริง

### 30 พฤศจิกายน 2026 — ตรวจสิทธิ์บัญชีช่างพิกุล

จัดทำ `problem/backend_diagnostic_2026-11-30.txt` สำหรับทีม Backend สรุปสิทธิ์บัญชีช่าง, คำขอแก้ Role ที่ตอบ 500, ผลตรวจเส้นใบลาและเงินเดือน พร้อมระบุข้อมูลที่ยังต้องยืนยัน โดยไม่ใส่รหัสผ่านหรือ token ตรวจ README แล้วภาพรวมและวิธีรันไม่เปลี่ยน

ปรับบันทึก Backend เป็นภาษาอังกฤษและขยายรายละเอียด Attendance, History, Payroll และ Leave แยกผล API ที่ตรวจจริงจากอาการในภาพและประเด็นที่ยังต้องยืนยัน ปัญหาเดิมคือรายละเอียด request และขอบเขตหลักฐานไม่เพียงพอสำหรับไล่ตรวจ จึงเพิ่ม endpoint, payload ตัวอย่าง, HTTP status และขั้นตอนตรวจซ้ำ ตรวจเนื้อหาและค้นหารหัสผ่าน/token ในไฟล์แล้ว ไม่ได้แก้โค้ดแอปหรือรัน tests เพิ่ม

ตรวจ API จริงพบว่าบัญชีพิกุลมี Role Technician เพียงรายการเดียว โดย Role นี้ไม่มี permissions และ Backend ระบุให้ใช้ร่วมกับ Staff ซึ่งมี `work_orders.read` และ `attendance.read` ที่เกี่ยวข้องกับอาการโหลดงานและประวัติไม่ได้ ตรวจรายการ Role ก่อนเปลี่ยนและส่งคำขอเพิ่ม Staff โดยคง Role เดิม แต่ Backend ตอบ `500 Internal server error` ตรวจซ้ำพบว่าบัญชียังมีเฉพาะ Technician จึงยังไม่ได้แก้สิทธิ์สำเร็จ ต้องให้ผู้ดูแล Backend ตรวจข้อผิดพลาดของ `PUT /user-access/users/:id/roles` และยืนยันการเข้าถึงหลังแก้ ไม่ได้แก้โค้ดแอป ตรวจ README แล้วภาพรวมและวิธีรันไม่เปลี่ยน

Build Release แบบ split per ABI สำเร็จ ติดตั้ง `app-x86_64-release.apk` และสั่งเปิดแอปบน `emulator-5554` แล้ว รอบนี้ไม่ได้รัน analyzer หรือ tests เพราะไม่มีการแก้โค้ดแอป และยังยืนยันการเข้าถึงด้วยบัญชีช่างไม่ได้เนื่องจากการเพิ่ม Role ไม่สำเร็จ

### 30 พฤศจิกายน 2026 — จัดลำดับ Job Code (`operations.work_orders.number`) และเชื่อม API ข้อ 1–2

- **สิ่งที่ทำ/สิ่งที่เปลี่ยน:**
  - `lib/services/technician_service.dart`: ปรับให้ `operations.work_orders.number` (`number`) มีความสำคัญเหนือ `work_assignments.job_code` และเพิ่ม `'number'` ใน fallback ของ nested `workOrder`; เพิ่มเส้น `/work-sessions/active`, `PATCH /work-sessions/break`, `/work-sessions/my-sessions`, `/technician-reports/my-reports` พร้อม fallback
  - `lib/services/attendance_service.dart`: เพิ่ม `AttendanceWindowConfig`, `fetchAttendanceWindows()` และ `fetchTodayAttendance()`
  - `lib/services/leave_service.dart` + `lib/screens/leave_trial_tab.dart`: เพิ่ม `LeaveBalanceItem`, `fetchMyBalances()`, `fetchLeaveTypes()`, การ์ดแสดงสิทธิวันลาคงเหลือ และคำเตือนใน Leave Smart Guard เมื่อขอลาเกินโควตา
  - `lib/services/payroll_service.dart` + `lib/screens/earnings_trial_tab.dart`: เพิ่ม `OfficialPayslipRecord`, `PayrollSummaryRecord`, `fetchMyPayslips()`, `fetchMySummary()` และส่วนแสดงสลิปเงินเดือนจริงจาก ERP พร้อม bottom sheet แสดงรายละเอียด
- **ปัญหาที่พบและวิธีแก้ไข:**
  - พบ error `_timeout` ไม่ได้ประกาศใน `payroll_service.dart` และ `@override` วางผิดตำแหน่งใน `earnings_trial_tab.dart` → เปลี่ยนเป็น `const Duration(seconds: 15)` และย้าย `@override` ไว้หน้า `Widget build(BuildContext context)`
  - ทดสอบยิงจริงด้วย Admin Token บน `api.cirrusmarine.site` พบว่า `/work-orders` ส่ง `number` (`WO-000019`) จริง, `/work-sessions/active` ต้องการ `?teamMemberId=` และบางเส้นย่อยตอบ `400 Invalid id format` เพราะติด NestJS `/:id` (แอปมี `catchError` + fallback จึงไม่กระทบการทำงาน)
- **ผลตรวจ:** `flutter analyze` ทั้ง 6 ไฟล์ผ่าน (0 error/warning, เหลือเฉพาะ info deprecation จาก SDK), `flutter test test/widget_test.dart test/work_trial_screen_test.dart test/payroll_management_test.dart` ผ่านครบ 11 ข้อ, บิ้วต์ Release APK (`--split-per-abi --obfuscate`) และติดตั้งลง `emulator-5554` สำเร็จ; ตรวจ `README.md` แล้วภาพรวมและวิธีรันยังเหมือนเดิม

### 28 พฤศจิกายน 2026 — Cirrus Sonar พร้อมโลโก้แอปและโลโก้บริษัท

ปรับฉาก `Cirrus Sonar.blend` เดิมผ่าน Blender MCP ให้ตัว C ของแอปอยู่กลางหน้าปัด และเพิ่มป้าย `cirrus GROUP` ใต้หน้าปัด ถอดรูปตัวอักษรทั้งสองบรรทัดจากภาพบริษัทเป็นชิ้นงานที่แก้ไขได้ พร้อมฝังภาพอ้างอิงไว้ในไฟล์ กล้องเคลื่อนรอบตัวเรือนขณะลำแสงกวาดผ่านจุดรับสัญญาณสามจุด และวงคลื่นขยายออกไปบนเส้นความลึกของแผนที่

ภาพทดสอบรอบแรกมีแสงสะท้อนทับตัวอักษรบนป้าย จึงลดความเงาของเคลือบและปรับไฟข้าง ส่วนจังหวะกวาดที่เคยเร่งและชะลอระหว่างคีย์เฟรมเปลี่ยนเป็นความเร็วคงที่ให้ตรงกับจังหวะรับสัญญาณ เปิดไฟล์ที่บันทึกแล้วใน Blender 5.1.2 และตรวจทั้งสามจุดที่เฟรม 22, 46 และ 81 ตรวจกรอบกล้องครบ 96 เฟรมแล้ว ทั้งสองโลโก้อยู่ในภาพตลอดช็อต

ส่งภาพนิ่ง `preview.png` ขนาด 1080 × 1296 และคลิป `sonar-loop.mp4` ขนาด 900 × 1080 ตรวจคลิป H.264 ครบ 96 เฟรมที่ 24 fps ความยาว 4 วินาที โดยถอดรหัสตัวอย่าง 5 เฟรมเทียบกับภาพเรนเดอร์และตรวจรอยต่อของลูป ชุดทดสอบ Flutter ผ่าน 175 ข้อ ข้าม 1 ข้อ ตรวจ README แล้ว วิธีรันแอปยังเหมือนเดิม งานนี้เก็บใน `prototypes/sonar/` และรอการตัดสินใจก่อนนำไปใช้กับหน้า Splash

### 28 พฤศจิกายน 2026 — ต้นแบบ Cirrus Sonar สำหรับพิจารณา

สร้างโมเดลหน้าปัดจากเส้นโลโก้ Cirrus ใน `prototypes/sonar/` พร้อมภาพเรนเดอร์ เปิดไฟล์ `.blend` กลับมาตรวจชิ้นโลโก้และกล้องสำเร็จ ต้นแบบยังอยู่นอก Flutter assets และรอการตัดสินใจก่อนนำไปใช้ ตรวจ README แล้ว วิธีรันแอปยังเหมือนเดิม งานนี้ตรวจด้วย Blender โดยตรง ไม่ได้รัน Flutter tests

Blender 4.3.2 ที่ใช้สร้างโมเดลต่ำกว่ารุ่นขั้นต่ำของ add-on MCP ทางการ จึงติดตั้ง Blender 5.1.2 แยกในโฟลเดอร์ผู้ใช้สำหรับเชื่อมต่อฉากต้นแบบ

## สภาพแวดล้อมปัจจุบัน

| รายการ | ค่า |
|---|---|
| Flutter | 3.50.0 / Dart 3.14.0 ที่ `C:\Users\yossa\OneDrive\เอกสาร\CostCal\.tools\flutter` |
| คำสั่ง flutter | `F:\bin\flutter.bat` (alias จาก `subst F: "C:\..\.tools\flutter"`) |
| Emulator | Pixel 10 Pro XL API 35, `emulator-5554`, 1344×2992px |
| ADB | `"$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"` |
| Package | `com.cirrusgroup.ems` / `.MainActivity` |
| Backend | `https://api.cirrusmarine.site/api/v1/ems` (Android / Web / iOS ผ่าน HTTPS โดยตรง) |
| APK ล่าสุด | `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` (22.5 MB) / `app-armeabi-v7a-release.apk` (20.8 MB) / `app-x86_64-release.apk` (24.0 MB) |
| Screenshots | `.oil-ui/screenshots/*.png` |

---

## ทำแล้ว

- [x] ตรวจและบันทึกภาพรวม Flutter app กับการเชื่อมต่อ EMS Backend ภายนอก
- [x] ตั้ง API สำหรับ Android, Web และ iOS ไปที่ `192.168.1.13:3000/api/v1/ems`
- [x] เตรียม Flutter และเปิด Android Emulator รุ่น Pixel 10 Pro XL API 35
- [x] ระบบเดิมมี login/session, ลงเวลาพร้อมรูปและพิกัด, retry รายการค้าง, pending checkout, history และ profile
- [x] เพิ่ม Pay & Leave แบบทดลองฝั่งแอป โดยไม่เพิ่ม API เขียนข้อมูลค่าแรงหรือใบลา
- [x] ปรับหน้าประมาณการเป็นค่าแรงทดลองคงที่ 300 บาทต่อ 8 ชั่วโมง อ่านสแกนจาก API เดิมอัตโนมัติ และคิดตามนาทีที่มีคู่สแกนครบก่อน 17:00
- [x] แสดงเวลา bonus หลัง 17:00 แยกจากยอดเงิน ยังไม่คิดมูลค่าโบนัส
- [x] ตรวจรูปแบบเวลา ชั่วโมง 00–23 นาที/วินาที 00–59 ไม่รับ `08:70`
- [x] ใบลาเป็นแบบร่างในเครื่อง แยกตามผู้ใช้ มีประเภทลา ช่วงวันที่แบบเต็มวัน เหตุผล และยกเลิกได้; เลือกวันเดียวเพื่อลา 1 วัน
- [x] เปิดดูตัวอย่างและดาวน์โหลดหรือแชร์ PDF จากใบลาที่บันทึกในเครื่องได้ รวมใบที่ยกเลิก โดยระบุสถานะใน PDF และรองรับข้อความภาษาไทย
- [x] PDF Preview มีปุ่มแยก: **Download PDF** (บันทึกลง Downloads folder โดยตรง ผ่าน MediaStore API บน Android ≥29) และ **Share PDF** (เปิด share sheet ของระบบ)
- [x] UI ภาษาอังกฤษ และปรับด้วย Oil UI: ธีม navy/teal, หน้า Attendance/Login, navigation, ฟอร์มและข้อความสถานะ ดู [DESIGN.md](DESIGN.md)
- [x] Settings screen เปิดใช้งานจริงจากหน้า Profile: แบ่งสัดส่วนเป็นเมนูการตั้งค่า (PREFERENCES, SYSTEM, ABOUT) แล้วเจาะลึกเข้าไปยังหน้ารายละเอียดย่อย `ThemeSettingsScreen` เลือกระหว่าง 3 ธีม (Default Cirrus, Pure White, Obsidian Black) พร้อมระบบ persist ลง SharedPreferences สลับสีทั้งแอปแบบ real-time
- [x] แก้หน้าเนื้อหาแท็บค้างสีเก่าเมื่อเปลี่ยนเป็น Obsidian Black: แต่ละแท็บรับ theme notifier แล้ว rebuild ด้วย key คงที่ จึงอัปเดตสีทันทีโดยรักษา State ของหน้าไว้
- [x] แสดง `CHANGING THEME` พร้อม progress indicator ใน AppBar ประมาณ 220ms ก่อนเปลี่ยน palette และแสดง `THEME UPDATED` พร้อมไอคอน check 2 วินาทีหลังบันทึกค่าลงเครื่อง โดยไม่ใช้ full-screen loader
- [x] แก้ไขปัญหา UI ธีม:
  1. แก้แถบมืด/ดำแปลกปลอมเหนือ Bottom Nav ในธีม Obsidian Black ด้วยการเปิด `extendBody: true` บน Scaffold และปรับ `bottomNavShadow` palette token แยกเฉพาะแต่ละธีม
  2. แก้ปัญหา Bottom Nav ไม่อัปเดตสีทันทีตอนเปลี่ยนธีม โดยครอบด้วย `ValueListenableBuilder<AppThemeMode>` เพื่อให้เปลี่ยนสีทันทีโดยไม่ต้องรอเลื่อนหน้าจอ
  3. ปรับปรุง Role Badge ในธีมดำให้มองเห็นชัดเจนด้วย `roleBadgeBackground`, `roleBadgeForeground`, `roleBadgeIcon` tokens
  4. ปรับลำดับหน้า Settings ให้เป็นเมนูหลักก่อนเข้าไปยังหน้าเลือกธีม (Settings -> App Theme)
- [x] จัดเอกสารหลักสองไฟล์และกติกาให้อัปเดตหลังเปลี่ยนแปลง
- [x] Bottom Navigation micro-interaction: bubble ยุบ/เด้ง/no-duplicate icon ตาม Dribbble Concept
- [x] ปรับ UI/UX ทันสมัยหน้า History, Profile, Pay estimate, Local leave — card-based, pill selectors, icon badges, section labels (ดูรายละเอียดในประวัติการเปลี่ยนแปลง)

- [x] เพิ่มระบบสลับภาษาแสดงผล **ไทย / อังกฤษ** ใน Settings (`Settings > Language`) พร้อมฟอนต์ **IBM Plex Sans Thai** (4 น้ำหนัก: Regular, Medium, SemiBold, Bold) บันทึกค่าลง `SharedPreferences` (`ems.language`) และอัปเดตทุกแท็บแบบ real-time โดยไม่กระทบ API, auth, ข้อมูลในเครื่อง หรือสูตรคำนวณใดๆ
- [x] ปรับประสิทธิภาพการเรนเดอร์ 60 FPS (`RepaintBoundary` บน `AmbientPanel`, `LiveClock`, `AppBottomNav`, `PayWalletCard`, เปลี่ยน `FadeSlideEntry` เป็น `FadeTransition`, เปลี่ยน `HistoryScreen` เป็น `CustomScrollView` + `SliverList.builder` + precompute รายวัน) พร้อม Pull-to-Refresh, Shimmer Skeleton และ Haptic Feedback
- [x] ยกระดับหน้า `SplashScreen` เป็น **Animated Welcome Splash ธีม Cirrus (1.25 วิ)** และเพิ่มจังหวะปุ่มหมุน `700ms` + เฟด `260ms` ตอนเข้าสู่ระบบ/ออกจากระบบ
- [x] ปรับสูตรประมาณการค่าแรงเป็น **`ฐานเงินเดือน ÷ 30 วัน ÷ 8 ชม.`** (fallback `300 บาท / 8 ชม.` เมื่อ `salary` เป็น null) และสร้างหน้าเสริม **Pay Simulator (`PayCalculatorScreen`)** สำหรับจำลองเงินเดือน/วันฐาน/ชั่วโมงทำงานฝั่งเครื่องโดยไม่ยุ่ง Backend
- [x] เพิ่มระบบ **จัดการค่าแรงรายชั่วโมงและรายการหัก (`PayrollManagementScreen`)** เชื่อมต่อ PostgreSQL `cirrus_02` ผ่าน Local EMS Bridge (`.tools/ems_local_server.js`) รองรับการตั้งค่าเรทต่อชั่วโมงตรง (`hr.compensation`) หรือฐานเงินเดือน (`core.employees.salary`) และเพิ่ม/แก้ไข/เปิด-ปิด/ลบรายการหักมาตรฐาน 3 ตัว (**ค่าที่พัก**, **ค่าประกันสังคม % พร้อมเพดาน**, **ค่าประกันงาน**) และรายการกำหนดเอง (`hr.payroll_components`, `hr.employee_payroll_items`) จำกัดสิทธิ์เฉพาะ **HR (`HR Officer`), `Admin`, `Accountant`, `Owner`** (และ permission `payroll.create/update/delete`) พร้อมแสดงการ์ด **รายการหักและยอดสุทธิโดยประมาณ** ในหน้า `EarningsTrialTab` โดยไม่กระทบหน้า `PayCalculatorScreen`
- [x] เพิ่มระบบ **แบบฟอร์ม PDF ใบลา 2 ภาษา (`LeavePdfLanguage.th / en`)** ใน `lib/services/leave_pdf_builder.dart` และปุ่มสลับ **`แบบฟอร์มไทย (TH)` / `English Form (EN)`** ในหน้า PDF Preview (`lib/screens/leave_trial_tab.dart`) โดยแบบฟอร์มไทยจัดโครงเอกสารทางการ (`แบบฟอร์มใบลา`, เขียนที่/วันที่ พ.ศ., เรื่อง, เติมอัตโนมัติ **`เรียน หัวหน้าฝ่ายทรัพยากรบุคคล`**, ข้าพเจ้า/ตำแหน่ง/แผนก, ช่องติ๊กประเภทลา + เนื่องจาก, ตั้งแต่วันที่–ถึงวันที่–รวมเวลา, ขอแสดงความนับถือ/ลงชื่อ, ความคิดเห็นผู้บังคับบัญชา + ลงชื่อ/วันที่) และแบบอังกฤษเติม `To (Approver): HR Manager` พร้อมแยกชื่อไฟล์ดาวน์โหลด/แชร์ `-th.pdf` / `-en.pdf`
- [x] เพิ่ม **โหมดช่าง (`Technician` & `Admin`)** เชื่อมต่อ PostgreSQL `cirrus_02` โดยไม่แก้ schema (`operations.work_orders`, `operations.scheduled_jobs`, `hr.work_assignments`, `hr.work_sessions`, `operations.technician_reports`):
  - เลือก Job Code จากหน้า `TechnicianJobsScreen` (ปักหมุดงานตัวเองบนสุด + red badge แจ้งเตือนงานค้าง)
  - ปรับ flow เป็น **Check-In → Break พัก (พร้อมตัวเลือก "จะจบงานเลยไหม?" / กลับมาทำงานต่อ) → Check-Out** โดยคงเงื่อนไข OT/Bonus หลัง 17:00 เดิม
  - บังคับเขียน **รายงานการทำงาน (`TechnicianReportScreen`)** หลังจบงาน พร้อม **แนบรูปภาพการทำงานสูงสุด 4 รูป** (ถ่ายผ่าน `AttendanceCameraScreen` อัปโหลดผ่าน `AttendanceService.uploadAttendancePhoto` และเก็บใน `operations.technician_reports.photos` jsonb) และช่องกรอก **ปัญหาที่พบระหว่างทำงาน (`findings`)**
  - ดูย้อนหลังได้ที่ `Settings > Job & Report History` (`TechnicianHistoryScreen`) แสดงจำนวนรูปและกรอบไฮไลต์ปัญหาที่พบ พร้อมสร้าง Flowchart สรุประบบที่ `docs/attendance_flow_preview.html`

---

- [ ] **ดึงอัตราค่าแรงจริงจาก Backend** แทนอัตราทดลองในแอป — ต้องรู้ endpoint และ schema ก่อน
- [ ] **นโยบายเงินเดือนจริง** สำหรับวันลา วันหยุด ขาดงาน วันทำงานไม่เต็ม และการปิดรอบรายเดือน
- [ ] **เกณฑ์และมูลค่า bonus** สำหรับเวลาหลัง 17:00 — ปัจจุบันแสดงเฉพาะระยะเวลา ไม่คิดเงิน
- [ ] **เชื่อมใบลากับ Backend** เพื่อส่งคำขอจริง อนุมัติ และตรวจสิทธิวันลา
- [ ] **คำนวณเงินจ่ายจริง** ภาษี ประกันสังคม รายการหัก และปิดรอบเงินเดือนอย่างเป็นทางการ
- [ ] **สร้างไฟล์ SQL Migration + คู่มือ API `/payroll/*` ส่งมอบทีม IT/Backend จริง** — เตรียมไฟล์ migration สร้างตาราง `hr.employee_payroll_items` + seed 3 รายการ (`ACCOMMODATION`, `SOCIAL_SECURITY`, `WORK_INSURANCE`) ลง `hr.payroll_components` และสเปก 6 endpoints (`/payroll/*`) สำหรับขึ้นเซิร์ฟเวอร์จริง
- [ ] **ระบบตรวจสอบเวอร์ชันและอัปเดต APK ในแอป (In-App Self-Update)** — เทียบเวอร์ชันจาก `version.json` แล้วดาวน์โหลด/ติดตั้ง APK ใหม่สำหรับแจกใช้ภายในองค์กร (ไม่ผ่าน Play Store) คู่กับเว็บดาวน์โหลด APK และ Keystore กลาง
- [ ] **ทดสอบ end-to-end** กล้อง/GPS + ส่ง attendance จริง + ใบลา กับ Backend จริง

---

## ข้อจำกัดและสิ่งที่ยังไม่ได้ตรวจ

- ค่าแรงเป็นประมาณการจากสูตร `ฐานเงินเดือน ÷ 30 วัน ÷ 8 ชม.` (หรือ fallback `300 บาท / 8 ชม.` เมื่อพนักงานยังไม่มีค่า `salary` ในฐานข้อมูล) คูณเฉพาะคู่สแกนครบก่อน 17:00 น. ไม่ใช่สลิปเงินเดือนอนุมัติ ใบลาไม่ถูกส่งหัวหน้าหรือหักจากค่าแรง
- ข้อมูลทดลองในเครื่อง (แบบร่างใบลา, ค่าจำลอง Pay Simulator) ไม่ซิงก์ข้ามอุปกรณ์ Backend และฐานข้อมูลไม่ได้อยู่ในโปรเจคนี้
- หาก Backend ปิดหรือเข้าไม่ถึง จะใช้งานส่วนที่ต้องเรียก API ไม่ได้
- Settings เปิดใช้งานจริงแล้วสำหรับหมวด **App Theme** (Default, Pure White, Obsidian Black) และ **Language** (English, ภาษาไทย) ส่วนการตั้งค่า Admin อื่นๆ ยังอยู่ในแผนพัฒนา
- การตรวจ UI ล่าสุดไม่ได้ส่ง attendance จริง ไม่ได้ทดสอบกล้อง/GPS และใบลาแบบ end-to-end กับ Backend จริง
- `AppColors.textPrimary` ไม่มีใน codebase — ถ้าเพิ่มไฟล์ใหม่ให้ใช้ `AppColors.neutral` หรือ `.withValues(alpha:)` แทน

---

## ผลตรวจล่าสุด

| รายการ                                       | ผลและขอบเขต                                                                                                                                                                         |
| -------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **แบบฟอร์ม PDF ใบลา 2 ภาษา TH/EN + `เรียน หัวหน้าฝ่ายทรัพยากรบุคคล` (25 พ.ย. 2026)** | ฟอร์มใบลาไทยทางการ (พ.ศ. + เติมอัตโนมัติ `เรียน หัวหน้าฝ่ายทรัพยากรบุคคล`) และฟอร์มอังกฤษ (`To: HR Manager`) พร้อมปุ่มสลับ `TH / EN` สดในหน้า Preview และแยกชื่อไฟล์ `-th.pdf`/`-en.pdf` — `flutter analyze` 0 error/warning; `leave_pdf_builder_test.dart` (5/5) + `work_trial_screen_test.dart` (5/5) ผ่านครบ 10/10 tests ✅; ติดตั้ง `app-profile.apk` บน `emulator-5554` สำเร็จ |
| **ระบบจัดการค่าแรงรายชั่วโมง + รายการหัก HR/Admin/Accountant (25 พ.ย. 2026)** | RBAC (`HR Officer`, `Admin`, `Accountant`, `Owner` / `payroll.*`) + CRUD ค่าที่พัก/ประกันสังคม/ค่าประกันงานและเรทต่อชั่วโมงลง PostgreSQL `cirrus_02` — `flutter analyze` 0 error/warning; `payroll_management_test.dart` (4/4), `work_trial_screen_test.dart`, `pay_calculator_screen_test.dart`, `settings_screen_test.dart`, `auth_service_test.dart` ผ่านครบ 33/33 tests ✅; ติดตั้ง `app-profile.apk` บน `emulator-5554` สำเร็จ |
| **สูตรฐานเงินเดือน + Pay Simulator (25 พ.ย. 2026)** | สูตร `เงินเดือน ÷ 30 ÷ 8` (fallback 300/8 ชม.) + หน้าเสริม `PayCalculatorScreen` (ปุ่มลัด `+8 ชม.` และ `เต็มเดือน = วันฐาน × 8 ชม.` ได้เงินเดือนเต็มเป๊ะ) — `flutter analyze` 0 error/warning; `pay_calculator_screen_test.dart`, `payroll_calculator_test.dart`, `work_trial_screen_test.dart`, `ui_refresh_test.dart` ผ่านครบ 29/29 tests ✅; ติดตั้ง `app-profile.apk` บน `emulator-5554` สำเร็จ |
| **Animated Welcome Splash + Login/Logout Pacing (24 พ.ย. 2026)** | `SplashScreen` 1.25 วิ 3 จังหวะ + ปุ่ม Login/Logout หมุน 700ms + เฟด 260ms — `splash_screen_test.dart`, `ui_refresh_test.dart`, `settings_screen_test.dart` ผ่านครบทุกข้อ ✅ |
| **60 FPS Optimization + UX Polish (24 พ.ย. 2026)** | `RepaintBoundary` 5 จุด, `SliverList.builder` + precompute รายวันใน History, `ShimmerCardSkeleton`, Pull-to-Refresh 4 หน้า, Haptic Feedback, Dark Mode contrast — 31/31 tests ผ่านครบ ✅ |
| **ระบบสลับภาษา ไทย/อังกฤษ + IBM Plex Sans Thai (24 พ.ย. 2026)** | `LanguageService` + `AppStrings` + `LanguageSettingsScreen` (มินิมอลชิดบน) + ฟอนต์ IBM Plex Sans Thai 4 น้ำหนัก — `language_settings_test.dart` และชุดหลักรวม 31/31 tests ผ่านครบ ✅ |
| **ระบบสลับธีม 3 แบบ (23 พ.ย. 2026)** | Settings เปิดใช้งานจริง: เลือก Default (Navy/Teal), White (Pure Minimalist), Black (Obsidian Dark) พร้อม real-time reactivity — 26 tests ผ่านทั้งหมด ✅ |
| **แก้เนื้อหาแท็บค้างสีใน Obsidian Black (23 พ.ย. 2026)** | Dart analyze `lib/screens/main_shell.dart`: ไม่มี warning/error มี SDK deprecation info 1 รายการ; debug APK build และติดตั้งสำเร็จ; ตรวจ Attendance และ History บน Pixel emulator แล้วเป็น dark surfaces ทั่วหน้า ไม่ส่ง attendance จริง; รอบนี้ไม่ได้รัน automated tests |
| **สถานะการเปลี่ยนธีม (23 พ.ย. 2026)** | `test/settings_screen_test.dart` ผ่าน 5 tests; ชุดเต็มผ่าน 125 tests และ skip 1; analyzer ไม่มี warning/error มี SDK deprecation info 3 รายการ; debug APK build, ติดตั้ง และเปิดบน Pixel สำเร็จ. Widget tests ยืนยัน `CHANGING THEME` ก่อนเปลี่ยนและ `THEME UPDATED` หลังเปลี่ยน; ภาพ emulator หลัง build ยังตรวจหน้าธีมไม่ได้เพราะแอปกลับหน้า login และบัญชีที่ให้มาถูกปฏิเสธว่า invalid username/password |
| ปรับ PDF ใบลาให้เป็นทางการ (Formal layout) | ปรับหัวเอกสาร REF:, เส้น bottom-border เวกเตอร์, แถบหัวข้อ navy accent, กรอบ reason, ช่องลายเซ็นทางการ — PDF tests ผ่าน 10 ข้อ ✅ |
| **Download PDF ลงเครื่อง (23 พ.ย. 2026)** | ปุ่ม Download PDF บันทึกไฟล์ไปยัง Downloads folder โดยตรง (Android ≥29 ใช้ MediaStore via MethodChannel, fallback ใช้ path_provider) แยกจากปุ่ม Share PDF — 23 tests ผ่านทั้งหมด ✅ |
| ปรับ UI/UX ทันสมัย History, Profile, Pay, Leave | card-based layout, pill selector, icon badges, section labels, teal ring avatar — ภาพยืนยัน refresh-earnings/history/profile/leave.png ✅ |
| ปรับ Bottom Navigation ยุบลงตอนกด & ตัดไอคอนซ้ำ | ฟองลอยยุบตัวลงในรอยเว้าขณะเคลื่อนที่และแตะกด (sink 22px, scale 0.72) เด้งขึ้นปลายทาง ไม่มีไอคอนซ้ำระหว่างสลับแท็บ |
| Flutter tests (UI modernize + Bottom Nav)    | `app_bottom_nav_test.dart` 5 ข้อ, `ui_refresh_test.dart` 5 ข้อ, `widget_test.dart` 1 ข้อ รวม 11 ข้อผ่านทั้งหมด |
| Dart analyzer ของไฟล์ที่แก้                  | ไม่มี error หรือ warning มี info deprecation ตาม SDK ปกติเท่านั้น |
| Emulator Pixel 10 Pro XL API 35              | Build APK สำเร็จ, ติดตั้งผ่าน ADB ยืนยันทุกแท็บผ่าน screencap — nav, history, profile, pay, leave ถูกต้อง |
| Flutter tests รอบปรับ UI ก่อนหน้า            | ผ่าน 21 ข้อ: attendance/retry, progress, navigation, pay/leave และ accessibility ที่เกี่ยวข้อง |
| ตรวจไฟล์ที่เกี่ยวข้องกับ Backend             | ไม่มีการแก้ไข API, services, models, auth หรือ storage ใดๆ คงพฤติกรรมเดิม 100% |
| **Entry Animations (รอบ 2 — 20 พ.ย. 2026)** | ทุกหน้าได้รับ FadeSlideEntry / flutter_animate, login_screen ได้ stagger delay ผ่าน Interval curve, tests 87 ข้อผ่านทั้งหมด ✅ |

## ประวัติการเปลี่ยนแปลง

### 28 พฤศจิกายน 2026 — เพิ่มฟีเจอร์เสริม, Human-Error Guards, Shift Reminders, Motion Polish และอัปเกรด Kotlin/Gradle

- **สิ่งที่เปลี่ยน (`lib/services/photo_watermark_service.dart`, `lib/services/payslip_pdf_builder.dart`, `lib/services/biometric_service.dart`, `lib/services/shift_reminder_service.dart`, `lib/services/app_preferences_service.dart`, `lib/widgets/success_feedback_overlay.dart`, `lib/widgets/bouncy_tap.dart`, `lib/widgets/app_quick_drawer.dart`, `lib/theme/app_theme.dart`, `lib/screens/main_shell.dart`, `lib/screens/attendance_screen.dart`, `lib/screens/history_screen.dart`, `lib/screens/work_trial_screen.dart`, `lib/screens/profile_screen.dart`, `lib/screens/earnings_trial_tab.dart`, `lib/screens/leave_trial_tab.dart`, `lib/screens/leave_approval_screen.dart`, `lib/screens/settings_screen.dart`, `lib/main.dart`, `android/app/src/main/kotlin/com/cirrusgroup/ems/MainActivity.kt`, `android/app/src/main/kotlin/com/cirrusgroup/ems/ShiftReminderReceiver.kt`, `android/app/src/main/AndroidManifest.xml`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties`):**
  - **Photo Watermark (`PhotoWatermarkService`):** แปะแถบเวลา + ประเภทการสแกนลงล่างภาพถ่ายหน้างานอัตโนมัติ (downscale `targetWidth: 1280` ลด peak RAM, fallback คืน bytes เดิมหากถอดรหัสภาพไม่ได้)
  - **Digital E-Payslip PDF (`PayslipPdfBuilder`):** ออกสลิปเงินเดือนอิเล็กทรอนิกส์ (Sarabun ไทย/อังกฤษ) จากแท็บ `Pay Estimate` พร้อมปุ่ม Download PDF & Share
  - **Biometric Pay Lock (`BiometricService`, `local_auth`):** เปิด/ปิดล็อกหน้าค่าแรงและ E-Payslip ด้วยลายนิ้วมือ / Face ID ใน `Settings`
  - **Success Celebration & Sound (`SuccessFeedbackOverlay`):** แสดงเอฟเฟกต์ยืนยันพร้อมสั่น/เสียงเบาๆ เมื่อส่งใบลา อนุมัติใบลา หรือบันทึกสลิป (เปิด/ปิดได้ใน `Settings`, รองรับ `disableAnimationsOf` + `RepaintBoundary`)
  - **Leave Smart Guard & Early Check-Out Guard:** เตือนวันย้อนหลัง/เสาร์-อาทิตย์/วันลาซ้อนทับพร้อม Dialog ยืนยันก่อนส่ง และเตือนยืนยันหากช่างกด Check-Out หลัง Check-In ไม่ถึง 5 นาที
  - **Local Shift Scan Reminders (`ShiftReminderService` + `AlarmManager`):** ตั้งเตือนรายวัน 4 ช่วง (`07:55`, `12:00`, `13:00`, `17:00`) ในเครื่อง เปิด/ปิดได้ใน `Settings > Shift Scan Reminders`
  - **Motion Polish & 60/120fps (`BouncyTap`, `_SlideFadePageTransitionsBuilder`, `FadeSlideEntry`, `MainActivity.kt`):** เพิ่มปุ่ม `☰` (`AppQuickDrawer` กว้าง 84% เลื่อนทั้งหน้าใน `ListView` เดียว) ครบทั้ง 4 แท็บหลัก, เอฟเฟกต์กดยุบ-เด้งสปริง, Page Transition เลื่อน-เฟด, ปลดล็อก `preferredDisplayModeId` สูงสุด (60/90/120Hz), เปิด `GestureBinding.instance.resamplingEnabled`, จำกัด `imageCache` 64 MB และอัปเกรด Gradle `9.5.0` / AGP `9.3.1` / Kotlin `2.4.20`
- **ปัญหาที่พบ → วิธีแก้:** `local_auth` v3 ใช้ named parameters `localizedReason`/`biometricOnly` โดยตรง, `TechnicianWorkSession.checkInAt` เป็น `String` จึง parse ด้วย `DateTime.tryParse` ก่อนคำนวณเวลา, ปรับ `AppQuickDrawer` เหลือเฉพาะฟีเจอร์งานจริง (`Leave Approvals`, `Payroll & Deductions`, `Job & Report History`, `Pay Simulator`, `Help & FAQ`) และแยกส่วนตั้งค่าไว้ใน `Settings` ตามเดิม

### 28 พฤศจิกายน 2026 — เพิ่ม Quick Menu Drawer (`☰`) รวมฟีเจอร์นอก Bottom Nav ตาม Role

- **สิ่งที่เปลี่ยน (`lib/widgets/app_quick_drawer.dart`, `lib/screens/main_shell.dart`, `lib/screens/attendance_screen.dart`, `lib/screens/login_screen.dart`, `PROJECT_STRUCTURE.md`):**
  - สร้าง `AppQuickDrawer` แสดงโปรไฟล์ผู้ใช้ + Role badges บนหัว `AmbientPanel` และจัดหมวดฟีเจอร์นอก Bottom Nav 4 แท็บตามสิทธิ์:
    - **Management** (`canApproveLeave || canManagePayroll`): `Leave Approvals`, `Payroll & Deductions`
    - **Technician** (`isTechnician`): `Job & Report History`
    - **Tools & Support** (ทุก role): `Pay Simulator`, `Device & Connection Check`, `Storage & Cache`, `Help & FAQ`, `Settings`
  - ผูก `Scaffold(key: _scaffoldKey, drawer: const AppQuickDrawer())` ใน `MainShell` และเพิ่มปุ่ม `☰` (`Key('open-quick-drawer-button')`) มุมซ้ายบนของ `AttendanceScreen`
  - ปรับช่องกรอก Username / Password ใน `LoginScreen` ให้ใช้ฟอนต์ `IBM Plex Sans Thai` (พิมพ์เล็ก-ใหญ่ปกติ แทน `Bebas Neue` ที่เป็นตัวพิมพ์ใหญ่ทั้งหมด) พร้อมปิด `autocorrect`/`enableSuggestions` ในช่องรหัสผ่าน
- **ปัญหาที่พบ → วิธีแก้:** เดิมฟีเจอร์อย่าง `Leave Approvals`, `Payroll & Deductions`, `Job & Report History`, `Pay Simulator` และเครื่องมือระบบถูกซ่อนอยู่ลึกใน `Profile > Settings` ทำให้เข้าถึงหลายขั้นตอน และช่องกรอกหน้า Login ใช้ฟอนต์ธีม `Bebas Neue` ทำให้แยกตัวพิมพ์เล็ก-ใหญ่ไม่ออกตอนเปิดดูรหัสผ่าน → เพิ่ม `AppQuickDrawer` เปิดจากปุ่ม `☰` หน้าหลัก และกำหนด `fontFamily: 'IBM Plex Sans Thai'` เฉพาะช่องกรอก Username/Password
- **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/widgets/app_quick_drawer.dart lib/screens/main_shell.dart lib/screens/attendance_screen.dart` → **0 error / 0 warning**, `flutter test test/ui_refresh_test.dart test/technician_attendance_test.dart` → **ผ่านครบ 34/34 ข้อ**

### 28 พฤศจิกายน 2026 — เชื่อมหน้าใบลาเข้า Backend จริง + เพิ่มหน้าอนุมัติใบลาสำหรับ HR/Admin

- **สิ่งที่เปลี่ยน (`lib/services/leave_service.dart`, `lib/services/auth_service.dart`, `lib/screens/leave_approval_screen.dart`, `lib/screens/settings_screen.dart`, `lib/screens/leave_trial_tab.dart`, `test/leave_approval_test.dart`, `AGENTS.md`, `PROJECT_STRUCTURE.md`):**
  - สร้าง `LeaveService` เชื่อม `GET /leave`, `POST /leave` (ตรง DTO: `type`, `days`, `createdBy`, `employeeId`, `startDate`, `endDate`, `reason`), `POST /leave/:id/approve`, `POST /leave/:id/reject` พร้อม `LeaveRequestRecord.toLeaveDraft()` สำหรับออก PDF ไทย/อังกฤษ
  - เพิ่ม `AuthService.hasLeaveApproveAccess` / `canApproveLeave` (HR/Admin/Manager/Owner หรือ permission `leave.approve/manage/update`)
  - สร้าง `LeaveApprovalScreen` (`Settings > Management > Leave Approvals` และทางลัด 1 แตะบนหน้า `Leave` พร้อมตัวเลขรออนุมัติ) กรอง Pending/Approved/Rejected/All, กดอนุมัติ/ไม่อนุมัติพร้อมกรอกเหตุผล และอัปเดต `LeaveTrialTab` ให้กด **"ส่งคำขอลาให้ HR"** + แสดงรายการที่ส่งแล้วพร้อมสถานะจริง
- **ปัญหาที่พบ → วิธีแก้:** เดิมใบลาบันทึกได้แค่ในเครื่องและ `_reject` dialog dispose `TextEditingController` ก่อนอนิเมชันปิดจบ → แยก `_RejectReasonDialog` เป็น `StatefulWidget` และเชื่อมปุ่มส่งเข้า HR โดยคงระบบแบบร่างในเครื่องไว้ไม่ให้กระทบเทสต์เดิม
- **ผลตรวจ:** `flutter analyze --no-fatal-infos` ทั้ง 5 ไฟล์ → **0 error / 0 warning**, `flutter test test/leave_approval_test.dart` → **3/3**, `test/work_trial_screen_test.dart` + `test/settings_screen_test.dart` + `test/auth_service_test.dart` → **34/34** (รวม **37/37**), Build Release APK ติดตั้งทั้ง `emulator-5554` และ `f7edc900` (`RMX3371`)

### 28 พฤศจิกายน 2026 — แตะการ์ด 4 ช่องหน้า History แล้วเลื่อนลงรายการสแกนอัตโนมัติ

- **สิ่งที่เปลี่ยน (`lib/screens/history_screen.dart`):**
  - เพิ่ม `_scanHistorySectionKey` ผูกกับหัวข้อ `Monthly Scan History`, ปรับ `_toggleFilter` ให้เรียก `Scrollable.ensureVisible(..., duration: 360ms, curve: Curves.easeOutCubic)` เลื่อนลงไปที่รายการสแกนอัตโนมัติ, และเปิดให้แตะการ์ด `Work Days` ได้ตลอดเมื่อมีวันทำงาน
- **ปัญหาที่พบ → วิธีแก้:** เดิมแตะการ์ด `Late` / `Early leave` / `Overtime` จะกรองรายการอยู่ด้านล่างแต่หน้าจอไม่เลื่อนตาม และ `Work Days` แตะได้เฉพาะตอนมี filter ค้าง → เพิ่ม `Scrollable.ensureVisible` หลังเปลี่ยน filter และเปิดแตะ `Work Days` ทุกครั้งที่มีข้อมูล
- **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/screens/history_screen.dart` → **0 error / 0 warning**, `flutter test test/ui_refresh_test.dart` → **ผ่านครบ 11/11 ข้อ**, Build Release APK ติดตั้งทั้ง `emulator-5554` และ `f7edc900` (`RMX3371`)

### 28 พฤศจิกายน 2026 — เข้ารหัส JWT & Token สลับบัญชีด้วย `flutter_secure_storage` (Keystore / Keychain)

- **สิ่งที่เปลี่ยน (`pubspec.yaml`, `lib/services/secure_token_store.dart`, `lib/services/auth_service.dart`, `AGENTS.md`, `PROJECT_STRUCTURE.md`):**
  - เพิ่มแพ็กเกจ `flutter_secure_storage` (`11.2.0`) และสร้าง `SecureTokenStore` สำหรับเก็บ active JWT (`ems.authToken`) และ Switch-Account tokens (`ems.recentToken.<username>`) ใน Android Keystore / iOS Keychain
  - Migrate token เดิมจาก `SharedPreferences` อัตโนมัติเมื่ออ่านครั้งแรก แล้วลบค่า plaintext ออก (รวมถึงตัด `savedToken` ออกจาก JSON `ems.recentAccounts`)
- **ปัญหาที่พบ → วิธีแก้:** เดิม token ถูกเก็บแบบ plaintext ใน `SharedPreferences` และตอนรัน `flutter test` ไม่มี native channel ของ `FlutterSecureStorage` → เพิ่ม `_bypassNativeStorage` ตรวจ test binding ใน `SecureTokenStore` เพื่อ fallback ไป `SharedPreferences` เฉพาะในเทสต์ และแก้ `clearRecentAccountToken` ให้ล้าง `savedToken` ใน JSON ก่อนไม่ให้ `getRecentAccounts` re-migrate กลับ
- **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/services/secure_token_store.dart lib/services/auth_service.dart` → **No issues found!**, `flutter test test/auth_service_test.dart test/splash_screen_test.dart test/technician_attendance_test.dart test/settings_screen_test.dart` → **ผ่านครบ 58/58 ข้อ**, และ Build Release APK ติดตั้งบน `emulator-5554`
- ตรวจ `README.md` แล้ว ภาพรวมการยืนยันตัวตนยังตรงกัน

### 28 พฤศจิกายน 2026 — ปิดช่องโหว่ AndroidManifest, Path Sanitization, ลบรูปค้าง และส่งต่อ `401`

- **สิ่งที่เปลี่ยน (`android/app/src/main/AndroidManifest.xml`, `lib/services/local_photo_store.dart`, `lib/services/file_download_service.dart`, `lib/services/attendance_service.dart`, `lib/services/technician_service.dart`):**
  - ปิด HTTP cleartext (`android:usesCleartextTraffic="false"`) และปิดสำรองข้อมูล (`android:allowBackup="false"`) ใน `AndroidManifest.xml`
  - กรองอักขระพิเศษ/path traversal ใน `LocalPhotoStore` (`_sanitizeId`) และ `FileDownloadService` (`_sanitizeFilename`) พร้อมใช้ `Platform.pathSeparator`
  - ลบรูปค้างบนเครื่องเมื่อล้าง malformed pending record ใน `AttendanceService._clearPendingRequest`
  - ส่งต่อ `401` ทันทีใน `TechnicianService._getPaginatedList`/`_safeGetList`, หยุดวน `_confirmJobStatusViaNestApi` ทันทีเมื่อเจอ `401`/`403`/`5xx`, และเรียง/เทียบ ISO timestamp แบบ UTC (`_compareIsoTimestamps`)
- **ปัญหาที่พบ → วิธีแก้:** เดิมเปิด cleartext HTTP + allowBackup, ชื่อไฟล์ไม่กรอง path separator, malformed pending record ทิ้งไฟล์รูปไว้บน disk และ `_safeGetList` กลืน `401` → แก้ครบทั้ง 4 จุดตามข้างต้น
- **ผลตรวจ:** `flutter analyze --no-fatal-infos` ทั้ง 4 ไฟล์ → **No issues found!**, `flutter test test/technician_attendance_test.dart test/auth_service_test.dart test/leave_pdf_builder_test.dart` → **ผ่านครบ 48/48 ข้อ**, และ Build Release APK ติดตั้งบน `emulator-5554`
- ตรวจ `README.md` แล้ว ภาพรวมการเชื่อมต่อ HTTPS ยังตรงกัน

### 28 พฤศจิกายน 2026 — อัปเกรดหน้า SplashScreen (Marine Sonar Pulse + Orbital Ring + Live Greeting Pill)

- **สิ่งที่เปลี่ยน (`lib/screens/splash_screen.dart`):**
  - แทนที่วงกระเพื่อมชั้นเดียวและ `LinearProgressIndicator` เดิมด้วย `_SonarOrbitalPainter` (`CustomPainter` + `RepaintBoundary` 60/120fps): คลื่นโซนาร์ 2 ชั้นแผ่ออกรอบโลโก้ + เส้นแสง `SweepGradient` โคจรรอบขอบวงกลมพร้อมจุดนำแสง
  - แทนที่แถบโหลดด้านล่างด้วย `splash-status-pill` ที่มีจุดคลื่น 3 จุด (`_SplashWaveDots`) และทักชื่อผู้ใช้ที่จำไว้ในเครื่อง (`Welcome back, <ชื่อ>` / `ยินดีต้อนรับกลับ, <ชื่อ>`)
- **ปัญหาที่พบ → วิธีแก้:** เดิมหน้าโหลดเป็นเส้นตรงธรรมดาและไม่แสดงชื่อผู้ใช้ → ใช้ `TickerProviderStateMixin` + `_ambientController` (หยุดอัตโนมัติเมื่อ `connectionUnavailable` หรือเปิด `disableAnimations`) และโหลดชื่อจาก `AuthService.getSavedUser()` แบบไม่บล็อกการตรวจ session
- **ผลตรวจ:** `flutter analyze --no-fatal-infos lib/screens/splash_screen.dart` → **0 error / 0 warning** (มีเฉพาะ `info` SDK), `flutter test test/splash_screen_test.dart` → **ผ่านครบ 6/6 ข้อ**, และ Build Release APK ติดตั้งบน `emulator-5554`
- ตรวจ `README.md` แล้ว ภาพรวมหน้า SplashScreen ยังตรงกัน

### 28 พฤศจิกายน 2026 — Optimize ประสิทธิภาพ: ลด Request เบื้องหลัง, Reuse HTTP Client, Cache รูป และ Parallel Cold Start

- **Network & Battery (`lib/services/technician_service.dart`, `lib/screens/main_shell.dart`, `lib/screens/attendance_screen.dart`):**
  - **ปัญหา → วิธีแก้:** เดิมทุก 15 วิยิง 12+ requests ซ้ำ (รวมถึง `404 /technician/my-jobs`, `/projects`, `/vessels`, `/assets`, `/team-members`, `getAttendanceStatus` ซ้ำ 2 รอบ และเปิด `http.Client` ใหม่ทุกครั้ง) → ใช้ `static http.Client _client` ร่วมกันทั้ง `TechnicianService`, memoize `404` ตาม `baseUrl`, cache ข้อมูลอ้างอิง 5 นาที (ล้างเมื่อรีเฟรช/สลับบัญชี), ส่ง `prefetchedAttendanceStatus` ข้ามการยิงซ้ำ, เพิ่มรอบ poll เป็น 30 วิ และหยุด poll อัตโนมัติเมื่ออยู่นอกแท็บ Attendance พร้อมเช็ค diff ก่อน `setState`
- **Memory, Frame Rate & Cold Start (`lib/main.dart`, `lib/screens/technician_report_screen.dart`, `lib/screens/attendance_camera_screen.dart`):**
  - **ปัญหา → วิธีแก้:** รูปย่อ 92×92 และพรีวิวถอดรหัสภาพเต็มความละเอียดลง RAM + `_deadlineTimer` 30 วิ rebuild ทั้งฟอร์มขณะพิมพ์ + `main()` init เรียงคิวซ้ำ → ใส่ `cacheWidth` ตามขนาดแสดงผล, แยก `_ReportDeadlineBanner` ออกเป็น widget อิสระ, และใช้ `Future.wait` โหลด `.env` / `ThemeService.init()` / `LanguageService.init()` พร้อมกัน
- **ผลตรวจ:** `flutter analyze --no-fatal-infos` ทั้ง 6 ไฟล์ที่แก้ → **0 error / 0 warning** (มีเฉพาะ SDK `deprecated_member_use` `info`), `flutter test` 4 ชุด (`technician_attendance_test`, `ui_refresh_test`, `splash_screen_test`, `widget_test`) → **ผ่านครบ 41/41 ข้อ**
- ตรวจ `README.md` แล้ว ภาพรวมการเชื่อมต่อและคำสั่งรันยังตรงกัน

### 28 พฤศจิกายน 2026 — ปิดช่องโหว่/บั๊ก Services + UI/Obsidian Contrast + รองรับฟิลด์ Dispatch ล่วงหน้า + QoL หน้างาน

- **Services & Models (`attendance_service.dart`, `payroll_service.dart`, `auth_service.dart`, `technician_service.dart`, `work_timer_notification_service.dart`, `theme_service.dart`, `payroll_calculator.dart`):**
  - **ปัญหา → วิธีแก้:** HTTP บางจุดไม่มี timeout เสี่ยงล็อกค้าง per-user → เพิ่ม `.timeout` (20s/15s/`uploadTimeout`); `TechnicianService` ดึงแบบไม่แบ่งหน้า + `_getHistoryFromNestApi` ไม่ resolve `teamMemberId` → เพิ่ม `_getPaginatedList` (`limit=200`, สูงสุด 5 หน้า), รองรับฟิลด์จาก `004_db_first_alignment.sql` (`jobCode`, `shiftDate`, `startTime`, `endTime`, `location`, `taskDescription`) ล่วงหน้า, และ resolve `/team-members` ในหน้าประวัติ; `switchToAccount` ทับข้อมูลใหม่ด้วย snapshot เก่า + token หมดอายุไม่ถูกล้าง → ใช้ snapshot ที่รีเฟรชแล้วและ prune token เกิน 5 วันอัตโนมัติ; `WorkTimerNotificationService` จำ `_lastKey` ก่อนเช็คสิทธิ์ผ่าน → ตั้ง `_lastKey` เฉพาะเมื่อ `showWorkTimer` คืน `true`; `ThemeService` แยก key Haptics จาก `AppPreferencesService` → รวมศูนย์ผ่าน `AppPreferencesService`; `PayrollAdjustmentItem.computeSatang` / `calculateScanPay` → ดัก `isFinite` และ normalize วันที่ขอบเขตรอบจ่าย
- **UI Bugs, Leaks, Obsidian Black Contrast & QoL (`attendance_screen.dart`, `technician_report_screen.dart`, `technician_jobs_screen.dart`, `technician_history_screen.dart`, `payroll_management_screen.dart`, `earnings_trial_tab.dart`, `leave_trial_tab.dart`, `attendance_camera_screen.dart`, `login_screen.dart`, `profile_screen.dart`, `saved_accounts_screen.dart`):**
  - **ปัญหา → วิธีแก้:** จบงานจาก Break ส่ง `jobStatusAtCheckout: null` และ `_technicianCheckOut` ขาด `vesselName` → สร้าง `completedSession` ครบถ้วน; ช่างสแกนตรงไม่ผ่านแล้วไม่มีปุ่ม Retry/Discard → เพิ่มการ์ด `technician-pending-attendance-card`; `PopScope` รายงานยอมให้กด Back ระหว่างส่ง → ล็อก `!_submitting`; `mounted` guard หลัง `await` ใน `attendance_screen.dart`, `dispose()` 4 controller ใน `payroll_management_screen.dart`, `try/catch` + Pull-to-Refresh เรท/รายการหักใน `earnings_trial_tab.dart`; `_metaRow` ล้นจอใน `technician_jobs_screen.dart` → ใช้ `Flexible`; แก้ contrast ธีม Obsidian Black (spinner, `CircleAvatar`, stepper icon)
  - **QoL ใหม่:** แตะซูมดูรูปเต็มจอ + ปุ่มลบใน `TechnicianReportScreen`, ปุ่ม `Details` บนการ์ด `YOUR JOB` ใน `TechnicianJobsScreen`, และปุ่ม `Reset filters` + แตะคัดลอก `Job Code` ใน `TechnicianHistoryScreen`
- **ผลตรวจ:** `flutter analyze --no-fatal-infos` ทั้ง 18 ไฟล์ที่แก้ → **0 error / 0 warning** (มีเฉพาะ SDK `deprecated_member_use` `info`), `flutter test` ทั้ง 7 ชุด (`auth_service_test`, `payroll_management_test`, `payroll_calculator_test`, `technician_attendance_test`, `work_trial_screen_test`, `settings_screen_test`, `ui_refresh_test`) → **ผ่านครบ 86/86 ข้อ**
- ตรวจ `README.md` แล้ว ภาพรวมโครงสร้างและ backend ยังตรงกัน

### 28 พฤศจิกายน 2026 — ลบค่า `localhost` / Local Bridge fallback ทั้งหมด ให้ต่อตรง Production API

- **สิ่งที่เปลี่ยน (`.env`, `lib/services/auth_service.dart`, `lib/services/payroll_service.dart`):**
  - ลบ `QUOTATIONS_URL=http://localhost:5000` ออกจาก `.env`
  - เพิ่ม `AuthService.defaultProductionBaseUrl` (`https://api.cirrusmarine.site/api/v1/ems`), ตัด trailing `/` ใน `resolveBaseUrl`, และเปลี่ยน `platformDefault` ของ Web/Android/iOS/Desktop จาก `localhost:3000` / `10.0.2.2:3000` เป็น Production URL ทั้งหมด
  - ลบ `_isLocalBridge` และสาขา `/payroll/my-config` ออกจาก `PayrollService.getMyPayrollConfig()` ให้เรียก `GET /compensation` ตรงฐานข้อมูลจริงเสมอ
- **ปัญหาที่พบ → วิธีแก้ไข:** เดิมโค้ดยังมี fallback URL ชี้ไป `localhost:3000` / `10.0.2.2:3000` และเช็ค `_isLocalBridge` ค้างไว้ (รวมถึง Desktop ที่ไม่อ่าน `.env`) → เปลี่ยน fallback ทั้งหมดเป็น `https://api.cirrusmarine.site/api/v1/ems` และอ่าน `.env` บน Desktop ด้วย
- **ผลตรวจ:** ค้นหา `localhost|127.0.0.1|10.0.2.2|:3000` ใน `lib/` และ `.env` พบ `0` รายการ, `flutter analyze --no-fatal-infos lib/services/auth_service.dart lib/services/payroll_service.dart` ผ่าน `0` warning/error, `flutter test test/auth_service_test.dart test/payroll_management_test.dart` ผ่านครบ `25/25` ข้อ
- ตรวจ `README.md` แล้ว ภาพรวมการเชื่อมต่อยังชี้ `https://api.cirrusmarine.site/api/v1/ems` ตรงกัน

### 28 พฤศจิกายน 2026 — ตรวจและแก้ความปลอดภัยกับการกู้คืนข้อมูล

- **Local Bridge:** ปัญหา token เดิมปลอมได้และมีรหัสผ่านทดสอบที่ใช้เข้าสู่บัญชีได้ แก้โดยลงลายเซ็น HMAC ด้วยกุญแจชั่วคราว ตรวจลายเซ็นก่อนอ่าน user ID ใช้รหัสผ่านจากฐานข้อมูลเท่านั้น และจำกัดการเชื่อมต่อที่ localhost การรีสตาร์ต Bridge ทำให้ token เดิมหมดอายุ
- **สลับบัญชี:** เดิมข้อผิดพลาดเครือข่ายทำให้ล้าง token บัญชีปลายทางและเปลี่ยน session ก่อนตรวจสำเร็จ แก้ให้ตรวจ token ก่อนสลับ เก็บ token เมื่อเครือข่ายหรือเซิร์ฟเวอร์ขัดข้อง และล้าง token เฉพาะเมื่อเซิร์ฟเวอร์ตอบ 401
- **รายการลงเวลาค้าง:** เดิมการล้าง session ลบรายการที่ยังส่งไม่สำเร็จ แก้ให้เก็บรายการแยกตามผู้ใช้ พร้อมปรับข้อความเตือนให้อธิบายการกลับมาเข้าสู่บัญชีเดิม
- **รายงานช่าง:** เดิมเมื่อ API ขอให้ยืนยันสถานะ ระบบส่ง completed อัตโนมัติ แก้ให้ใช้สถานะจาก work session และแจ้งให้รีเฟรชเมื่อสถานะไม่ชัดเจน
- **ตรวจแล้ว:** เทสต์ทั้งโปรเจกต์ผ่าน 170 ข้อ ข้าม 1 ข้อ ชุดเฉพาะไฟล์ที่เกี่ยวข้องผ่าน 81 ข้อ Analyzer ทั้งโปรเจกต์ไม่มี error/warning มี info 61 รายการ ซึ่งรวม lint ที่มีอยู่เดิม Analyzer 6 ไฟล์ที่แก้พบเฉพาะ SDK deprecation 3 รายการ ตรวจ syntax Bridge ด้วย `node --check` และตรวจ token ที่ถูกต้องกับ token ปลอมด้วย Node ผ่าน
- **ยังไม่ได้ทำ:** token ใน SharedPreferences ยังไม่ได้ย้ายไป secure storage รูปแนบรายงานยังไม่ได้เก็บเป็นร่างถาวร และยังไม่ได้ยืนยัน idempotency กับ Backend จริง ไม่ได้ทดสอบ end-to-end กับ Backend จริงรอบนี้
- ตรวจและอัปเดต README.md แล้ว ภาพรวมโครงสร้างไฟล์ไม่เปลี่ยน

### 26 พฤศจิกายน 2026 (รอบ 33) — ปรับ Flow โหมดช่างเป็น Check In / Break พัก (พร้อมถามจบงานเลยไหม) / Check Out + สร้างไฟล์ Flowchart HTML
- **Backend Bridge (`.tools/ems_local_server.js` — Zero DB Migration):**
  - เพิ่ม `POST /api/v1/ems/technician/break` (พักเบรก/พักเที่ยง: บันทึก `job_status_at_checkout = 'on_break'` ใน `hr.work_sessions` + ซิงก์ `lunch_out` ลง `hr.device_scans` โดยยังไม่ล็อกให้เขียนรายงานระหว่างพัก)
  - เพิ่ม `POST /api/v1/ems/technician/end-from-break` (กรณีช่างเลือก "จบงานเลย" ระหว่างพัก: ปิดสถานะงาน `in_progress/completed` แล้วเข้าสู่หน้าบังคับเขียนรายงาน)
  - อัปเดต `GET /api/v1/ems/technician/my-jobs` คืน `breakSession` และ `POST /technician/check-in` ปรับสถานะ `on_break → resumed` อัตโนมัติเมื่อกลับเข้าทำงานรอบบ่าย
- **Flutter UI เฉพาะโหมดช่าง (`lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`, `lib/services/technician_service.dart`):**
  - ระหว่างทำงานแสดงปุ่มหลัก **`CHECK OUT`** คู่กับปุ่ม **`พักเบรก / พักเที่ยง (Take a Break)`**
  - ระหว่างพัก (`ON BREAK`) แสดงปุ่มหลัก **`RESUME WORK / กลับเข้าทำงาน`** คู่กับการ์ดข้อความถาม **"กำลังพักอยู่ — วันนี้จะจบงานเลยไหม?"** พร้อมปุ่ม **`จบงานเลยและเขียนรายงาน`** (คงสูตรค่าแรง & OT/โบนัสหลัง 17:00 น. เดิม 100%)
- **Interactive Flowchart:** สร้าง `docs/attendance_flow_preview.html` แผนผัง Flowchart + ตัวจำลองกดเล่นได้จริง
- เพิ่ม widget test เคส `ON BREAK` ใน `test/technician_attendance_test.dart` พร้อมอัปเดต `README.md`

### 26 พฤศจิกายน 2026 (รอบ 32) — Optimize ความลื่นหน้า Splash → Attendance บนมือถือจริง (60/120fps)
- **Lazy Tab Hydration (`lib/screens/main_shell.dart`):** เปลี่ยน `MainShell` ให้สร้างเฉพาะแท็บแรก (`AttendanceScreen`) ตอนเปิดแอป และค่อยสร้างแท็บอื่น (`History`, `Pay & Leave`, `Profile`) เมื่อผู้ใช้กดเข้าครั้งแรก (พร้อมคง State ไว้ใน `IndexedStack` เหมือนเดิม) ลดภาระสร้าง widget tree + ยิง API พร้อมกัน 4 หน้าตอนเปลี่ยนจาก Splash → Attendance ลง ~75%
- **Zero `saveLayer` บน Splash (`lib/screens/splash_screen.dart`):** เปลี่ยน `Opacity` 3 จุดเป็น `FadeTransition` + `ScaleTransition` + `SlideTransition` และแยก `RepaintBoundary` ออกจาก `AnimatedBuilder` ลดการสร้าง offscreen GPU buffer ทุกเฟรม
- **Smooth Reveal Transition (`lib/widgets/session_transition.dart`):** เปลี่ยน `splashRevealTransition` จาก `ScaleTransition` (ที่ทำให้ต้อง re-rasterize ทั้งหน้า) เป็น GPU-composited `FadeTransition` + `SlideTransition` (`0.025 → 0`, `340ms`, `Curves.easeOutQuart`) พร้อม `RepaintBoundary`
- **Responsive Mobile Polish (`lib/widgets/app_bottom_nav.dart`, `lib/widgets/time_action_button.dart`):**
  - เพิ่มแผ่นไล่เฉดจางสีพื้นหลัง (`AppColors.primary` 0% → 88% → 100%) รองหลัง Floating Bottom Nav ให้เนื้อหาที่เลื่อนลงด้านล่างจางหายเนียนตาไม่โผล่ตัดครึ่งหลังปุ่ม (รองรับครบทั้ง 3 ธีม)
  - ปรับขนาดปุ่มวงกลม `TimeActionButton` ย่ออัตโนมัติ ~12% (`150–174dp`) บนมือถือที่ความสูงใช้งานต่ำกว่า `760dp` (เช่น มือถือที่มีแถบปุ่ม Android 3 ปุ่ม) เพื่อให้ไทม์ไลน์ 4 ช่วงด้านล่างมองเห็นชัดขึ้น
- ตรวจ `README.md` แล้ว (ภาพรวมยังตรง ไม่ต้องแก้เพิ่ม); ทดสอบบน `splash_screen_test.dart`, `ui_refresh_test.dart`, `settings_screen_test.dart`, `app_bottom_nav_test.dart` และติดตั้ง `app-profile.apk` ลงทั้งมือถือจริง `192.168.1.97:5555` และ `emulator-5554`

### 25 พฤศจิกายน 2026 (รอบ 31) — ปิดงานอัตโนมัติเมื่อเลือก `Completed` (ลดเลขแจ้งเตือนแดง) + หน้าประวัติงานและรายงานช่างใน Settings
- **ปิดงานอัตโนมัติ & ลดเลขจุดแดง (`.tools/ems_local_server.js`, `lib/widgets/technician_attendance_section.dart`):**
  - เมื่อช่างกด Check Out พร้อมเลือก **`Completed`** ระบบจะอัปเดต `operations.work_orders.status = 'completed'` (หรือ `operations.scheduled_jobs.status = 'completed'`) ใน `cirrus_02` และกรองงานที่ปิดแล้วออกจากคิวงานเปิด ทำให้ตัวเลขแจ้งเตือนสีแดง (`N YOURS`) ลดลงอัตโนมัติ (`2 → 1 → หายไป`)
- **ประวัติงานและรายงานช่าง (`lib/screens/technician_history_screen.dart`, `lib/screens/settings_screen.dart`, `lib/services/technician_service.dart`):**
  - เพิ่ม `GET /api/v1/ems/technician/history` (ช่างเห็นเฉพาะงานและรายงานของตัวเอง, `Admin` เห็นของทุกคนพร้อมชิปกรอง `All Technicians / My Jobs Only`)
  - เพิ่มเมนู **`Job & Report History / ประวัติงานและรายงานช่าง`** ใต้หมวด `TECHNICIAN` ในหน้า `Settings` แสดงเฉพาะ Role **`Technician` และ `Admin`** เท่านั้น
- เพิ่ม widget test ใน `test/technician_attendance_test.dart` พร้อมอัปเดต `PROJECT_STRUCTURE.md`, `README.md`, `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 30) — บังคับเขียนรายงานหลัง Check Out (เที่ยง & เย็น) ก่อนเริ่มงานถัดไป
- **Backend Bridge & Zero DB Migration (`.tools/ems_local_server.js`):** บันทึกรายงานลงตารางจริง `operations.technician_reports` (ผูก `work_session_id` กับ `hr.work_sessions` โดยตรง):
  - เพิ่ม `POST /api/v1/ems/technician/reports` (บันทึก `work_description`, `work_type`, `findings`, `recommendations`, `hours_worked`, `status = 'submitted'`, `report_kind = 'field'`)
  - อัปเดต `GET /api/v1/ems/technician/my-jobs` คืน `pendingReportSession` หากมี session ที่ checkout แล้วแต่ยังไม่ได้ส่งรายงาน
  - อัปเดต `POST /api/v1/ems/technician/check-in` ตรวจล็อกฝั่งเซิร์ฟเวอร์ (`409 PENDING_TECHNICIAN_REPORT`) ห้ามเช็คอินงานใหม่จนกว่าจะส่งรายงานงานก่อนหน้า
- **Flutter Screen & UI Gate (`lib/screens/technician_report_screen.dart`, `lib/services/technician_service.dart`, `lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`):**
  - ระบบคำนวณช่วงเวลา (`morning_in` / `lunch_out` / `afternoon_in` / `leave`) **อัตโนมัติตามเวลาจริงประเทศไทย** ทั้งฝั่งเซิร์ฟเวอร์และหน้าแอป (ก่อน 14:00 น. ล็อกเป็น `Lunch Break Out`, ตั้งแต่ 14:00 น. หรือรอบบ่ายล็อกเป็น `End of Day (Leave)`) ไม่ให้ช่างเลือกช่วงเวลาเองเพื่อป้องกันข้อมูลเพี้ยน
  - หลัง Check Out (ทั้ง **พักเที่ยง** และ **ออกงานเย็น**) เด้งเข้าหน้า `TechnicianReportScreen` อัตโนมัติทันที (เลือกประเภทงาน + บังคับกรอกรายละเอียดงานที่ทำ ≥ 5 ตัวอักษร + ปัญหาที่พบ/ข้อเสนอแนะ)
  - หากกดย้อนกลับโดยยังไม่ส่งรายงาน หน้า Attendance จะ **ล็อกการ์ดเลือก Job Code และปุ่ม Check In** พร้อมแสดงการ์ดเตือนสีเหลือง-ส้ม `WORK REPORT REQUIRED` และปุ่ม **`Write & Submit Report`** จนกว่าจะส่งรายงานเรียบร้อย
- **แก้ไขเพิ่มเติม & ยกระดับหน้ากล้อง (`lib/screens/attendance_camera_screen.dart`, `.tools/ems_local_server.js`):**
  - แก้ `UPDATE hr.work_sessions` ใน Bridge โดยไม่เขียนทับคอลัมน์ `duration_minutes` (เพราะเป็น Generated column ใน `cirrus_02`)
  - ปรับหน้าถ่ายรูป `AttendanceCameraScreen`: ใช้พื้นหลังเข้มคงที่ (`#0A141E`) รองรับครบ 3 ธีม, เพิ่มแถบหัวข้อ (`Attendance Photo` / `Review Photo`), กรอบพรีวิวมน `24px`, และแก้ปุ่ม **`Retake` / `ถ่ายใหม่`** (ตัวอักษรขาวชัด) คู่กับปุ่ม **`Use Photo` / `ใช้รูปนี้`** สี Turquoise เด่นชัด
- เพิ่ม widget test ตรวจ flow ล็อกงานและปลดล็อกหลังส่งรายงานใน `test/technician_attendance_test.dart` พร้อมอัปเดต `PROJECT_STRUCTURE.md`, `README.md`, `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 29) — หน้ารายการ Job Code ทั้งหมด + หน้าดูรายละเอียดงานแยก (ปักหมุดงานของตัวเองเด่นบนสุด)
- **Backend Bridge (`.tools/ems_local_server.js`):** อัปเดต `GET /api/v1/ems/technician/my-jobs` ให้คืน Job Code ทั้งหมดในระบบพร้อมฟิลด์ `isMine`, `assignedToName`, `priority`, `scheduleStart`, `scheduleEnd`, `description`, `location` โดยเรียงให้ `isMine = true` ขึ้นบนสุดเสมอ (ยังคงล็อกสิทธิ์ Check In เฉพาะงานของตัวเอง) และแก้ cast `device_user_code::text` + seed ตัวอย่าง Job ให้บัญชีช่างที่ Active ครบทุกคน
- **หน้าใหม่ (`lib/screens/technician_jobs_screen.dart`):**
  - `TechnicianJobsScreen`: แสดงรายการ Job Code ทั้งหมดพร้อมช่องค้นหา แยกหมวด **งานที่มอบหมายให้คุณ (`YOUR JOB`)** เป็นการ์ดฮีโร่สี Deep Navy (`AmbientPanel`) แตะแล้ว **เลือกเด้งกลับหน้า Attendance พร้อมเช็คอินทันที** (แตะซ้ำเพื่อยกเลิกได้ใน 1 แตะ) โดยแถบ `JOB CODE` ด้านบนปุ่ม Check In กระชับ 1 บรรทัด และแสดงรายละเอียดงานเต็ม (`TechnicianSelectedJobDetails`: ชื่องาน, `description`, กำหนดการ, สถานที่, ความสำคัญ) ไว้ในการ์ดล่างคู่กับไทม์ไลน์และ `Today's Activity` ส่วน **งานอื่นในระบบ (`OTHER JOBS`)** เป็นการ์ดสีขาวกระชับ แตะเข้าไปดูรายละเอียดใน `TechnicianJobDetailScreen` ได้
  - `TechnicianJobDetailScreen`: หน้าแยกแสดงรายละเอียดงานเต็ม (Job Code, สถานะ, รายละเอียดงาน `description`, ผู้รับผิดชอบ, กำหนดการ, สถานที่, ความสำคัญ) พร้อมปุ่ม **เลือกงานนี้เพื่อเช็คอิน** และปุ่ม **ยกเลิกการเลือกงานนี้ (`Unselect This Job`)** รวมถึงปุ่ม `×` ยกเลิกการเลือกเร็วบนการ์ดหน้า Attendance ซึ่งจะปิดปุ่ม Check In กลับทันทีจนกว่าจะเลือกงานใหม่ (ส่วนงานของคนอื่นแสดงเป็นดูอย่างเดียว)
- อัปเดต `lib/services/technician_service.dart`, `lib/widgets/technician_attendance_section.dart` (เพิ่มจุดแจ้งเตือนสีแดงพร้อมตัวเลขจำนวนงานของตัวเอง + ป้าย `N YOURS / N งานของคุณ` บนการ์ด JOB CODE เมื่อยังไม่ได้เลือกงาน และหายไปเองหลังเลือก/เช็คอิน), `lib/main.dart` (ปิดเอฟเฟกต์ Android 12+ overscroll stretch ด้วย `_NoStretchScrollBehavior` เพื่อไม่ให้การ์ดยืดเวลาดึงรีเฟรช), `test/technician_attendance_test.dart`, `PROJECT_STRUCTURE.md`, `README.md`, `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 28) — ระบบลงเวลาช่างตาม Job Code (เฉพาะ Role `Technician` และ `Admin`)
- **Role Gating (`lib/services/auth_service.dart`):** เพิ่ม `AuthService.hasTechnicianRole(roles)` และ `AuthService.isTechnician()` จำกัดโหมดลงเวลาช่างเฉพาะบัญชีที่มี Role `Technician` หรือ `Admin` เท่านั้น (Role อื่นยังใช้หน้า Attendance เดิม 100%)
- **Local EMS Bridge & Zero DB Migration (`.tools/ems_local_server.js`):** ใช้ตารางที่มีอยู่แล้วใน `cirrus_02` (`hr.work_assignments`, `operations.work_orders`, `operations.scheduled_jobs`, `hr.work_sessions`, `hr.device_scans`) โดยไม่ต้องสร้างตารางใหม่ เพิ่ม 3 endpoints ที่ตรวจสิทธิ์ Role `Technician` / `Admin` และกรองเฉพาะงานที่มอบหมายให้ผู้ใช้นั้น (`user_id = me`):
  - `GET /api/v1/ems/technician/my-jobs` (ดึงเฉพาะ Job Code ของตัวเอง + session วันนี้ + ช่วงที่ลงเวลาแล้ว)
  - `POST /api/v1/ems/technician/check-in` (ตรวจสิทธิ์ความเป็นเจ้าของ Job + เปิด `hr.work_sessions` พร้อม GPS/รูป + ซิงก์ `morning_in`/`afternoon_in` ลง `hr.device_scans`)
  - `POST /api/v1/ems/technician/check-out` (ปิด `hr.work_sessions` + คำนวณ `duration_minutes` + เก็บ GPS/รูป/สถานะงาน + ซิงก์ `lunch_out`/`leave` ลง `hr.device_scans`)
  - Seed ตัวอย่างงานที่มอบหมายให้บัญชีช่าง `Touch` (`JOB-2611-101`, `JOB-2611-102`) และบัญชี `Admin` (`JOB-2611-201`, `JOB-2611-202`) แยกของใครของมันสำหรับทดสอบ
- **Flutter Service & UI (`lib/services/technician_service.dart`, `lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`):**
  - แสดงป้าย badge **`TECHNICIAN / โหมดช่าง / JURUTEKNIK`** บนหัวการ์ด `AmbientPanel` ของหน้า Attendance เฉพาะบัญชีช่าง
  - การ์ดเลือก **MY JOB CODE** (แสดงเฉพาะงานของตัวเอง) → เลือก Job Code เพื่อปลดล็อกปุ่ม Check In (ถ่ายรูป + อัปโหลด + เก็บ GPS) → ช่วงเที่ยง/เย็นกด Check Out เลือกได้ทั้ง **พักเที่ยง (`lunch_out`)** หรือ **ออกงานเย็น (`leave`)** พร้อมสถานะงาน (`In Progress` / `Completed`) → บ่ายเข้างานต่อ Job เดิมหรือเปลี่ยน Job ได้ → แสดงประวัติ Job วันนี้และพิกัด GPS ในการ์ด Today's Activity
- **Tests & Docs:** เพิ่ม `test/technician_attendance_test.dart` (4 ข้อ ครอบคลุม Role gating, เลือก Job Code ของตัวเอง, และ Check Out พักเที่ยง/ออกงานเย็น) พร้อมอัปเดต `README.md`, `PROJECT_STRUCTURE.md` และ `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 27) — ขัดเกลาสัดส่วนตัวอักษร ไอคอน และแสงสมมาตรหน้า Profile
- เพิ่มโหมด `AmbientPanel(centered: true)` ใน `lib/widgets/ambient_panel.dart` (Deep Navy ไล่เฉดบน-ล่าง + แสง radial glow สี Turquoise และวงแหวนบางสมมาตรตรงกลางหลัง Avatar `J`) และเปิดใช้งานบนหน้า Profile (`lib/screens/profile_screen.dart`) เพื่อให้สายตาเห็นความสมดุลกึ่งกลางเป๊ะ โดยคงลายคลื่นด้านขวาเดิมไว้สำหรับหน้า Attendance/Login
- ปรับสัดส่วนข้อมูลใน `Account & Employment` (`lib/screens/profile_screen.dart`): ลดขนาด `Employee Code` และ `Phone` จาก `21pt → 16pt` และลด `User ID` จาก `15pt → 13pt` ให้สมดุลกับป้ายชื่อและขนาดตัวอักษรทั้งหน้า
- ครอบไอคอนหน้า `Settings` ในการ์ด `General` ด้วยกรอบสี่เหลี่ยมโค้งพื้น Teal อ่อนชุดเดียวกับ `Account & Employment`
- ปรับชื่อพนักงานบน `AmbientPanel` ให้รองรับชื่อยาว (`maxLines: 2`, `TextOverflow.ellipsis`) ขนาด `28pt` (EN) / `24pt` (TH) และกระชับระยะห่างแนวตั้ง (`padding` / `SizedBox`) ให้ปุ่ม `Log Out` หายใจโล่งขึ้นเหนือ Bottom Nav
- ตรวจ `README.md` แล้ว (ภาพรวมหน้า Profile ตรงกับโค้ดล่าสุดแล้ว ไม่ต้องแก้เพิ่ม); `flutter analyze` 0 error / 0 warning (เฉพาะ SDK deprecation info); `flutter test test/ui_refresh_test.dart test/settings_screen_test.dart` ผ่านครบ 17/17 ข้อ และติดตั้ง `app-profile.apk` ลง Emulator แล้ว

### 25 พฤศจิกายน 2026 (รอบ 26) — ปรับหน้า Profile

- สร้างและติดตั้ง Profile APK บน Pixel 10 Pro XL API 35 ตรวจหน้า Profile ธีม Cirrus Signature ภาษาอังกฤษจากภาพก่อนและหลังที่ `.oil-ui/screenshots/profile-before-hero.png` และ `.oil-ui/screenshots/profile-after-hero.png` ยืนยันการจัดกึ่งกลางและลำดับข้อมูลบนเครื่องจำลอง
- การ์ดแสดงตัวพนักงานใช้ `AmbientPanel` ร่วมกับ Attendance วางอักษรย่อ ชื่อ อีเมล และป้ายบทบาทกึ่งกลาง ชื่อขนาด 30 logical pixels อีเมลยังเลือกคัดลอกได้
- ส่วน Account & Employment เรียงรหัสพนักงาน เบอร์โทร และ User ID ตามลำดับ ข้อมูลสองแถวแรกใช้ขนาด 21 และ User ID ใช้ขนาด 15 ปุ่มคัดลอกมีพื้นที่แตะอย่างน้อย 48 × 48 logical pixels
- ตรวจและปรับ README.md และ DESIGN.md ตามหน้าจอที่แก้ ชุดทดสอบเต็มรอบสุดท้ายผ่าน 140 ข้อ ข้ามชุดจับภาพที่ต้องเปิดด้วยตัวแปรเฉพาะ 1 ข้อ Analyzer ของหน้า Profile พบเฉพาะ SDK deprecation 1 รายการ ผลตรวจทั้งโปรเจกต์ก่อนปรับการจัดกึ่งกลางพบ info 57 รายการ (SDK deprecation 51 และ lint ด้านรูปแบบ 6) ไม่มี warning หรือ error

### 25 พฤศจิกายน 2026 (รอบ 25) — เพิ่มปุ่ม `Switch Account` เหนือ Log Out + Micro-Animations 60fps
- **Switch Account 5 วัน (`lib/services/auth_service.dart`, `lib/screens/profile_screen.dart`, `lib/screens/login_screen.dart`):**
  - บันทึกรายชื่อบัญชีที่เคยเข้าใช้งานบนเครื่องสูงสุด 6 บัญชี (`ems.recentAccounts`, ไม่เก็บรหัสผ่าน): หากสลับกลับมาภายใน **5 วัน** (`switchSessionMaxAge`) สลับเข้า `MainShell` ได้ทันทีโดยไม่ต้องกรอกรหัสผ่านใหม่
  - หากบัญชีนั้นไม่ได้ใช้งานเกิน **5 วัน** (หรือเคยกด `Log Out`) จะพาไปหน้า `LoginScreen(lockedAccount: ...)` ซึ่ง **ซ่อนช่องกรอก Username** แล้วแสดงการ์ดระบุชัดเจนว่า **`กำลังใส่รหัสผ่านของบัญชี <ชื่อ> (<username>)`** ให้พิมพ์เฉพาะรหัสผ่าน (พร้อมปุ่ม `เปลี่ยนไปใช้บัญชีอื่น`)
- **Subtle 60fps Micro-Animations:**
  - `PayWalletCard`: เฟดสลับนุ่มๆ (`AnimatedSwitcher` 150ms) เมื่อแตะปุ่มรูปตา 👁️ ซ่อน/แสดงยอดเงิน
  - `TimeActionButton`: แอนิเมชันยุบตัวเบาๆ (`AnimatedScale` 0.965, 90ms) ตอนนิ้วกดปุ่ม Check In
  - `EarningsTrialTab`: แอนิเมชันสไลด์ + เฟด (`AnimatedSwitcher` 180ms) ตอนเปลี่ยนเดือน `<` / `>`

### 25 พฤศจิกายน 2026 (รอบ 24) — ชุดกัน Human Error + ยกระดับ QoL รอบแอป
- **กัน Human Error (`lib/screens/payroll_management_screen.dart` & `lib/screens/pay_calculator_screen.dart`):**
  - เพิ่ม Dialog ยืนยันก่อนลบรายการหักออกจากฐานข้อมูล, ล็อกเปอร์เซ็นต์ไม่เกิน `0–100%`, เตือนเมื่อเพิ่มรายการซ้ำ, แสดงข้อความ error ชัดใต้ช่องกรอก, เตือนเมื่อกดย้อนกลับทั้งที่ยังไม่ได้กด `Save rate`, และเตือนยืนยันเมื่อกรอกเรทต่อชั่วโมงสูงผิดปกติ (`> 5,000 บาท/ชม.`)
  - ล็อกช่อง `Minutes` ใน `PayCalculatorScreen` ให้อัตโนมัติไม่เกิน `59`
- **QoL & Performance รอบแอป:**
  - **Check In Pulse (`lib/widgets/time_action_button.dart`):** เปลี่ยนจาก `Opacity` เป็น alpha บน `Border.all` โดยตรง ตัด `saveLayer` ทิ้งเป็น 0 ลดโหลด GPU บน Emulator/มือถือ
  - **ซ่อน/แสดงยอดเงิน (`lib/widgets/pay_wallet_card.dart`):** เพิ่มปุ่มไอคอนรูปตา 👁️ บนการ์ดค่าแรง สลับแสดง `THB ••••••` ได้ทันที
  - **Payroll Management (`lib/screens/payroll_management_screen.dart`):** เพิ่มช่องค้นหาพนักงาน (`Search`) และการ์ด **Live Net Preview (240 ชม.)** แสดงยอดก่อนหัก/หักรวม/ยอดสุทธิสดๆ
  - **Local Leave (`lib/screens/leave_trial_tab.dart`):** เพิ่มปุ่มลัดเหตุผลการลา (`Quick Reason Chips`) 3 แบบ และป้ายเตือนเมื่อเลือกวันลาย้อนหลัง
  - **Profile & Attendance (`lib/screens/profile_screen.dart`, `lib/screens/attendance_screen.dart`):** เพิ่มปุ่มแตะคัดลอก (`Copy`) ข้างข้อมูลสำคัญพร้อม Toast แจ้งเตือน และเพิ่ม **Dialog ยืนยันก่อนออกจากระบบครบทั้ง 2 จุด** (ปุ่ม `Log Out` ใน Profile และเมนู `Sign out` มุมขวาบนหน้า Attendance พร้อมเตือนสีแดงพิเศษหากมีรายการลงเวลาค้างส่งอยู่)
  - **Appearance (`lib/screens/appearance_settings_screen.dart`, `lib/services/theme_service.dart`, `lib/main.dart`):** เพิ่มการปรับขนาดตัวอักษร (`Text Size`: เล็ก/ปกติ/ใหญ่) และสวิตช์เปิด-ปิด `Haptic Feedback`

### 25 พฤศจิกายน 2026 (รอบ 23) — Auto-Refresh History/Pay หลังลงเวลา + เพิ่มภาษาที่ 3 `Bahasa Melayu (MS)`
- **Auto-Refresh ไม่ต้องกดรีเฟรชเอง:** เพิ่ม `AttendanceService.attendanceUpdatedNotifier` ใน `lib/services/attendance_service.dart` ให้แจ้งเตือนทุกครั้งที่ส่ง Check-in / Check-out (หรือ Retry) สำเร็จ โดย `lib/screens/history_screen.dart` และ `lib/screens/earnings_trial_tab.dart` ฟัง notifier นี้เพื่อรีโหลดประวัติสแกนและยอดค่าแรงอัตโนมัติทันที
- **เพิ่มภาษาที่ 3 — มาเลเซีย (`Bahasa Melayu / MS`):** เพิ่ม `AppLanguage.ms` ใน `lib/services/language_service.dart`, พจนานุกรมคำแปล + รูปแบบวันที่/เดือน/เวลาภาษามาเลย์ครบทุกหน้าใน `lib/l10n/app_strings.dart`, และการ์ดตัวเลือก `MS · Bahasa Melayu` ใน `lib/screens/language_settings_screen.dart`
- อัปเดต `test/language_settings_test.dart`, `README.md` และ `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 22) — แก้ Check Constraint ตอนส่ง Check-in ใน Local EMS Bridge
- แก้ `.tools/ems_local_server.js`: เปลี่ยนค่า `INSERT INTO hr.device_scans` จาก `flag = 'normal', source = 'mobile_app'` เป็น `flag = NULL, source = 'app'` ให้ตรงกับ check constraints จริงของ `cirrus_02` (`chk_device_scans_flag` และ `chk_device_scans_source`) ทำให้กด Check-in พร้อมรูปและพิกัด GPS ผ่าน 100%

### 25 พฤศจิกายน 2026 (รอบ 21) — แก้จังหวะเปลี่ยนหน้าจาก Splash เข้าแอปให้สมูท (Seamless Cross-Fade + Scale)
- อัปเดต `lib/widgets/session_transition.dart`: เพิ่ม `splashRevealTransition` (420ms `FadeTransition` + `ScaleTransition 0.965 → 1.0`, `Curves.easeOutCubic`) โดยไม่วาง `ColoredBox` สีขาวทึบทับหน้า Splash สีกรมท่า ทำให้เปลี่ยนจาก Splash เข้า `MainShell` / `LoginScreen` ได้สมูทไร้รอยตัด
- อัปเดต `lib/screens/splash_screen.dart`: เริ่ม `_introController.forward()` หลังเฟรมแรกพร้อม (`addPostFrameCallback`) เพื่อให้แอนิเมชันเปิดแอปแสดงครบไม่โดนเฟรมเปิดเครื่องกลืน และเปลี่ยนมาใช้ `splashRevealTransition`

### 25 พฤศจิกายน 2026 (รอบ 20) — เมนู `Appearance` (App Theme + ปรับแต่งสีบัตร `PayWalletCard` 5 แบบ)
- อัปเดต `lib/services/theme_service.dart`: เพิ่ม `PayCardStyle` 5 เฉดสีพรีเมียม (`Cirrus Navy`, `Obsidian Gold`, `Emerald Slate`, `Midnight Indigo`, `Royal Burgundy`) พร้อม `payCardStyleNotifier`, `setPayCardStyle(...)` และ persist ลง `SharedPreferences` คีย์ `ems.payCardStyle`
- อัปเดต `lib/widgets/pay_wallet_card.dart`: ฟัง `ThemeService.payCardStyleNotifier` เพื่อสลับสีไล่เฉด, เงา และสีตัวเลขยอดเงินของบัตรค่าแรงแบบ real-time ด้วย `AnimatedContainer`
- สร้าง `lib/screens/appearance_settings_screen.dart` (`AppearanceSettingsScreen` + `PayCardStyleScreen`): จัดกลุ่ม **App Theme** และ **Pay Card Style** ไว้ใต้เมนู **Settings → Appearance (รูปลักษณ์)** โดยหน้า **Pay Card Style** แสดงรูปบัตร `PayWalletCard` จริงด้านบน (แตะพลิก 3D ได้) และแถววงกลมสี 5 แบบด้านล่าง แตะเปลี่ยนสีสดทันทีพร้อม Haptic Feedback
- อัปเดต `lib/screens/settings_screen.dart` และ `test/settings_screen_test.dart` (เพิ่มเคสทดสอบ `Appearance` + `PayCardStyleScreen`); อัปเดต `PROJECT_STRUCTURE.md`, `README.md`, `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 19) — แอนิเมชันคลื่นกระเพื่อมปุ่ม Check In (`TimeActionButton`)
- อัปเดต `lib/widgets/time_action_button.dart`: เพิ่มแอนิเมชันวงคลื่นสี Turquoise กระเพื่อมเบาๆ (`0.96 → 1.15`, รอบละ 2.2 วินาที) พร้อม halo breathing (`1.0 → 1.025`) เฉพาะตอนที่ช่วงเวลาเปิดให้ลงเวลา (`enabled && !loading`) ครอบด้วย `RepaintBoundary` เพื่อคงความลื่น 60fps และหยุดอัตโนมัติในโหมดลดการเคลื่อนไหว (Reduced Motion) หรือขณะรัน widget tests

### 25 พฤศจิกายน 2026 (รอบ 18) — แบบฟอร์ม PDF ใบลา 2 ภาษา (แบบฟอร์มไทยทางการ + English Form) พร้อมเติมอัตโนมัติ `เรียน หัวหน้าฝ่ายทรัพยากรบุคคล`
- อัปเดต `lib/services/leave_pdf_builder.dart`: เพิ่ม `LeavePdfLanguage { th, en }` และแยกเทมเพลต PDF 2 แบบ:
  - **แบบฟอร์มไทย (`LeavePdfLanguage.th`):** ใช้ฟอนต์ **TH Sarabun PSK** (`THSarabunPSK-Regular.ttf` / `Bold.ttf`) ขนาดมาตรฐานราชการไทย (หัวข้อ 21pt, เนื้อหา 16pt) จัดโครงตามแบบฟอร์มใบลาทางการไทย (หัวเรื่อง `แบบฟอร์มใบลา` + โลโก้ `CIRRUS GROUP` ใน `lib/assets/cirrus_group_logo.png`, เขียนที่ **`Cirrus Marine Co.,Ltd`** / วันที่ พ.ศ. ชิดแนวตรงกัน, `เรื่อง ขออนุญาตลาหยุดงาน`, เติมอัตโนมัติ **`เรียน หัวหน้าฝ่ายทรัพยากรบุคคล`**, จัดคอลัมน์ 2 แถวตรงกัน: `ข้าพเจ้า / ตำแหน่ง` และ `แผนก / รหัสพนักงาน`, ช่องติ๊กประเภทลา + `เนื่องจาก` แนวนอนเต็มบรรทัด, ตั้งแต่วันที่–ถึงวันที่–รวมเวลา กึ่งกลางเส้นประ, ขอแสดงความนับถือ/ลงชื่อ, ความคิดเห็นของฝ่ายทรัพยากรบุคคลเส้นประเต็มหน้ากระดาษ + ลงชื่อ/วันที่)
  - **แบบฟอร์มอังกฤษ (`LeavePdfLanguage.en`):** ปรับโครงเอกสารทางการแบบเดียวกับแบบฟอร์มไทย (A4, โลโก้ Cirrus + `LEAVE REQUEST FORM` ไม่มีป้าย Draft, `Location: Cirrus Marine Co.,Ltd`, `Date`, `Subject: Request for Leave of Absence`, `To: HR Manager`, แถวคู่ `Name / Position` และ `Department / Employee ID`, ช่องติ๊ก `Leave Type`, `Reason`, `From / To / Total`, `Sincerely yours`, `Human Resources Comments`, และ `Signature / Date`)
- อัปเดต `lib/screens/leave_trial_tab.dart`: ยกระดับ `_LeavePdfPreview` เป็น `StatefulWidget` เพิ่มแถบปุ่มสลับ **`แบบฟอร์มไทย (TH)` | `English Form (EN)`** ด้านบนหน้า Preview เพื่อดูตัวอย่างสลับภาษาสดๆ ล็อกขนาดกระดาษ A4, เพิ่มปุ่ม **Print PDF** (`Printing.layoutPdf`) คู่กับ **Download PDF** และ **Share PDF**, ตั้งชื่อไฟล์เป็น **`ใบลา_<รหัสพนักงาน>.pdf`** (และ `ใบลา_<รหัสพนักงาน>_EN.pdf` สำหรับภาษาอังกฤษ), ปรับข้อความใบลาซ้อนวันให้ตัด `Bad state:` ออก และตั้ง `SnackBar` หลังบันทึกใบลาให้ปิดเองใน 3 วินาที (`persist: false`)
- เพิ่ม unit tests ใน `test/leave_pdf_builder_test.dart` (รวม 5 tests ครอบคลุมทั้งแบบฟอร์มไทย/อังกฤษ, ข้อมูลว่าง, ยกเลิก และเหตุผลยาว 1,000 ตัวอักษร) พร้อมอัปเดต `TASK_STATUS.md`, `PROJECT_STRUCTURE.md` และ `README.md`

### 25 พฤศจิกายน 2026 (รอบ 17) — ระบบจัดการค่าแรงรายชั่วโมงและรายการหัก (ค่าที่พัก / ประกันสังคม / ค่าประกันงาน) + RBAC (HR / Admin / Accountant)
- **Local EMS Bridge & PostgreSQL (`cirrus_02`):** อัปเดต `.tools/ems_local_server.js` ให้สร้างตาราง `hr.employee_payroll_items` อัตโนมัติ, seed รายการมาตรฐาน 3 ตัวลง `hr.payroll_components` (`ACCOMMODATION`, `SOCIAL_SECURITY`, `WORK_INSURANCE`), และเพิ่ม API endpoints: `GET /payroll/my-config`, `GET/POST/DELETE /payroll/components`, `GET /payroll/employees`, `PATCH /payroll/employees/:id/rate`, `POST /payroll/employees/:id/items`, `PATCH/DELETE /payroll/items/:itemId` พร้อมตรวจสิทธิ์ RBAC (`Admin`, `HR Officer`, `Accountant`, `Owner` หรือ `payroll.create/update/delete`)
- **Models & Services:** เพิ่ม `PaySettings.fromHourlyRate`, `PayrollAdjustmentItem` (รองรับทั้งยอดบาทคงที่และ `%` พร้อม `maxCap`), `PayrollNetSummary` ใน `lib/models/payroll_calculator.dart`; เพิ่ม `getSavedRoles()`, `getSavedPermissions()`, `hasPayrollManageAccess()`, `canManagePayroll()` ใน `lib/services/auth_service.dart`; สร้าง `lib/services/payroll_service.dart`
- **UI & Screens:** สร้าง `lib/screens/payroll_management_screen.dart` สำหรับเพิ่ม/แก้/เปิด-ปิด/ลบเรทต่อชั่วโมงและรายการหักของพนักงานแต่ละคน พร้อมปุ่มลัด 3 รายการมาตรฐาน; วางเมนู **Payroll & Deductions** ไว้ใน `Profile > Settings > MANAGEMENT` (`lib/screens/settings_screen.dart`, แสดงเฉพาะผู้มีสิทธิ์); อัปเดต `lib/screens/earnings_trial_tab.dart` ให้รองรับเรทต่อชั่วโมงตรงและแสดงการ์ด `_PayrollDeductionsCard` (สรุปค่าแรงก่อนหัก - รายการหัก = ยอดสุทธิโดยประมาณ) โดยไม่วางการ์ดจัดการซ้ำในหน้า Pay Estimate และคงหน้า `PayCalculatorScreen` ไว้เหมือนเดิม
- **การตรวจ GPS:** ยืนยันว่าแอปมีระบบ GPS one-shot อยู่แล้ว (`lib/services/location_service.dart` via `geolocator`) และในฐานข้อมูล `cirrus_02` (`hr.device_scans`) มีข้อมูลพิกัดจริงจากแอปบันทึกอยู่แล้ว 14 รายการ
- **Tests & Docs:** เพิ่ม `test/payroll_management_test.dart` (4 tests ผ่านครบ), อัปเดต `TASK_STATUS.md`, `PROJECT_STRUCTURE.md`, `README.md` และ `AGENTS.md`

### 25 พฤศจิกายน 2026 (รอบ 16) — ปรับสูตรประมาณการค่าแรงตามฐานเงินเดือน (เงินเดือน ÷ 30 ÷ 8) + หน้าเสริม Pay Simulator
- อัปเดต `lib/models/payroll_calculator.dart`: เพิ่ม `PaySettings.fromMonthlySalary(...)` (`เงินเดือน ÷ 30 วัน ÷ 8 ชม.`) และ `PaySettings.forEmployeeSalary(...)` (ใช้ฐานเงินเดือนจริงจาก `/auth/me` เมื่อมีค่า > 0 และ fallback ไปใช้อัตราทดลอง `300 บาท / 8 ชม.` เมื่อเป็น `NULL` โดยไม่แก้ Backend/API)
- อัปเดต `lib/screens/earnings_trial_tab.dart`: แสดงอัตราค่าแรงจากฐานเงินเดือนจริง + สมการ 2 ขั้นใน **How this is calculated**, คืนปุ่ม **Refresh** ให้เต็มขนาด 40px และวางการ์ดเมนู **Pay Simulator / คำนวณค่าแรงเอง** (`Key('open-pay-calculator')`) ไว้ 1 แถวใต้การ์ด How this is calculated
- สร้างหน้าเสริม `lib/screens/pay_calculator_screen.dart` (`PayCalculatorScreen`): จำลองการคำนวณค่าแรงฝั่งแอป 100% ตามสูตรฐานเงินเดือนมาตรฐาน `8 ชม./วัน` (ปรับฐานเงินเดือน, วันฐาน `30 / 26 / 22` วัน และชั่วโมง/นาทีที่ทำจริง พร้อมปุ่มลัด `+8 ชม.`, `เต็มเดือน (วันฐาน × 8 ชม.)` ที่ได้เงินเดือนเต็มเป๊ะและ auto-sync ชั่วโมงเมื่อสลับวันฐานขณะอยู่โหมดเต็มเดือน, และปุ่ม `เดือนนี้`)
- ติดตั้ง Official Skills สำหรับ AI Agent (`flutter/skills` และ `dart-lang/skills`) ลงใน `.agents/skills/` เฉพาะโปรเจกต์นี้ (ไม่กระทบ `pubspec.yaml` หรือตัวแอป)
- เพิ่ม `test/pay_calculator_screen_test.dart` และอัปเดต `test/work_trial_screen_test.dart`; อัปเดต `PROJECT_STRUCTURE.md` (ตรวจ `README.md` แล้ว)

### 24 พฤศจิกายน 2026 (รอบ 15) — Animated Welcome Splash Screen ธีม Cirrus (1.25 วิ)
- ยกระดับ `lib/screens/splash_screen.dart` เป็นแอนิเมชันเปิดแอป 3 จังหวะ (1.25 วินาที, 60fps ผ่าน `AnimationController` + `RepaintBoundary`): พื้นหลัง Deep Navy radial glow, โลโก้ Cirrus เด้งพร้อมวงแหวนแสง Turquoise แผ่ระลอก, ชื่อแบรนด์ + เส้นเน้น Turquoise ขยายจากกลาง + คำโปรย 2 ภาษา และแถบโหลด `LinearProgressIndicator` ก่อนเฟดเข้าหน้า `MainShell` หรือ `LoginScreen`
- กำหนด `minDisplayDuration: Duration(milliseconds: 1250)` ใน `lib/main.dart` (คงค่าเริ่มต้น `Duration.zero` ใน `SplashScreen` เพื่อให้ `test/splash_screen_test.dart` ผ่านครบโดยไม่ต้องแก้ test และข้ามหน่วงอัตโนมัติในโหมด reduced motion)
- ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 24 พฤศจิกายน 2026 (รอบ 14) — ยกระดับ UX/UI, Layout, Micro-interactions และ Lazy 60 FPS
- สร้าง `lib/widgets/shimmer_box.dart` (`ShimmerBox` / `ShimmerCardSkeleton`) สำหรับแสดง skeleton loading แทนวงกลมหมุนในหน้า History และ Profile (รองรับ reduced motion)
- เพิ่ม **Pull-to-Refresh (`RefreshIndicator`)** ในหน้า `Attendance`, `History`, `Pay estimate` และ `Profile`
- เพิ่ม **Haptic Feedback** ตอนสลับแท็บ (`AppBottomNav`), พลิกการ์ดค่าแรง 3D (`PayWalletCard`), กดลงเวลา (`TimeActionButton`) และเลือกธีม/ภาษา (`ThemeSettingsScreen`, `LanguageSettingsScreen`) พร้อม **Animated Number Roll** บนยอดประมาณการค่าแรง
- ยกระดับ `lib/screens/history_screen.dart`: เปลี่ยนเป็น `CustomScrollView` + `SliverList.builder` (lazy rendering), precompute ข้อมูลต่อวัน (`_DailyScanSummary`) ครั้งเดียวตอนโหลดสแกน, ย่อปุ่ม `Recalculate` เป็น pill กะทัดรัด และย่อแถบ empty summary ให้กระชับ
- ยกระดับ `lib/screens/profile_screen.dart`: รวม Phone + User ID + Employee Code เป็นการ์ดเดียว (`Account & Employment`) ให้เห็นปุ่ม `Settings` และ `Log Out` ชัดขึ้น และแสดงทั้งธีมและภาษาใน subtitle ของ `Settings`
- แก้ contrast ในโหมดมืด (`Obsidian Black`) ของ TabBar ใน `WorkTrialScreen` และ filter pills ใน `LeaveDraftsScreen` ให้ใช้ `AppColors.onNeutral` แทน `Colors.white`
- ปรับลำดับความเด่นการ์ด `_WorkingHoursCard` ใน `lib/screens/history_screen.dart`: ดัน **`Hours Used for Pay`** (`ชั่วโมงที่ใช้คำนวณค่าแรง`) ขึ้นด้านบนด้วยฟอนต์ใหญ่เด่น 38px สี Turquoise และลดขนาด **`Total Working Hours`** (`ชั่วโมงทำงานรวม`) ลงมาเป็นฟอนต์รอง 20px ด้านล่าง พร้อมล็อกแนวคอลัมน์ไอคอน (46px) ให้ตรงกันทั้งสองแถว
- ปรับหน้า `lib/screens/language_settings_screen.dart` ให้มินิมอลชิดบนใต้ AppBar เหลือเฉพาะป้าย `EN`/`TH` + ชื่อภาษา (`English` / `ภาษาไทย`) + ป้าย `ACTIVE` (ตัดชื่อฟอนต์และกล่องตัวอย่างออก)
- เพิ่มจังหวะ loading นุ่มนวลในปุ่ม (`Signing in…` / `กำลังเข้าสู่ระบบ…` และ `Signing out…` / `กำลังออกจากระบบ…`) ขั้นต่ำ 700ms + เฟด 260ms + Haptic Feedback ก่อนเปลี่ยนหน้า Login ↔ MainShell ใน `lib/screens/login_screen.dart`, `lib/screens/profile_screen.dart`, `lib/widgets/primary_cta_button.dart` และ `lib/widgets/session_transition.dart` (ข้ามการหน่วงอัตโนมัติเมื่อเปิด reduced motion)
- ผลตรวจ: `flutter analyze` 12 ไฟล์ 0 error/warning, `flutter test` 6 ไฟล์รวม 31 tests ผ่านครบ ✅, Build `--profile` APK (AOT) และติดตั้งลง `emulator-5554` สำเร็จ; อัปเดต `PROJECT_STRUCTURE.md` (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 13) — Optimize ประสิทธิภาพการเรนเดอร์ 60 FPS (ไม่กระทบดีไซน์และ Backend)
- `lib/widgets/ambient_panel.dart`: ครอบ `RepaintBoundary` รอบพื้นหลัง gradient + `_SculptedBackdrop` (`MaskFilter.blur`) และส่งสีธีมเข้า painter เพื่อ cache texture บน GPU ครั้งเดียว
- `lib/widgets/live_clock.dart`: ครอบ `RepaintBoundary` รอบนาฬิกาที่อัปเดตทุก 1 วินาที เพื่อไม่ให้ดึง `AmbientPanel` ด้านหลัง repaint ตาม
- `lib/widgets/fade_slide_entry.dart`: เปลี่ยนจาก `Opacity` เป็น `FadeTransition` และคืน `widget.child` ตรงๆ ทันทีเมื่อแอนิเมชันจบ (`v >= 1.0`) ลด offscreen `saveLayer` บนทุกการ์ด
- `lib/widgets/app_bottom_nav.dart` และ `lib/widgets/pay_wallet_card.dart`: ครอบ `RepaintBoundary` แยก layer แอนิเมชัน bubble/notch และแอนิเมชันพลิกการ์ด 3D ออกจากหน้าจอหลัก
- `lib/screens/history_screen.dart`: memoize ผลจัดกลุ่มสแกนรายวัน (`_groupedScans`) ใน `_loadScans` แทนการ sort/group ใหม่ทุกครั้งที่ `build()`
- ผลตรวจ: `flutter analyze` 6 ไฟล์ 0 error/warning, `flutter test` 6 ไฟล์รวม 31 tests ผ่านครบ ✅, Build `--profile` APK (AOT) และติดตั้งลง `emulator-5554` สำเร็จ (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 12) — เพิ่มระบบสลับภาษา ไทย/อังกฤษ ใน Settings พร้อมฟอนต์ IBM Plex Sans Thai
- ดาวน์โหลดและติดตั้งฟอนต์ **IBM Plex Sans Thai** (Regular 400, Medium 500, SemiBold 600, Bold 700 + OFL license) ใน `assets/fonts/` และประกาศใน `pubspec.yaml` (คง `BebasNeue` สำหรับภาษาอังกฤษและคง `Sarabun` สำหรับ Leave PDF เดิม)
- สร้าง `lib/services/language_service.dart` (`AppLanguage.en` / `AppLanguage.th`, default เป็น `en`, persist ใน `SharedPreferences` คีย์ `ems.language`) และ `lib/l10n/app_strings.dart` (`AppStrings` แปลเฉพาะข้อความแสดงผล ไม่แตะค่าที่เก็บหรือส่ง Backend)
- สร้าง `lib/screens/language_settings_screen.dart` และเชื่อมต่อเข้ากับเมนู **Language** ใน `lib/screens/settings_screen.dart` (รูปแบบเดียวกับ `ThemeSettingsScreen` พร้อมแถบสถานะ `UPDATING` / `UPDATED` ใน AppBar)
- เชื่อม `LanguageService.languageNotifier` เข้ากับ `lib/main.dart`, `lib/theme/app_theme.dart` (สลับ `fontFamily` เป็น `IBMPlexSansThai` และปรับ `letterSpacing` เป็น 0 เมื่อใช้ภาษาไทย), `lib/screens/main_shell.dart`, `lib/widgets/app_bottom_nav.dart`, `lib/widgets/app_side_nav.dart` และแปลข้อความแสดงผลครบทุกหน้าหลัก (`Attendance`, `History`, `Earnings & Leave`, `PayWalletCard`, `Local Leave`, `All Leave Drafts`, `Profile`, `Settings`, `App Theme`, `Login`)
- เพิ่ม `test/language_settings_test.dart` (4 tests) — ผลตรวจ: `flutter analyze` 0 error / 0 warning (มีเฉพาะ SDK deprecation `info`), `flutter test` 6 ไฟล์รวม 31 tests ผ่านครบ ✅, Build Debug APK และติดตั้งลง `emulator-5554` สำเร็จ
- เก็บรายละเอียดภาษาไทยเพิ่ม: เปลี่ยนช่วง `leave` บนไทม์ไลน์เป็น **`เลิกงาน`**, เว้นวรรคคำทักทาย **`คุณ <ชื่อ>`**, ปรับวันเริ่มงานหลังการ์ด Pay เป็น **`06 ต.ค. 2026`** และปรับหน่วยชั่วโมงฝั่งแสดงผลใน History / Pay estimate เป็น **`ชม. น.`** (ไม่แตะสูตรคำนวณ); ตรวจ `flutter analyze` 0 error/warning, `flutter test` 20/20 ผ่าน, ติดตั้ง APK ลง `emulator-5554` แล้ว
- อัปเดต `README.md`, `DESIGN.md` และ `PROJECT_STRUCTURE.md`

### 24 พฤศจิกายน 2026 (รอบ 11) — แสดงแบบร่างใบลาล่าสุด 2 ใบใน Local leave + หน้าแยก All Leave Drafts
- สร้างหน้าแยก `lib/screens/leave_drafts_screen.dart` (`LeaveDraftsScreen`) แสดงแบบร่างใบลาทั้งหมดพร้อมตัวกรอง **`All` / `Active` / `Cancelled`** และรองรับเปิดดู PDF / ยกเลิกใบลาได้โดยตรง
- สร้างการ์ดแบบร่างแบบกระชับ `LeaveDraftCard` จับปุ่ม `View PDF` (ซ้าย) และ `Cancel draft` (ขวา) ให้อยู่แถวเดียวกัน ลดความสูงของการ์ดลงเกือบครึ่ง
- ปรับ `lib/screens/leave_trial_tab.dart` ให้แสดงเฉพาะ **2 ใบล่าสุด** ใต้ฟอร์ม พร้อมปุ่ม `View all (N)` เปิดไปหน้า `LeaveDraftsScreen` และรีเฟรชรายการอัตโนมัติเมื่อกดย้อนกลับ
- เพิ่ม widget test ใน `test/work_trial_screen_test.dart`; อัปเดต `DESIGN.md` และ `PROJECT_STRUCTURE.md` (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 10) — ปรับหน้า History (Deep Navy Hero Card, ตัดชั่วโมงซ้ำ, แสดงเวลาไทย +07:00)
- เปลี่ยนการ์ดสรุปชั่วโมงบนสุด (`_WorkingHoursCard`) ใน `lib/screens/history_screen.dart` เป็น Deep Navy `AmbientPanel` (ตัวเลข `Total Working Hours` สีขาว, `Hours Used for Pay` สี Turquoise) ให้เข้าชุดกับหน้า Attendance และ Pay Wallet Card
- เปลี่ยนป้ายมุมขวาบนในการ์ดรายวัน (`_DailyScanRow`) จากตัวเลขชั่วโมงที่ซ้ำกับคอลัมน์ `WORKING HOURS` เป็นป้ายจำนวนสแกน (`2 scans` / `4 scans`) พร้อมไอคอน fingerprint
- ปรับ `_formatDeviceLocalTime` ให้แสดงเวลาไทย Bangkok `+07:00` เพื่อให้เวลาสแกนตรงกับเวลาทำงานจริงแม้เครื่องจำลองตั้ง timezone เป็น UTC
- ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน; อัปเดต `DESIGN.md`

### 24 พฤศจิกายน 2026 (รอบ 9) — เพิ่มเส้นสีความคืบหน้า (Progress Track) บนไทม์ไลน์ 4 ช่วงหน้า Attendance
- เปลี่ยนเส้นเชื่อมไทม์ไลน์ 4 ช่วงใน `lib/screens/attendance_screen.dart` จากเส้นเทา 1px เป็นแถบ progress หนา 3px ที่เปลี่ยนสีตามสถานะจริง (`AppColors.success` สำหรับช่วงที่บันทึกแล้ว, `AppColors.secondary` สำหรับเส้นที่นำเข้าสู่ช่วงที่เปิดอยู่, muted navy สำหรับช่วงที่ผ่านแล้ว และ `AppColors.cardBorder` สำหรับช่วงที่ยังไม่ถึง) พร้อมเพิ่มขอบและ glow อ่อนที่จุดปัจจุบัน
- ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน

### 24 พฤศจิกายน 2026 (รอบ 8) — แสดง Base Salary + ข้อมูลการจ้างงาน (ชุดที่ 2) บนหลังการ์ด PayWalletCard
- ปรับหลังการ์ด `PayWalletCard` แสดง 4 ช่องจริงจาก `cirrus_02`: **`BASE SALARY`** (`core.employees.salary` หรือ `NOT SET`), **`DEPARTMENT`**, **`EMPLOYMENT`**, และ **`START DATE`** (`06 OCT 2026`) โดยยังไม่เปลี่ยนสูตรคำนวณทดลอง 300 บาท/8 ชม. ด้านหน้าบัตร
- เพิ่ม `e.salary` ใน response ของ `.tools/ems_local_server.js` (`/auth/login`, `/auth/me`) และให้ `earnings_trial_tab.dart` ดึง `AuthService.fetchMe()` แบบ silent หาก cache ยังไม่มีฟิลด์ `salary`
- อัปเดต `test/work_trial_screen_test.dart` และ `DESIGN.md` (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 7) — ปรับหน้า Attendance (Deep Navy Clock Hero + ปุ่มวงกลมลอยมีมิติ) และรีเซ็ตหน้าบัตร Pay เมื่อสลับแท็บ
- ปรับ `lib/widgets/time_action_button.dart`: ปลดปล่อยปุ่มวงกลม Check In ออกจากการ์ดสี่เหลี่ยมขาว ย่อสัดส่วนเป็น 172–202px พร้อมวงแหวนรัศมีซ้อน 2 ชั้น (concentric halo ring), ไล่เฉดสี Turquoise/Teal และเงา 3 มิติ พร้อม pill hint ด้านล่าง
- ปรับ `lib/screens/attendance_screen.dart`: เพิ่มการ์ดนาฬิกา Deep Navy (`AmbientPanel`) ด้านบนรวม Greeting (แก้เป็นเวลาไทย `UTC+7`), วันที่, ชิปสถานะรอบ และนาฬิกา Live Clock ขนาดใหญ่ (34px); รวมไทม์ไลน์ 4 ช่วงกับ Today's Activity ไว้ในการ์ดเดียว
- เพิ่ม `PayWalletCard.resetAllToFront()` ใน `lib/widgets/pay_wallet_card.dart` และเรียกจาก `MainShell._selectTab` กับ `WorkTrialScreen._onTabChanged` เพื่อให้การ์ดเงินเดือนพลิกกลับมาด้านหน้าอัตโนมัติทุกครั้งที่สลับแท็บไปหน้าอื่นแล้วกลับมา
- เพิ่ม widget test ตรวจการรีเซ็ตหน้าบัตรใน `test/work_trial_screen_test.dart`; อัปเดต `DESIGN.md` (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 6) — แยกข้อมูลหลังการ์ด PayWalletCard ไม่ให้ซ้ำกับช่องชั่วโมงด้านล่าง
- เปลี่ยนเนื้อหาหลังการ์ด `PayWalletCard` เป็น **Employee & Monthly Scan Status**: แสดง `DEPARTMENT`, `EMPLOYMENT`, `COUNTED DAYS` (`estimate.workDays`), `NEEDS REVIEW` (`estimate.issueDates.length`) และเกณฑ์ `CUTOFF 17:00 ICT · COMPLETE PAIRS ONLY` แทนการแสดงชั่วโมงและสมการซ้ำกับด้านล่าง
- ส่ง `department`, `employmentType`, `employmentStatus` จาก `AuthService.getSavedUser()` เข้า `PayWalletCard` ใน `earnings_trial_tab.dart`
- อัปเดต `test/work_trial_screen_test.dart` และ `DESIGN.md` (ตรวจ `README.md` แล้วภาพรวมไม่เปลี่ยน)

### 24 พฤศจิกายน 2026 (รอบ 5) — เพิ่มระยะเผื่อด้านล่างของหน้าแท็บไม่ให้ Bottom Nav บังเนื้อหาเมื่อเลื่อนสุด
- สาเหตุ: หลังเปิด `extendBody: true` บน `MainShell`, `appTabBottomPadding()` คืนค่าคงที่ 112px โดยไม่รวม system gesture inset (`MediaQuery.paddingOf(context).bottom`) ทำให้เมื่อเปิด `How this is calculated` แล้วเลื่อนลงสุด ปุ่ม `Scans need review` ยังโดนฟองลอยของ Bottom Nav บังขอบล่าง
- แก้ `appTabBottomPadding(context)` ใน `lib/theme/app_theme.dart` ให้บวก `MediaQuery.paddingOf(context).bottom + 24` เพื่อให้เลื่อนพ้นฟองลอยของ Bottom Nav ได้ครบทุกแท็บ

### 24 พฤศจิกายน 2026 (รอบ 4) — จัดวาง Verified hours & Bonus time เป็น 2-Column Metric Tiles และย่อแถว Wage/Refresh
- เปลี่ยนกล่องแสดง `Verified hours counted` และ `Bonus time after 17:00` ใต้ `PayWalletCard` เป็นการ์ด 2 คอลัมน์เคียงกัน (`_PayMetricTile`) พร้อมไอคอนวงกลมสี teal และตัวเลขใหญ่ขนาด 22px เต็มความกว้างรับกับการ์ดด้านบน
- จัดปุ่ม `Refresh` (pill outlined button) มาอยู่แถวเดียวชิดขวาคู่กับ `Fixed daily wage estimate` ลดความสูงของการ์ดให้เห็น `How this is calculated` ชัดเจนขึ้น
- อัปเดต `test/work_trial_screen_test.dart` และ `test/ui_refresh_test.dart` ให้ตรวจค่าจาก `verified-hours-tile` และ `bonus-time-tile`; ตรวจ `README.md` (ภาพรวมไม่เปลี่ยน) และอัปเดต `DESIGN.md`

### 24 พฤศจิกายน 2026 (รอบ 3) — ตัดปุ่ม Hide balance / Flip card และเลขบัตรจุดไขปลาออกจาก Pay Wallet Card
- นำปุ่ม `Hide balance` และ `Flip card` ใต้การ์ดออกทั้งหมด (ยังคงแตะที่ตัวการ์ดเพื่อพลิกหน้า-หลัง 3D ได้ตามปกติ)
- นำบรรทัดเลขบัตรจุด `•••• •••• •••• XXXX` ออก และย้ายรหัสพนักงานจริง (`EMP CODE`) ไปแสดงตรงๆ คู่กับชื่อพนักงานและช่วงเดือนแทน ไม่มีข้อมูลตกแต่งแบบเลขบัตรเครดิต
- อัปเดต widget test ใน `test/work_trial_screen_test.dart`, `README.md`, `DESIGN.md` และ `PROJECT_STRUCTURE.md`

### 24 พฤศจิกายน 2026 (รอบ 2) — ปรับหน้า Pay estimate เป็น Wallet Card พลิกหน้า-หลัง 3D
- สร้างวิดเจ็ตใหม่ `lib/widgets/pay_wallet_card.dart` แปลงแนวคิด Wallet Card ให้เข้ากับธีม Cirrus ทั้ง 3 โหมด (Default Navy/Teal, Pure White, Obsidian Black) พร้อม EMV chip, ไอคอน contactless, แสงเงาสะท้อนตามเคอร์เซอร์, เลขรหัสพนักงานแบบซ่อน (`•••• •••• •••• XXXX`), ชื่อผู้ถือบัตร, ช่วงเดือน และปุ่ม **Hide balance / Show balance**
- เพิ่มแอนิเมชันพลิกการ์ด 3D 180° (`AnimationController` + `Matrix4` perspective `rotateY`) แตะการ์ดหรือปุ่ม **Flip card** เพื่อพลิกดูสรุปหลังการ์ด (Verified hours, Bonus after 17:00 และสมการย่อ) พร้อมรองรับโหมดลดแอนิเมชันของระบบ
- ผสานเข้ากับ `lib/screens/earnings_trial_tab.dart` โดยคงสูตรคำนวณ 300 บาท/8 ชม., ข้อมูล API, `How this is calculated`, และปุ่ม Refresh estimate เดิม 100% (ไม่แตะ `lib/services/` หรือ `lib/models/`)
- เพิ่ม widget test สำหรับ Hide/Show balance และการพลิกหน้า-หลังใน `test/work_trial_screen_test.dart`
- ผลตรวจ: `flutter analyze` 0 error / 0 warning (มีเฉพาะ SDK deprecation `info` 3 รายการ); `flutter test test/work_trial_screen_test.dart test/ui_refresh_test.dart test/widget_test.dart` ผ่านครบ 16 ข้อ ✅
- ตรวจและอัปเดต `README.md`, `DESIGN.md` และ `PROJECT_STRUCTURE.md` เรียบร้อยแล้ว

### 24 พฤศจิกายน 2026 — เชื่อมฐานข้อมูล `cirrus_02` ผ่าน Local EMS Bridge และเปิดแอปบน Emulator
- ตรวจสอบฐานข้อมูล PostgreSQL `cirrus_02` (`localhost:5432`) และไฟล์ `schema_dump_42with_data.sql`: ยืนยัน 11 บัญชีใน `core.user_accounts` ผูกครบกับ `core.employees` และ `core.user_profiles` พร้อมพบจุดต่างรหัสเครื่องสแกน (`device_user_code`) 5 บัญชี (`Sales2026`, `cirrusmarinestore@gmail.com`, `Meow`, `Touch`, `Nii`)
- ตั้ง Local EMS Bridge บนพอร์ต `3000` (`/api/v1/ems`) เชื่อมตรงกับ PostgreSQL `cirrus_02` รองรับ `/auth/login`, `/auth/me`, `/auth/logout`, `/app-attendance/status`, `/app-attendance/my-scans`, `/app-attendance/events`, `/storage/uploads` และ `/attendance` โดยยังคงไม่ดึงหรือเปลี่ยนสูตรเงินเดือนตามเงื่อนไขผู้ใช้
- ปรับ `.env` ให้ Android ใช้ `http://10.0.2.2:3000/api/v1/ems` และ Web/iOS ใช้ `http://localhost:3000/api/v1/ems` ไม่แตะโค้ดใน `lib/`
- ปิด Emulator ที่ค้างและบูต `Pixel_10_Pro_XL_API_35` ใหม่ด้วย `-no-snapshot-load`, build Debug APK, ติดตั้งและเปิดแอปถึงหน้า Sign In สำเร็จ (`.oil-ui/screenshots/emu_app2.png`)
- ผลทดสอบ: `test/auth_service_test.dart` และ `test/widget_test.dart` ผ่าน 18 ข้อ; ทดสอบ API จริงผ่าน `/health`, `/auth/login` (`admin`), `/app-attendance/status` และ `/app-attendance/my-scans` (43 รายการเดือน พ.ย. 2026)
- เพิ่มไฟล์ `start_emulator_and_backend.bat` และ `.tools/ems_local_server.js` สำหรับดับเบิลคลิกเปิด Local EMS Bridge + Android Emulator และเปิดแอป Cirrus EMS อัตโนมัติจากหน้าจอ Windows ของผู้ใช้
- ตรวจและอัปเดต `README.md` และ `PROJECT_STRUCTURE.md` ให้ตรงกับค่า `.env` และไฟล์ใหม่ล่าสุด

### 23 พฤศจิกายน 2026 (รอบ 7) — แสดงสถานะกำลังเปลี่ยนธีม
- แสดง `CHANGING THEME` พร้อม progress indicator ใน AppBar ราว 220ms ก่อนอัปเดต palette; หลัง `ThemeService` บันทึกค่าจะเปลี่ยนเป็น `THEME UPDATED` พร้อม check icon 2 วินาที
- เพิ่ม widget assertions สำหรับทั้งสองสถานะ; ตรวจแบบ RED ก่อนแก้ (ขาด `CHANGING THEME`) แล้ว GREEN หลังแก้
- `flutter test test/settings_screen_test.dart`: ผ่าน 5 tests; `flutter test`: ผ่าน 125 tests, skip 1
- `flutter analyze lib/main.dart lib/screens/theme_settings_screen.dart test/settings_screen_test.dart`: ไม่มี warning/error; มี SDK deprecation info 3 รายการ
- `flutter build apk --debug -t lib/main.dart`: สำเร็จ; ติดตั้ง APK และเปิดแอปบน `emulator-5554` สำเร็จ
- Build แจ้งเตือนล่วงหน้าเรื่อง Flutter support สำหรับ Gradle 9.3.1, AGP 9.1.1 และ Kotlin 2.4.10; build ปัจจุบันยังสำเร็จ
- ตรวจจอหลังติดตั้งพบหน้า Sign In; การเข้าสู่ระบบด้วยบัญชีทดสอบที่ผู้ใช้ให้มาถูกปฏิเสธว่า invalid จึงยืนยัน visual state ใหม่บนหน้า App Theme หลัง build ไม่ได้; widget test ยืนยันลำดับสถานะแล้ว
- คืนค่า preference ธีมบน emulator จาก Pure White กลับเป็น Cirrus Signature โดยแก้เฉพาะ `flutter.ems.themeMode`; เปิดแอปค้างไว้ที่หน้า Sign In
- ตรวจ README.md และปรับคำอธิบายพฤติกรรม; อัปเดต DESIGN.md; ไม่แก้ API, Backend, auth, storage หรือสูตรคำนวณ

### 23 พฤศจิกายน 2026 (รอบ 6) — เปลี่ยนธีมทันทีพร้อมข้อความยืนยัน
- ปิด MaterialApp theme interpolation เพื่อให้สีใหม่มีผลทันที ไม่ทำให้ผู้ใช้เห็นเหมือนกำลังรอโหลด
- หลังเลือกธีมใหม่แสดง `THEME UPDATED` พร้อมไอคอน check ที่ AppBar 2 วินาที; แตะธีมที่เลือกอยู่แล้วจะไม่แสดงข้อความซ้ำ
- เปลี่ยนสีทันทีและบันทึก SharedPreferences ต่อแบบ asynchronous โดยไม่บล็อก UI; ไม่มี spinner เต็มหน้า
- อัปเดต README.md และ DESIGN.md ให้บันทึกพฤติกรรม feedback; ไม่เปลี่ยน palette, Backend/API/auth/storage
- ผล analyzer/build/Emulator จะเพิ่มหลังตรวจรอบนี้; automated tests ไม่ได้รันในรอบนี้

### 23 พฤศจิกายน 2026 (รอบ 5) — แก้เนื้อหาแท็บค้างสีเดิมในธีม Obsidian Black
- สาเหตุ: MainShell เก็บ widget ของแท็บเดิมไว้ ทำให้หน้า Attendance/History ที่อ่าน `AppColors` ตอน build ไม่วาดสีใหม่ แม้ Bottom Navigation จะตอบสนองต่อ theme notifier แล้ว
- ครอบแต่ละแท็บด้วย `ListenableBuilder` ที่ฟัง `ThemeService.themeModeNotifier` และคืน screen widget ที่ใช้ key คงที่ จึง rebuild สีโดยเก็บ State และข้อมูลของแท็บไว้
- Dart analyze `lib/screens/main_shell.dart` ผ่าน ไม่มี warning/error; มี deprecation info จาก SDK 1 รายการ; สร้าง debug APK และติดตั้งบน `emulator-5554` โดยเก็บข้อมูลแอปเดิม
- ตรวจด้วยตาบน Pixel emulator หลังเลือก Obsidian Black: หน้า Attendance และ History เปลี่ยนพื้นหลัง/การ์ดเป็นสีดำเข้มทั่วหน้าเหมือน navigation; ไม่ส่ง attendance จริง; automated tests ไม่ได้รันในรอบนี้
- ตรวจ README.md และอัปเดตคำอธิบายการเปลี่ยนธีม; ตรวจ DESIGN.md แล้ว ไม่ต้องเปลี่ยนเพราะไม่มีการแก้ palette หรือแนวทางออกแบบ; ไม่เปลี่ยน Backend/API/auth/storage

### 23 พฤศจิกายน 2026 — ตรวจเอกสารสถานะล่าสุด
- อ่าน README.md, TASK_STATUS.md, DESIGN.md, PROJECT_STRUCTURE.md และ AGENTS.md แล้วเทียบคำอธิบายกับ Settings, ThemeSettingsScreen และ FileDownloadService ในโค้ด
- แก้ README.md ที่ยังระบุว่า Settings เป็น placeholder ให้ตรงกับ Settings และการเลือกธีมที่ทำแล้ว; ระบุให้ชัดว่า PDF Preview แยก Download ลงเครื่องกับ Share sheet
- งานล่าสุดที่บันทึกแล้ว: Settings มี 3 ธีม, PDF มีปุ่ม Download/Share แยก, Local leave นับเต็มวันและ PDF ไม่มี Last leave
- ไม่ได้เปลี่ยนโค้ดแอปในรอบตรวจเอกสารนี้; สถานะผลตรวจเดิมคงตามขอบเขตในหัวข้อผลตรวจล่าสุด

### 23 พฤศจิกายน 2026 (รอบ 4) — ระบบเลือกธีมแอป (Default, White, Black) & Settings Screen

- **เปิดใช้งานหน้า Settings จริง:** จากหน้า Profile ในหมวด General กด Settings เข้าสู่ `SettingsScreen` (แทน stub เดิม)
- **ระบบเลือกธีม 3 รูปแบบ (`AppThemeMode`):**
  1. **Default (Cirrus Signature):** Navy 30% / Off-white 60% / Teal Accent 10%
  2. **Pure White:** ขาวบริสุทธิ์ `#FFFFFF`, การ์ด `#F8FAFC`, ตัวอักษรสี Slate Dark `#0F172A`, Accent สีฟ้า Sky Blue `#0EA5E9`
  3. **Obsidian Black (OLED Dark):** ดำสนิท `#0B1118`, การ์ด Slate Dark `#151E28`, ตัวอักษรขาวนวล `#F1F5F9`, Accent สีนีออนเทอร์ควอยซ์ `#2DD4BF`
- **ไฟล์ใหม่:**
  - `lib/services/theme_service.dart`: จัดการ `themeModeNotifier` (`ValueNotifier`), บันทึก/โหลด `SharedPreferences` ผ่านคีย์ `'ems.themeMode'`
  - `lib/screens/settings_screen.dart`: หน้าการตั้งค่า มี visual cards สำหรับแต่ละธีม พร้อม radio check indicator, active badge และ color swatch preview
  - `test/settings_screen_test.dart`: ทดสอบการสลับธีม, การจำค่า, การเรนเดอร์ในหน้า Settings และการเปิดจาก Profile
- **ปรับปรุง `lib/theme/app_theme.dart`:**
  - สร้าง `AppThemePalette` กำหนดชุดสีเฉพาะสำหรับ 3 ธีม
  - ให้ `AppColors` เชื่อมโยงกับ Active Palette ของธีมที่เลือกแบบ reactive
  - สร้าง `AppTheme.forMode(AppThemeMode)` ปรับแต่ง ThemeData ตามความสว่างและชุดสี
- **ผลตรวจ:**
  - `flutter analyze` ผ่าน 0 errors, 0 warnings (มีเฉพาะ `info` deprecation ตาม SDK ปกติ) ✅
  - `flutter test` (6 test suites) ผ่านครบทั้งหมด 42 ข้อ (รวม tests ธีมและ contrast) ✅
  - ตรวจสอบบน Emulator Pixel 10 Pro XL API 35: สลับธีมไปมา ตอบสนองทันที ไม่มีกรอบสีค้าง และตัวหนังสือโรลอ่านชัดเจน

- **แก้ไขข้อผิดพลาดหลังตรวจการใช้งานจริง (Theme Switch & Black Mode Contrast & Settings Submenu):**
  - **ปัญหา 1 — เมนูด้านล่างและพื้นหลังค้างสีเดิมจนกว่าจะเลื่อน:** เกิดจาก `MainShell` และ `AppBottomNav` ไม่ได้รับรู้การสลับธีม ทำให้ `Scaffold.backgroundColor` ค้างสีเดิม และ `_NavigationSurface` มี `shouldRepaint` ตรวจเฉพาะการเปลี่ยนตำแหน่ง `center` เท่านั้น
    - **วิธีแก้:**
      1. ห่อ `MainShell.build` และ `AppBottomNav.build` ด้วย `ValueListenableBuilder<AppThemeMode>` เพื่อให้ rebuild ทันทีที่สลับธีม
      2. ส่ง `surfaceColor` และ `shadowColor` เข้า `_NavigationSurface` CustomPainter และเพิ่มเงื่อนไขตรวจใน `shouldRepaint`
  - **ปัญหา 2 — ป้าย Role และ Avatar ในธีม Obsidian Black อ่านไม่ชัด:** เกิดจากใช้ `AppColors.neutral` เป็นพื้นหลัง ซึ่งใน Black theme คือสีขาวนวล `#F1F5F9` ทำให้ตัวหนังสือสีขาวกลืนกับพื้นหลัง
    - **วิธีแก้:**
      1. เพิ่ม Semantic Tokens ใน `AppThemePalette`: `roleBadgeBackground`, `roleBadgeForeground`, `roleBadgeIcon`, `avatarBackground`, `avatarForeground`, `sideNavBackground`, `splashBackground`
      2. ใน Obsidian Black: ป้าย Role ใช้แคปซูลเข้ม `#1E2D3D` กับตัวหนังสือขาวนวล `#F1F5F9` และไอคอนนีออนเทอร์ควอยซ์ `#2DD4BF` คอนทราสต์สูงและอ่านชัดเจน 100%
      3. วงกลม Avatar ใน Black mode ใช้พื้นหลังมืด `#141D26` พร้อมตัวอักษรนีออนเทอร์ควอยซ์ `#2DD4BF` เข้ากับธีม OLED
      4. ปรับ `_LoginBackdrop` ใน `login_screen.dart` และ background ใน `splash_screen.dart` ให้ใช้สีพื้นหลังเข้มตาม Palette
      5. เพิ่ม 2 Widget Tests ใน `test/settings_screen_test.dart` ตรวจสอบความถูกต้องของการเปลี่ยนสี BottomNav แบบ Realtime และ Contrast ของ Role Badge
  - **ปัญหา 3 — โครงสร้างหน้า Settings ต้องการให้มีเมนูย่อยเลือกธีม (ไม่ใช่เข้า Settings แล้วเป็นการ์ดเลือกธีมทันที):**
    - **วิธีแก้:**
      1. ปรับ `SettingsScreen` (`lib/screens/settings_screen.dart`) ให้เป็นหน้าเมนูการตั้งค่าแบบกลุ่ม (Preferences, System, About) โดยมีรายการ **App Theme** แสดงธีมปัจจุบันและไอคอน `palette`
      2. แยกระบบเลือกธีมเป็นการ์ด 3 รูปแบบไปไว้ในหน้ารายละเอียดย่อย `ThemeSettingsScreen` (`lib/screens/theme_settings_screen.dart`) เพื่อให้ผู้ใช้กดเข้าไปเลือกธีมได้เป็นสัดส่วน
  - **ปัญหา 4 — แถบสีดำและขอบนูนผิดปกติเหนือเมนูด้านล่างในธีมสีดำ:**
    - **วิธีแก้:**
      1. เพิ่ม `extendBody: true` ใน `Scaffold` ของ `MainShell` และตั้ง `bottomNavigationBarTheme: transparent` ป้องกันไม่ให้ Scaffold แทรกแถบ shelf สี่เหลี่ยมสีทึบตัดกับพื้นหลังด้านบน
      2. ปรับจูนรัศมีความโค้งและระยะ `halfNotch` ใน `_NavigationSurface` CustomPainter ให้เป็น `(size.width / 8 - 4).clamp(24.0, 32.0)` ทำให้ขอบโค้งมุมบนขวาและซ้ายของแถบเมนูโค้งมนเรียบเนียน ไม่เกิดติ่งหรือรอยหยักดำข้างฟองลอย
      3. ปรับโทเค็น `bottomNavShadow` ในธีมมืดให้ใช้เงาสีดำแบบซอฟต์ (`0x66000000`) แทนเงาสว่าง

### 23 พฤศจิกายน 2026 (รอบ 3) — PDF Download ลงเครื่องแทน Share Sheet

- **เปลี่ยนพฤติกรรมปุ่ม PDF Preview:** แทนปุ่ม "Download or share PDF" เดิมด้วย 2 ปุ่มแยก:
  - **Download PDF** (`Icons.download_outlined`) — บันทึกไฟล์ลง Downloads folder โดยตรง แสดง Snackbar บอก path
  - **Share PDF** (`Icons.share_outlined`) — เปิด share sheet ของระบบ (พฤติกรรมเดิม)
- **ไฟล์ใหม่ `lib/services/file_download_service.dart`:** `FileDownloadService.downloadFile()` จัดการตามแพลตฟอร์ม:
  - Android ≥29: MediaStore API ผ่าน MethodChannel `com.cirrusgroup.ems/downloader` → บันทึกไป `Downloads/`
  - Android <29 fallback: `path_provider` `getExternalStorageDirectories(type: StorageDirectory.downloads)`
  - Desktop: `getDownloadsDirectory()`
  - Web: fallback `Printing.sharePdf()`
  - มี `debugDownloadOverride` สำหรับ tests
- **แก้ `android/app/src/main/kotlin/com/cirrusgroup/ems/MainActivity.kt`:** เพิ่ม MethodChannel `com.cirrusgroup.ems/downloader` → method `saveToDownloads` ใช้ MediaStore ContentValues (API≥29) และ FileOutputStream fallback (<29)
- **แก้ `test/work_trial_screen_test.dart`:** อัปเดต test `'local leave draft stays local'` ให้ใช้ `FileDownloadService.debugDownloadOverride` และตรวจ tooltip `'Download PDF'`/`'Share PDF'` แทน tooltip เดิม
- **ผลตรวจ:**
  - `flutter analyze` → `info` deprecation จาก SDK 2 รายการ ไม่มี warning/error ✅
  - `flutter test` (5 ไฟล์) → **23 tests ผ่านทั้งหมด** ✅
  - Build Debug APK สำเร็จ ✅
  - ติดตั้งบน Emulator Pixel 10 Pro XL API 35 สำเร็จ แอปเปิดได้ ✅ (session หมด → แสดงหน้า Login ปกติ)
  - Screenshot: `.oil-ui/screenshots/pdf-leave-tab.png`
- ไม่มีการแก้ไข API, auth, storage, eligibility หรือสูตรคำนวณใดๆ

### 23 พฤศจิกายน 2026 (รอบ 2) — ปรับรูปแบบ PDF ใบลาให้ดูเป็นทางการยิ่งขึ้น (Formal layout)
- ปรับการจัดวาง PDF ใบลาให้มีโครงสร้างแบบฟอร์มทางการขององค์กร (โดยยังคงเนื้อหาเดิมและรองรับภาษาไทย Sarabun):
  - **หัวเอกสารทางการ:** ระบุชื่อองค์กร "CIRRUS EMS", หัวเรื่อง "LEAVE REQUEST FORM", ป้ายสถานะแบบร่าง/ยกเลิก, และเพิ่มเลขที่เอกสาร "REF: LEV-..." พร้อมระบุวันเวลาที่สร้างตามเวลาประเทศไทย
  - **เส้นกรอกข้อความเรียบหรู:** เปลี่ยนช่องกรอกเว้นว่าง `To (Approver)` และ `Department` จากการใช้ตัวอักษรขีดเส้นใต้ `_____` เป็นเส้นเวกเตอร์ bottom border ที่คมชัด สะอาดตา
  - **แถบหัวข้อส่วน (Section Headers):** เพิ่มแถบขอบซ้าย Deep Navy หนา 3px พร้อมพื้นหลังสีนวล `#F0F4F7` สไตล์แบบฟอร์มเอกสารทางการ
  - **กรอบกล่องข้อความเหตุผล (Reason):** ล้อมกรอบช่อง Reason ด้วยเส้นขอบบาง 0.7px พร้อมพื้นหลัง `#FAFCFC` และ padding 7px เพื่อให้อ่านง่ายและเป็นสัดส่วน
  - **ช่องลงนามทางการ (Signature Block):** ปรับการจัดวางช่องลงนามทั้ง Employee และ Manager ให้จัดกึ่งกลาง มีเส้นลงลายมือชื่อ, ช่องวงเล็บสำหรับชื่อตัวบรรจง, หัวข้อตำแหน่งตัวหนา, และเส้นกรอกวันที่ `Date: ....... / ....... / ...........` ตามแบบฟอร์มมาตรฐาน
- ผลทดสอบ:
  - `leave_pdf_builder_test.dart`, `work_trial_store_test.dart`, `work_trial_screen_test.dart` ผ่านครบทั้ง 10 ข้อ ✅
  - `flutter analyze lib/services/leave_pdf_builder.dart` ผ่าน 0 issues (ไม่มี warning หรือ error)
  - ส่งออกตัวอย่าง `build/leave-pdf-preview.pdf` ตรวจสอบความถูกต้องสมบูรณ์แล้ว
  - ตรวจและอัปเดต README.md กับ DESIGN.md ให้ตรงกับรูปแบบล่าสุด

### 23 พฤศจิกายน 2026 — ใบลาเต็มวันและตัดช่อง Last leave ใน PDF
- เปลี่ยนตัวเลือก Half day เป็น One day (single date); เมื่อเลือก ระบบกำหนดวันสิ้นสุดให้ตรงกับวันเริ่ม และนับเป็น 1 วันเต็ม
- เลิกเก็บ halfDay สำหรับร่างใหม่ และอ่านร่างเก่าที่มี halfDay เป็นวันเต็มตามช่วงวันที่ โดยยังเก็บข้อมูลเดิมอื่นครบ
- เอาแถว Last leave ออกจาก PDF และให้ Duration แสดงจำนวนวันเต็ม
- ชุดทดสอบ store และ PDF ผ่าน 7 ข้อ; analyzer พบเฉพาะ info deprecation ของ `package:flutter/material.dart` จาก SDK ใน `leave_trial_tab.dart` ไม่มี warning/error จากโค้ด
- Build Debug APK สำเร็จและติดตั้งบน Pixel 10 Pro XL แล้ว ตรวจภาพ `.oil-ui/screenshots/leave-after.png`: เลือก One day ไว้ และร่างเดิมที่เคยเป็นครึ่งวันแสดงเป็น 1 DAY
- ตรวจและอัปเดต README.md กับ DESIGN.md แล้ว; ไม่มีการเปลี่ยน Backend API หรือโครงสร้างไฟล์สำคัญ

### 21 พฤศจิกายน 2026 — สลับตำแหน่งเมนู Profile

- เปลี่ยนลำดับเมนูเป็น Attendance, History, Pay & Leave, Profile ทั้งเมนูล่างและแถบด้านข้าง พร้อมสลับหน้าปลายทางให้ตรงกัน
- ตรวจเมนูบน emulator หลังติดตั้ง Android debug APK; widget tests ตรวจว่าปุ่มใหม่เปิดหน้าที่ตรงกัน
- ทดสอบทั้งชุดแบบทีละชุดผ่าน 119 ข้อ ข้าม 1 ข้อ; analyzer ไม่มี error/warning มี info 44 รายการ รอบขนานก่อนหน้าทดสอบลงเวลาบางข้อไม่ผ่าน แต่รันชุดนั้นแยกผ่านทั้งหมด
- ตรวจและอัปเดต README, DESIGN, PROJECT_STRUCTURE และ AGENTS ให้ตำแหน่งเมนูและพิกัดตรงกัน; ไม่เปลี่ยน backend หรือสูตร


### 21 พฤศจิกายน 2026 — ปรับรูปแบบ PDF ใบลา

- ปรับแบบฟอร์มตามแนว HumanSoft: ผู้รับ ข้อมูลพนักงาน ช่องเลือกประเภทลา ช่วงวัน เหตุผล ช่องกรอกแผนก/ลาครั้งก่อน และลายเซ็น คงภาษาอังกฤษและรองรับข้อมูลภาษาไทย
- ตามคำขอภายหลัง ตัดส่วน For manual review ออก คง Draft – not approved และสถานะ Cancelled; ข้อมูลที่ไม่ทราบเว้นให้กรอกเอง ไม่ส่งใบลาไป Backend
- ตรวจ PDF จำลองรวมข้อความไทยยาวและเหตุผล 1,000 ตัวอักษร; tests ผ่าน 119 ข้อ ข้าม 1 ข้อ; analyzer ไม่มี error/warning มี info 44 รายการ; สร้างและติดตั้ง Android debug APK สำเร็จ
- ตรวจและอัปเดต README และ DESIGN; ยังไม่ได้ตรวจการแสดง PDF ใบลาจริงใน emulator หลังปรับ


### 21 พฤศจิกายน 2026 — กลับด้านบนเมื่อเปลี่ยนแท็บและขยายการ์ด History

- เมื่อสลับแท็บหลักให้หน้าที่ออกกลับไปด้านบน โดยรักษา state เดิม รวมถึงเปลี่ยนแท็บ Pay / Leave; ไม่สร้างหน้าซ้ำหรือเปลี่ยนการเรียก backend
- ขยายระยะภายในการ์ด วันที่และค่าชั่วโมง เน้นปุ่ม View all และคงรายการล่าสุด 4 วันกับรายละเอียดเดิม
- เพิ่ม widget test เลื่อน History แล้วสลับแท็บกลับ; tests ผ่าน 119 ข้อ ข้าม 1 ข้อ; analyzer ไม่มี error/warning มี info 44 รายการ
- Build ติดตั้งและเปิด Android debug APK สำเร็จ ตรวจหน้าประวัติบน emulator; ตรวจและอัปเดต README และ DESIGN


### 21 พฤศจิกายน 2026 — ประวัติ 4 วันล่าสุดและดูทั้งหมด

- หน้า History แสดง 4 วันล่าสุดของเดือนที่เลือก พร้อม View all สำหรับขยายรายการทั้งหมดและ Show less สำหรับย่อ เมื่อเปลี่ยนเดือนกลับไปแสดง 4 วันแรก
- ขยายวันที่และตัวเลขในการ์ด เพิ่มขนาดป้ายและอนุญาตให้ตัดบรรทัด คงรายละเอียดเมื่อกดรายการ ข้อมูล Backend และสูตรเดิม
- เพิ่ม widget test สำหรับดูทั้งหมด ย่อ และเปลี่ยนเดือน; tests ผ่าน 118 ข้อ ข้าม 1 ข้อ; analyzer ไม่มี error/warning มี info 44 รายการ
- Build ติดตั้งและตรวจ History บน Android emulator แล้ว กด View all พบรายการเพิ่มเติม; ตรวจและอัปเดต README และ DESIGN


### 21 พฤศจิกายน 2026 — เพิ่มระยะฟอนต์ทั่วแอป

- เพิ่มระยะตัวอักษรในชุดรูปแบบข้อความกลางและจุดที่กำหนดระยะศูนย์ในหน้า History, Pay, Profile และ Login โดยคงฟอนต์ Bebas Neue และ fallback เดิม
- ตรวจและปรับ README และ DESIGN; analyzer ไม่มี error/warning มี info deprecation 43 รายการ; tests ผ่าน 117 ข้อ ข้าม 1 ข้อ
- Build และติดตั้ง Android debug APK สำเร็จ ตรวจหน้า History และ Pay estimate บน emulator โดยไม่แก้ backend หรือสูตรคำนวณ


### 21 พฤศจิกายน 2026 — จัดตำแหน่งปุ่ม Check In

- ปรับระยะระหว่างไอคอนกับข้อความและชดเชยตำแหน่งข้อความเล็กน้อยให้ดูสมดุลในวงกลม คงไอคอนและพฤติกรรมลงเวลาเดิม
- ตรวจ README แล้ว ไม่มีการเปลี่ยนภาพรวม; analyzer ไม่มี error/warning มี info 43 รายการ; tests ผ่าน 117 ข้อ ข้าม 1 ข้อ
- Build ติดตั้งและเปิด Android debug APK สำเร็จ ตรวจปุ่มในสถานะปิดรอบบน emulator โดยไม่ส่งลงเวลาจริง


### 21 พฤศจิกายน 2026 — ดูใบลา PDF และปรับระยะฟอนต์

- เปลี่ยนปุ่มใบลาเป็น View PDF เปิดหน้าตัวอย่างพร้อมไอคอนดาวน์โหลด/แชร์ บน Android ใช้เมนูแชร์ของระบบเพื่อเลือกบันทึกหรือเปิดไฟล์ ใบลายังคงอยู่ในเครื่อง
- ปรับระยะตัวอักษร Employee Attendance และจุดที่ใช้ระยะติดลบในธีมและหน้าต่าง ๆ ให้ฟอนต์ Bebas Neue อ่านง่ายขึ้น
- ตรวจ README และอัปเดตคำอธิบาย ตรวจ analyzer ไม่มี error/warning มี info deprecation 43 รายการ; Flutter tests ผ่าน 117 ข้อ ข้าม 1 ข้อ
- Build และติดตั้ง Android debug APK สำเร็จ เปิดแอปบน emulator แล้ว; ตรวจหน้าหลักหลังติดตั้ง แต่ยังไม่ได้ตรวจหน้าตัวอย่าง PDF บนเครื่องจริงหรือ emulator หลังแก้
- Emulator จำลอง 1344 × 2992 ที่ 480 dpi ภาพบนหน้าต่างที่ย่ออาจดูไม่คม ยังไม่ได้ยืนยันคุณภาพบนอุปกรณ์จริง; ไม่เปลี่ยน backend หรือสูตรคำนวณ


### 21 พฤศจิกายน 2026 — PDF ใบลาและฟอนต์ Bebas Neue

- เพิ่ม PDF ใบลาจากแบบร่างในเครื่อง พร้อมโลโก้ ข้อมูลโปรไฟล์ที่เก็บไว้ วันที่สร้าง รายละเอียดลา และช่องลายเซ็น แสดง Draft – not approved และระบุ Cancelled เมื่อใบลาถูกยกเลิก ข้อมูลโปรไฟล์ที่ไม่มีแสดง Not provided
- เพิ่ม Download PDF หลังบันทึกและในการ์ดทุกรายการ Android/iOS เปิดตัวเลือกแชร์ ส่วน Web ใช้กลไกดาวน์โหลดของ printing สร้าง PDF ใหม่เมื่อกด
- ตั้ง Bebas Neue ทั้งแอป พร้อม Sarabun fallback สำหรับภาษาไทย PDF ใช้ Sarabun เพื่อให้อ่านข้อความผู้ใช้ได้ ปุ่ม CHECK IN / CHECK OUT เป็นตัวพิมพ์ใหญ่ ไฟล์ฟอนต์และใบอนุญาตอยู่ใน assets/fonts
- ทดสอบชุดเต็ม 118 ข้อผ่าน Analyzer ไม่มี warning หรือ error มี SDK deprecation ระดับ info 43 รายการ Build Android และ Web สำเร็จ ติดตั้ง Android และตรวจว่ากด Download PDF จากใบลาเดิมเปิดหน้าต่างแชร์บน Pixel ได้
- ตรวจ PDF ตัวอย่างด้วยข้อมูลจำลอง รวมภาษาไทย ครึ่งวัน ใบที่ยกเลิก และเหตุผลยาว ใบลาเก่าอ่านได้ Web ยังไม่ได้ตรวจการดาวน์โหลดผ่านเบราว์เซอร์จริง และ iOS ยังไม่ได้ build หรือทดสอบบนเครื่องจริง
- ตรวจและอัปเดต README.md, DESIGN.md, PROJECT_STRUCTURE.md และ AGENTS.md ใบลายังเก็บในเครื่องและไม่ส่งอนุมัติ


### 21 พฤศจิกายน 2026 — เพิ่มแผนที่โครงสร้างโปรเจกต์

- เพิ่ม PROJECT_STRUCTURE.md อธิบายโฟลเดอร์ ไฟล์ Dart, widgets, services, tests และจุดเริ่มต้นการทำงานสำหรับ AI agent
- ตรวจ README.md และเพิ่มลิงก์ไปยังเอกสารใหม่ แก้เส้นทางไฟล์กล้องและ .env ใน AGENTS.md ให้ตรงกับโครงสร้าง และกำหนดให้อัปเดตแผนที่เมื่อโครงสร้างเปลี่ยน
- ตรวจชื่อไฟล์และลิงก์ภายในจาก filesystem งานนี้เปลี่ยนเอกสาร ไม่มีการรัน Flutter tests

### 21 พฤศจิกายน 2026 — แยกป้ายชั่วโมงใน History

- การ์ด History แสดง Total Working Hours และ Hours Used for Pay เป็นคนละส่วน พร้อมข้อความเรื่องเวลาอ้างอิงและคู่สแกนครบก่อน 17:00 เวลาไทย ตัวเลขอ้างอิงการคำนวณเดิม
- เทสต์ชุดเต็มแบบรันทีละไฟล์ผ่าน 115 ข้อ หลังรอบแรกแบบขนานพบเทสต์ Attendance retry ล้ม 2 ข้อ Analyzer ไม่มี error หรือ warning และสร้าง Debug APK สำเร็จ
- ติดตั้ง APK บน Pixel สำเร็จหลังเปิด emulator ใหม่ แอปเปิดที่ Sign In การ์ดที่มีข้อมูลตรวจด้วย widget test โดยเปรียบเทียบชั่วโมงใน History กับ Pay estimate ทั้งเดือนปัจจุบันและเดือนก่อน
- ตรวจและอัปเดต README.md กับ DESIGN.md

### 20 พฤศจิกายน 2026 — แสดงชั่วโมงที่ใช้คิดค่าแรงใน History

- การ์ด History แสดงยอดชั่วโมงรวมและ Verified hours counted พร้อมคำอธิบายเรื่องเวลาอ้างอิง ทั้ง History และ Pay estimate ใช้ตัวคำนวณและค่า PaySettings.trial ร่วมกันสำหรับยอดที่ใช้คิดค่าแรง
- เทสต์เปรียบเทียบทั้งสองหน้าด้วยสแกนชุดเดียวกันผ่านทั้งเดือนปัจจุบันและเดือนก่อน ชุดเต็มก่อนเพิ่มการยืนยันในเทสต์ผ่าน 115 ข้อ เทสต์ UI รอบล่าสุดผ่าน 9 ข้อ Analyzer ไม่มี warning หรือ error มี SDK deprecation ระดับ info 43 รายการ
- สร้างและติดตั้ง APK แล้ว หลังผู้ใช้เข้าสู่ระบบ ตรวจบน Pixel พบ Verified hours counted เท่ากันทั้งสองหน้าและเปิดหน้า History ค้างไว้
- ตรวจและอัปเดต README.md และ DESIGN.md


### 20 พฤศจิกายน 2026 — แสดงชั่วโมงสะสมใน History

- ย้ายยอดชั่วโมงจากสรุปการเข้างานมาไว้ในการ์ดใต้ตัวเลือกเดือน ใช้สแกนและสูตรเดิมของ History การ์ดแสดงยอดได้แม้สรุปการเข้างานว่าง ใช้ชื่อ Working Hours This Month ในเดือนปัจจุบัน และ Total Working Hours ในเดือนก่อน
- คำนวณยอดตอนอ่านสแกนสำเร็จและแสดงสถานะโหลด ว่าง หรือโหลดไม่สำเร็จตามผลของสแกน
- Flutter tests ผ่าน 115 ข้อ รวมการเลือกเดือนและแสดงยอดเมื่อมีสแกนแต่ไม่มี attendance records Analyzer ไม่มี error หรือ warning มี SDK deprecation ระดับ info 43 รายการ สร้างและติดตั้ง APK เปิดการ์ดบน Pixel และบันทึกภาพก่อนและหลัง
- ตรวจและอัปเดต README.md, DESIGN.md และ AGENTS.md


### 20 พฤศจิกายน 2026 — คิดค่าแรงตามชั่วโมงที่ยืนยันได้

- ใช้อัตราทดลองคงที่ 300 บาทต่อ 8 ชั่วโมง หรือ 37.50 บาทต่อชั่วโมง ยอดของเดือนคือค่าแรงจากนาทีที่ยืนยันได้ก่อน 17:00 ส่วนเวลาหลัง 17:00 แสดงแยกเป็นโบนัสเวลา
- อ่านสแกนจาก API เดียวกับ History และนับเฉพาะคู่ครบ ชม. ที่ใช้คิดค่าแรงอาจต่างจาก Working Hours บน History ในวันที่ใช้เวลาอ้างอิง หน้า Pay estimate แสดงอัตรา ชั่วโมง ยอด และวันที่ควรตรวจ
- เทสต์ด้วยสแกนจำลอง 6 ชั่วโมง 30 นาที ได้ 243.75 บาท พร้อมโบนัสเวลา 1 ชั่วโมงและแสดงวันสแกนไม่ครบ รันชุดเต็มผ่าน 114 ข้อ Analyzer ไม่มี error หรือ warning มี SDK deprecation ระดับ info 43 รายการ
- สร้าง Debug APK ติดตั้งและตรวจหน้า Pay estimate บน Pixel บันทึกภาพก่อนและหลัง อัปเดต README.md, DESIGN.md และ AGENTS.md ตามสูตรปัจจุบัน


### 20 พฤศจิกายน 2026 — ย่อรายละเอียดสูตรเงินเดือน

- แสดงสมการกับยอดประมาณการแบบย่อในหน้าเดิม วันต้องตรวจแสดงจำนวนก่อนและแตะดูรายการได้ เวลาโบนัสอยู่ในสรุปหลัก
- ป๊อปอัปเป็นแนวคิดสำหรับพิจารณาถ้ารายละเอียดเพิ่มขึ้น หน้าในรุ่นนี้ยังใช้แผงเปิดในหน้า
- Flutter tests ผ่าน 114 ข้อ รวมเปิดแผงสูตรและเปิดรายการวันที่แยกกัน Analyzer ไม่มี error หรือ warning ติดตั้งบน Pixel และตรวจว่าพบสมการขณะรายละเอียดสแกนยังพับอยู่
- ตรวจและอัปเดต README.md กับ DESIGN.md


### 20 พฤศจิกายน 2026 — จัดรายละเอียดสูตรเงินเดือน

- ส่วน How this is calculated แสดงฐานเงินเดือนจำลอง วันตามตาราง และวันที่นับได้ทีละบรรทัด พร้อมยอดประมาณการ แยกเวลาโบนัสและวันที่ควรตรวจสแกนออกเป็นกล่อง
- ใช้ผลคำนวณจากตัวประมาณเดิมและใช้จำนวนวันตามตารางจากค่าของโมเดล เทสต์เปิดรายละเอียดด้วยสแกนจำลองแบบครบและไม่ครบ และตรวจว่ายอดตรงกับหน้าสรุป
- Flutter tests ผ่าน 114 ข้อ Analyzer ไม่มี error หรือ warning มี SDK deprecation ระดับ info 43 รายการ สร้างและติดตั้ง APK บน Pixel แล้วตรวจภาพก่อนและหลังปรับ โดยเปิดการ์ดสูตรใหม่ทิ้งไว้
- ตรวจและอัปเดต README.md กับ DESIGN.md


### 20 พฤศจิกายน 2026 — แอนิเมชัน Login และ Logout

- เฟดเข้าหน้าปลายทาง 180 ms เมื่อ Login สำเร็จ หรือเมื่อออกจากระบบผ่าน Attendance และ Profile พื้นทึบบังหน้าก่อนหน้าและข้ามเฟดตามการตั้งค่าลดการเคลื่อนไหวของระบบ
- ทดสอบ Flutter ชุดเต็มผ่าน 114 ข้อ และทดสอบเฉพาะ UI ผ่าน 8 ข้อหลังเพิ่มการตรวจทางออกผ่าน Profile ใช้ API และบัญชีจำลองในการทดสอบ รวมถึงตรวจว่ากดย้อนกลับไปหน้าพนักงานไม่ได้หลัง Logout
- Analyzer ไม่มี warning หรือ error มี SDK deprecation ระดับ info 43 รายการ สร้างและเปิด Debug APK บน Pixel สำเร็จ การทดสอบ Login และ Logout ใช้บัญชีจำลอง ส่วน Pixel เปิดด้วยเซสชันเดิม
- ตรวจและอัปเดต README.md กับ DESIGN.md ให้ตรงกับการเปลี่ยนหน้า


### 20 พฤศจิกายน 2026 — เพิ่มหน้าปัด Cirrus บนหน้า Login

- มือถือใช้แผง deep navy เต็มความกว้าง ตามด้วยฟอร์มสีขาวนวลในพื้นที่เลื่อนเดียวกัน เดสก์ท็อปจัดแบรนด์และฟอร์มเคียงกัน หน้าปัดเป็นภาพตกแต่งแบบคงที่วาดด้วย Flutter
- เพิ่มคำสั่ง Next และ Done บนคีย์บอร์ดสำหรับช่องชื่อผู้ใช้และรหัสผ่าน คงการตรวจฟอร์มและการส่งข้อมูลไปยัง AuthService
- ตรวจภาพ Flutter บนมือถือ 390 × 844 และเดสก์ท็อป 1280 × 720 ภาพรีวิวรอบแรกอ่านเป็นเรดาร์จึงเพิ่มเข็มและจุดกลางหน้าปัด
- Flutter tests ผ่าน 112 ข้อ Analyzer มี SDK deprecation ระดับ info 42 รายการ ไม่มี error หรือ warning Build และติดตั้ง Debug APK พร้อมเปิดแอปบน Pixel 10 Pro XL สำเร็จ เซสชันเดิมยังพาเข้าหน้าหลัก จึงตรวจหน้าตา Login จากภาพ Flutter และไม่ได้ส่งรหัสผ่านจริง
- ตรวจและอัปเดต README.md กับ DESIGN.md


### 20 พฤศจิกายน 2026 — ปรับหน้า Pay estimate และ Local leave

- Pay estimate จัดตัวเลือกเดือนและยอดประมาณการไว้ในการ์ดเดียว แสดงฐานเงินเดือนจำลองข้างล่าง พร้อมสถานะเมื่อไม่มีสแกนหรือโหลดไม่สำเร็จ สูตรยังใช้ฐานเดิมและแสดงเวลาโบนัสแยกจากยอดเงิน
- Local leave รวมคำอธิบายกับฟอร์ม เพิ่มป้าย Start date และ End date ที่จัดซ้อนเมื่อพื้นที่จำกัด แสดงข้อผิดพลาดในฟอร์มและรายการแบบร่างด้านล่าง การเก็บแบบร่างยังอยู่ในเครื่อง
- Flutter tests ผ่าน 112 ข้อรวมการอ่านสแกน การบันทึกแบบร่างใน SharedPreferences จำลอง และการเรนเดอร์ภาพ Analyzer ไม่มี error หรือ warning มี SDK deprecation ระดับ info 42 รายการ
- Build และติดตั้ง Debug APK บน Pixel 10 Pro XL สำเร็จ ตรวจภาพทั้งสองแท็บจาก emulator แล้วโดยไม่ได้บันทึกใบลาบนอุปกรณ์
- ตรวจและอัปเดต README.md กับ DESIGN.md ให้ตรงกับ layout ใหม่


### 20 พฤศจิกายน 2026 — จัดหน้า Login ใหม่

- รวมโลโก้และแผงแบรนด์ navy/turquoise กับฟอร์มไว้ในกรอบเดียวเพื่อลดช่องว่างกลางหน้า มือถือวางซ้อนกัน เดสก์ท็อปวางเคียงกัน และเลื่อนได้เมื่อคีย์บอร์ดกินพื้นที่
- ปรับหัวข้อและป้ายช่องกรอกให้ชัด พร้อมคงปุ่มแสดงรหัสผ่าน ข้อความตรวจสอบ และการส่งค่าไปยัง AuthService เดิม
- Flutter tests ผ่าน 112 ข้อรวมการเรนเดอร์ภาพและกรณีจอแนวนอนที่ขยายตัวอักษร 2 เท่าและเปิดคีย์บอร์ด Analyzer ไม่มี error/warning มี SDK deprecation ระดับ info 42 รายการ
- Build และติดตั้ง Debug APK สำเร็จ เปิดหน้า Login บน Pixel 10 Pro XL แล้วและตรวจภาพ `.oil-ui/screenshots/login-after-refresh.png` รอบนี้ยังไม่ได้ทดสอบล็อกอินด้วยบัญชีจริง ส่วนเดสก์ท็อปตรวจจากภาพที่ Flutter เรนเดอร์
- ตรวจและอัปเดต README.md กับ DESIGN.md ให้ตรงกับหน้าใหม่


### 20 พฤศจิกายน 2026 (รอบ 2) — เพิ่ม Entry Animations ทั่วแอป

- **ขอบเขต:** UI-only ไม่แตะ services, models, auth, storage, eligibility หรือสูตรคำนวณใดๆ
- **Widget ใหม่ `lib/widgets/fade_slide_entry.dart`:** Ticker-safe animation ด้วย `AnimationController` + `Interval` curve สำหรับ stagger delay — ไม่ใช้ `Future.delayed` จึงไม่มี pending timer ใน tests
- **`lib/screens/login_screen.dart`:** Brand panel (slide from top/left), "Sign in" heading, username field, password field, Sign In button — stagger delay 80/150/210/280ms ผ่าน `FadeSlideEntry`
- **`lib/screens/history_screen.dart`:** MonthSelector, metric cards และ DailyScanList rows ด้วย `FadeSlideEntry`
- **`lib/screens/profile_screen.dart`:** Avatar card, section groups (Personal/Employment/General), logout button ด้วย `FadeSlideEntry`
- **`lib/screens/earnings_trial_tab.dart`:** Month selector, salary card และ AmbientPanel ด้วย `FadeSlideEntry`
- **`lib/screens/leave_trial_tab.dart`:** Form card และ draft cards ด้วย `FadeSlideEntry`
- **`lib/screens/attendance_screen.dart`:** `_mobileLayout` sections และ `_windowStepItem` ด้วย `flutter_animate` (safe — ไม่มี navigation tests ที่ติดขัด)
- **ผลตรวจ:**
  - `flutter analyze` ไฟล์ที่แก้: 2 `info` เท่านั้น (SDK deprecated_member_use ที่มีอยู่เดิม) ไม่มี warning/error
  - `flutter test` ทั้ง 10 ไฟล์ test: **87 ข้อผ่านทั้งหมด ✅** (0 failures, 0 skipped)
  - Build Debug APK สำเร็จ, ติดตั้งบน Emulator Pixel 10 Pro XL API 35
  - Screenshot: `.oil-ui/screenshots/login_anim.png`
- **เทคนิคสำคัญที่ค้นพบ:** `Future.delayed` ใน widget `initState` ทำให้ Flutter test framework ร้องว่า "A Timer is still pending" หลัง widget disposed — แก้โดยใช้ `AnimationController` + `Interval(delayRatio, 1.0)` curve แทน ไม่มี timer ค้างเลย
- **ตรวจ README.md:** ภาพรวม/โครงสร้าง/วิธีรันไม่เปลี่ยน

### 20 พฤศจิกายน 2026 — เน้นช่วงลงเวลาและผลสแกนล่าสุด

- หน้า Attendance แยกไทล์ช่วงลงเวลาจาก Today’s Activity เน้นช่วงปัจจุบันด้วย turquoise และใช้เครื่องหมายถูกกับช่วงที่บันทึกแล้ว
- การ์ดกิจกรรมบนมือถือเน้นเวลาสแกนล่าสุดและแสดงเหตุผลของรายการที่ไม่นับในกล่องเตือน ใช้ข้อมูลและเงื่อนไขเดิม
- แก้ชั้น Material ของ Settings และช่องครึ่งวันใน Leave หลังชุดทดสอบเต็มพบว่าพื้นการ์ดบังเอฟเฟกต์ตอนกด
- ทดสอบผ่านทั้งชุด 111 ข้อ รวมการจับภาพด้วยข้อมูลจำลอง ตรวจภาพสถานะ Afternoon In และรายการที่ไม่นับแล้ว
- Flutter analyzer ไม่มี warning หรือ error และยืนยันหน้า Attendance บน Pixel 10 Pro XL หลังติดตั้ง APK ใหม่
- ตรวจและอัปเดต README.md กับ DESIGN.md

### 20 พฤศจิกายน 2026 — ปรับ UI/UX ทันสมัยหน้า History, Profile, Pay estimate และ Local leave

- **ขอบเขต:** ปรับ UI/UX ทุกหน้านอกหน้า Attendance และ Login ให้ทันสมัยและคงธีม navy/teal 60/30/10 เดิม ไม่แก้ API, auth, storage, eligibility หรือสูตรคำนวณใดๆ
- **History Screen (`lib/screens/history_screen.dart`):**
  - `_MonthSelector`: pill container + calendar icon + ปุ่มก่อน/หลังชัดเจน
  - `_MetricCard`: white surface card พร้อม border/shadow, uppercase label, icon badge (แทน flat card สี)
  - `_DailyScanList`: card-per-row แยกด้วย gap (ไม่ใช้ Divider)
  - `_DailyScanRow`: calendar icon + bold date, working-hours pill badge, metric row บน navy panel พร้อม divider
  - `_MetricMini`: centered column พร้อม icon, uppercase label, bold value; `isHighlight` parameter
- **Profile Screen (`lib/screens/profile_screen.dart`):**
  - `_sectionLabel`: bold navy 14px uppercase
  - `_groupCard`: surface card พร้อม border/shadow (แทน Material)
  - `_profileField`: teal icon badge, uppercase label (11px), bold value (15px)
  - Avatar card: white surface พร้อม teal ring + glow shadow, navy bg avatar อักษรย่อ teal
  - Role badge: navy pill + teal icon + white bold text
  - Log Out: red `OutlinedButton.icon` pill shape (แทน navy FilledButton)
- **Work Trial Screen (`lib/screens/work_trial_screen.dart`):**
  - TabBar แบบ pill container + `BoxDecoration` indicator (navy selected, surface unselected)
- **Earnings Trial Tab (`lib/screens/earnings_trial_tab.dart`):**
  - Month selector: pill + calendar icon (เข้าชุดกับ History)
  - Salary card: white surface + UPPERCASE label + icon badge + bold large numeral + navy pill subtitle
  - Refresh button: `OutlinedButton.icon` pill shape + surface bg
- **Leave Trial Tab (`lib/screens/leave_trial_tab.dart`):**
  - Form ครอบใน white surface card (border/shadow)
  - Date buttons: 2 ปุ่มข้างกัน (แทนเรียงซ้อน)
  - Save button: navy FilledButton pill + white loading spinner
  - Draft cards: individual card + teal icon + status pill badge + navy bg reason + red cancel button
- **ผลตรวจและหลักฐาน:**
  - `flutter test test/app_bottom_nav_test.dart test/ui_refresh_test.dart test/widget_test.dart` ผ่านทั้งหมด 11 ข้อ (5+5+1)
  - Dart analyzer ไฟล์ที่แก้ไม่มี error หรือ warning มีเฉพาะ SDK-level info deprecation
  - Build Debug APK สำเร็จ, ติดตั้งบน Emulator Pixel 10 Pro XL API 35
  - ตรวจภาพจริงผ่าน screencap: `.oil-ui/screenshots/refresh-earnings.png`, `refresh-history.png`, `refresh-profile.png`, `refresh-leave.png` ✅
  - ตรวจ README.md แล้ว ภาพรวมและโครงสร้างระบบหลักไม่เปลี่ยนแปลง

### 20 พฤศจิกายน 2026 — ปรับ Bottom Navigation ยุบลงตอนกดและตัดการแสดงไอคอนซ้ำตาม Dribbble Concept

- **ปัญหาเดิม:** ขณะเปลี่ยนแท็บ ฟองลอยสลับไอคอนเป็นปลายทางทันทีขณะยังอยู่ตำแหน่งเดิม ทำให้เกิดไอคอนของแท็บปลายทางซ้อนกับแท็บต้นทาง (ไอคอนซ้ำกัน) และฟองลอยเคลื่อนที่ลอยผ่านกลางอากาศโดยไม่ยุบตัวลงตามการออกแบบใน Dribbble
- **การแก้ไข:**
  - แปลง `AppBottomNav` เป็น `StatefulWidget` เพื่อควบคุม micro-interaction ได้แม่นยำ
  - **ยุบลงตอนกด (Sink down on tap/move):** ขณะเปลี่ยนแท็บ ฟองลอยจะยุบตัวลงไปในรอยเว้า (แกน Y เลื่อนลงลึก 22px และ scale ยุบลงเหลือ 0.72) เคลื่อนที่ไปตามรอยเว้าอย่างนุ่มนวล และเมื่อถึงปลายทางจะเด้งลอยขึ้นมา (pop up) ด้วย bounce easing
  - **การแตะสัมผัส (Tactile feedback):** เมื่อแตะกด (`onTapDown`) ฟองลอยจะตอบสนองด้วยการยุบตัวลง 6px ทันที และเมื่อแตะแท็บเดิมที่เลือกอยู่แล้วจะเล่นแอนิเมชัน bounce ยุบลง 10px แล้วดีดกลับ
  - **ตัดไอคอนซ้ำ (Strict no-duplication):** ซิงค์การแสดงผลของไอคอนในแถบนำทาง — ไอคอนปลายทางจะคงอยู่จนกว่าฟองลอยจะเคลื่อนมาถึงและเริ่มลอยขึ้น ส่วนไอคอนต้นทางจะซ่อนไว้จนกว่าฟองลอยจะยุบตัวลงและออกจากตำแหน่งเดิม จึงไม่มีจังหวะที่ไอคอน 2 ตัวปรากฏซ้อนกัน และนำ duplicate icon widget ออกจาก widget tree เมื่อไม่ได้ถูกเลือก
- **การทดสอบและการแสดงผลจริง:**
  - เพิ่มการทดสอบใน `test/app_bottom_nav_test.dart` ครอบคลุมการยุบตัวของฟองลอย, การเด้งกลับเมื่อแตะแท็บเดิม, และการไม่ปรากฏไอคอนซ้ำซ้อนในทรี ทั้งหมด 5 ข้อผ่าน 100%
  - รัน `ui_refresh_test.dart` ผ่าน 6 ข้อ และ `widget_test.dart` ผ่าน 1 ข้อ
  - ตรวจสอบ Dart analyzer บน `lib/widgets/app_bottom_nav.dart` ไม่มี error หรือ warning
  - Build Debug APK สำเร็จ และติดตั้งลงในเครื่อง Emulator Pixel 10 Pro XL API 35 ผ่าน ADB
  - ทดสอบสลับแท็บจริงผ่าน ADB input tap และจับภาพหน้าจอ `.oil-ui/screenshots/nav-attendance.png`, `nav-profile.png`, `nav-history.png` ยืนยันการแสดงผลและ micro-interaction ถูกต้อง สวยงามตรงตามสเปก
  - ตรวจสอบ `README.md` แล้ว ภาพรวมและโครงสร้างระบบหลักของแอปไม่เปลี่ยนแปลง

### 20 พฤศจิกายน 2026 — ติดตั้งชุด Skills (Superpowers, UI-UX Pro Max, Caveman, Brainstorming, Oil-UI)

- ติดตั้ง Skills ลงใน `~/.gemini/skills/` (Global) และ `.agents/skills/` (Workspace):
  - **Superpowers suite:** `using-superpowers`, `diagnosing-superpowers`, `writing-plans`, `executing-plans`, `systematic-debugging`, `test-driven-development`, `verification-before-completion`
  - **Brainstorming:** ทักษะสำรวจความต้องการ วางแนวคิด และออกแบบระบบก่อนลงมือพัฒนา
  - **UI-UX Pro Max:** คลังข้อมูลและคำแนะนำการออกแบบ UI/UX, Design Systems, Palettes และ Accessibility
  - **Oil-UI:** เครื่องมือและกระบวนการปรับแต่งหน้าตาแอป/เว็บตามมาตรฐาน DESIGN.md
  - **Caveman suite:** โหมดสื่อสารกระชับ ลด token พร้อมชุดเครื่องมือ `caveman-*`
- อัปเดต [AGENTS.md](AGENTS.md) กำหนดการเรียกใช้งานทักษะใหม่ตามบริบทของงาน
- ตรวจสอบ [README.md](README.md) แล้ว ภาพรวมและโครงสร้างระบบหลักของแอปไม่เปลี่ยนแปลง

### 20 พฤศจิกายน 2026 — แก้ไข UI หน้าแรก (Attendance) ไม่ให้ทับซ้อนและจัดระเบียบตามธีม 60/30/10

- **ปัญหาเดิม:** การ์ด Check In ใช้ `Transform.translate(offset: Offset(0, -12))` ซ้อนทับขอบล่างของ AmbientPanel จนตัดขาดตอน, ปุ่ม `TimeActionButton` ฟิกความกว้าง 320px ทำให้ล้นหรือจัดกึ่งกลางไม่กลมกลืน, และการจัดตำแหน่ง Greeting/Chip บนพื้นหลังมืดทำให้คอนทราสต์ลดลง
- **การแก้ไข:**
  - จัด Greeting (`Good morning, Jirawat`), วันที่ และ Status Chip (`Morning In`) ไว้บนพื้นผ้าใบสว่างด้านบน ให้คอนทราสต์ตัวอักษรและสีชิปคมชัดตามหลัก WCAG AA
  - ปรับ `_mobileClockPanel` (AmbientPanel) เน้นแสดงนาฬิกา Live Clock ชัดเจน ขนาดมุมโค้งมนสมส่วน ไม่มี negative offset
  - ปรับ `_mobileActionCard` แยกอิสระเป็นการ์ดขาวมนสวยงาม ไม่ซ้อนทับกรอบนาฬิกา
  - ปรับ `TimeActionButton` ให้ขยายเต็มการ์ดแบบ fluid `ConstrainedBox` และปรับ padding ให้พอดีกับหน้าจอมือถือ
  - สัดส่วนธีม 60/30/10: พื้นหลัง 60% ขาวนวลอมเทา, การ์ดนาฬิกา 30% Deep Navy, และปุ่ม/แอกเซนต์ 10% Turquoise
- **ผลทดสอบและการแสดงผล:**
  - รัน `flutter test test/ui_refresh_test.dart` ผ่านครบทั้ง 5 ข้อ (ทดสอบ `TODAY'S ACTIVITY` ไม่ตกขอบจอ, คอนทราสต์สี, คีย์บอร์ด)
  - รัน `attendance_screen_checkin_test.dart` และ `attendance_screen_progress_test.dart` รวม 16 ข้อผ่านทั้งหมด
  - Rebuild Debug APK สำเร็จ, ติดตั้งลงเครื่อง Emulator (Pixel 10 Pro XL API 35) ผ่าน `adb install -r`
  - ยืนยันการแสดงผลผ่าน framebuffer จริงของ Emulator ที่เวลา 10:57:04 (`attendance-screen-v2.png`) หน้าจอแสดงผลถูกต้อง ไม่มีองค์ประกอบทับซ้อน
  - ตรวจสอบ `README.md` แล้ว เนื้อหาภาพรวมยังคงถูกต้องสอดคล้องกับงาน

### 20 พฤศจิกายน 2026 — แก้ปุ่ม Check In ดูเหมือนหาย

- ตรวจ emulator จริง: ปุ่มไม่ได้ถูกถอด แต่แสดง Morning In เป็นสีเทาและไม่มีเหตุผลบนปุ่ม เพราะ latestCountedEvent ตรงกับช่วงปัจจุบัน ทำให้ผู้ใช้หา Check In ไม่พบ
- คืนชื่อการกระทำ Check In/Check Out แสดงชื่อช่วงเป็น hint; สถานะลงเวลาแล้วใช้เครื่องหมายถูก ข้อความ Already recorded และขอบ/ตัวอักษรชัดเจน ยังคงป้องกันส่งซ้ำ
- ขั้นตอนกล้อง/upload/submit/retry และ progress/UI เดิมผ่าน 15 ข้อ เพิ่ม regression test ให้ปุ่มลงเวลาแล้วต้องปรากฏและกดไม่ส่ง POST
- ตรวจและอัปเดต README.md; ไม่แก้ Backend/eligibility หรือข้อมูลการลงเวลา
- Regression/UI รอบเพิ่มผ่าน 5 ข้อ; analyzer ไม่มี error/warning มี info 4 ข้อ สร้างและติดตั้ง APK ใหม่แล้ว ตรวจ emulator จริงเห็น Check In พร้อม Morning In • Already recorded และเครื่องหมายถูก

### 20 พฤศจิกายน 2026 — Bottom Navigation micro interaction

- ดู GIF จริงจากลิงก์ Dribbble ที่ผู้ใช้ส่ง แล้วปรับเมนูล่างเป็นวงกลมลอยและรอยเว้าที่เคลื่อนพร้อมกัน พร้อมยกข้อความเมนูที่เลือก
- ใช้ native Flutter animation/custom painter ไม่เพิ่ม dependency; คงสี่ปลายทางและ desktop rail เดิม รองรับ keyboard, selected semantics และ reduced motion
- ทดสอบตำแหน่งระหว่างแอนิเมชัน การเปลี่ยนเป้าระหว่างทาง reduced motion และ callback indices พร้อม capture/navigation/accessibility เดิม รวม 8 ข้อผ่าน
- ตรวจ README.md/DESIGN.md และภาพ `.oil-ui/screenshots/nav-*.png` แล้ว
- Analyzer ไม่มี error/warning มี Material deprecation info 2 ข้อ; build/install APK ใหม่สำเร็จ และตรวจ emulator จริงจาก Attendance ไป Profile เห็นวงกลมย้ายมาหยุดตรง Profile แล้ว

### 20 พฤศจิกายน 2026 — แก้ emulator แสดง Profile รุ่นเก่า

- ผู้ใช้พบว่าแอพที่เปิดจริงยังแสดง CONTACT/ACCOUNT/SETTINGS แม้โค้ดเปลี่ยนแล้ว การยืนยัน hot restart รอบก่อนจึงไม่เพียงพอ
- Build APK ใหม่ ติดตั้งด้วย `adb install -r` โดยเก็บข้อมูลเดิม หยุด process เก่าและเปิดแอพใหม่
- ตรวจผ่านหน้าต่าง emulator จริงถึง Profile ของบัญชีที่ล็อกอินแล้ว ยืนยัน avatar สี mint และหัวข้อ Personal information / Employment / General ตรงกับโค้ดล่าสุด
- ตรวจ README.md แล้ว ภาพรวมและวิธีใช้งานไม่เปลี่ยน รอบนี้ไม่แก้โค้ดหรือ Backend

### 20 พฤศจิกายน 2026 — Profile ตามภาพอ้างอิง

- จัด avatar อักษรย่อ/ชื่อ/อีเมล/บทบาทแบบกึ่งกลาง แบ่งข้อมูลจริงเป็น Personal information, Employment และ General
- แถวข้อมูลใช้ icon tile และ label/value แบบซ้อน เลือกคัดลอกค่าได้ ไม่ตัดชื่อหรืออีเมลด้วย ellipsis
- คง fetchMe, refresh, error/retry, Settings placeholder และ logout เดิม ไม่เพิ่มเมนูแก้ไขหรือระบบบัญชีที่ยังไม่มี
- ตรวจ README.md/DESIGN.md และภาพ `.oil-ui/screenshots/profile-profile-mobile.png`; capture/navigation tests ผ่าน 2 ข้อ analyzer ไม่มี error/warning มี deprecation info 1 ข้อ
- Independent screenshot review: ลดระยะส่วนหัวและนำอีเมลซ้ำในรายการออก โดยเก็บอีเมลที่เลือกคัดลอกได้ใต้ชื่อ; capture รอบแก้ผ่านและตรวจภาพแล้ว

### 20 พฤศจิกายน 2026 — Soft layered UI ตามภาพอ้างอิงใหม่

- เพิ่ม AmbientPanel วาดพื้นหลังโค้งไล่แสงด้วย Flutter ใช้ร่วมใน Login, Attendance และ Pay; การตกแต่งถูกซ่อนจาก accessibility semantics
- ปรับการ์ดลงเวลาให้ซ้อนบน hero และเมนูล่างเป็นแคปซูลสีอ่อน เลือกเมนูด้วย navy/turquoise
- ตรวจภาพอิสระและปรับเงาที่หนักกับลายโค้งที่แข็งให้เบาลง คงข้อความจริงและพฤติกรรมเดิม
- ตรวจและอัปเดต README.md/DESIGN.md; ไม่เพิ่ม dependencies ไม่แก้ API/storage/สูตรเงินเดือน
- ก่อนเก็บรายละเอียดตาม review: screenshot/accessibility/pay-leave/navigation tests ผ่าน 9 ข้อ; analyzer ไม่มี error/warning มี info 6 ข้อ
- หลังเก็บรายละเอียดเงาและการ์ดซ้อน: screenshot/accessibility tests ผ่าน 5 ข้อ ตรวจภาพล่าสุดแล้ว
- Android debug build/install สำเร็จและเปิดแอพบน emulator แล้ว; analyzer รอบสุดท้ายไม่มี error/warning มี info 6 ข้อ

### 20 พฤศจิกายน 2026 — ปรับตามภาพอ้างอิง editorial/bento

- เพิ่มน้ำหนักตัวเลขเวลาและยอดเงิน จัด clock panel ใหม่ ปุ่มลงเวลา turquoise พร้อมข้อความ navy ลดกรอบซ้อนและเพิ่มมุมโค้งร่วมกัน
- ปรับ desktop panel ให้สูงตามเนื้อหาและเลื่อนหน้าจอสั้นได้ เปลี่ยน Refresh estimate เป็นปุ่มรองตาม independent visual review
- ตรวจ README.md และ DESIGN.md ให้ตรงกับงาน เปลี่ยนเฉพาะ presentation ไม่แก้สูตร/API/storage
- ภาพหลักฐานอยู่ `.oil-ui/screenshots/reference-*.png` ใช้ข้อมูลจำลองในการตรวจภาพ
- ทดสอบรอบแรก 13 ข้อผ่าน; หลังแก้ตาม review ทดสอบ capture/accessibility/pay-leave 8 ข้อผ่าน และ analyzer ไฟล์ที่แก้ไม่มี error/warning มี info 5 ข้อ
- Android debug build/install รอบสุดท้ายสำเร็จ และเริ่ม Flutter app บน emulator แล้ว

### 20 พฤศจิกายน 2026 — ปรับธีม 60/30/10 และตรวจ emulator

- ใช้ oil-ui และ ui-ux-pro-max ปรับขาวนวลอมเทา/navy/turquoise จาก shared tokens ลดกรอบการ์ด และเปลี่ยนปุ่มลงเวลาเป็นทรงสี่เหลี่ยมมน
- ปรับเมนูล่างและย่อ desktop panel ตาม independent screenshot review โดยคง API และสูตรเดิม
- ติดตั้ง Python 3.13.7 แบบ portable จาก python.org ที่ `.tools/python` และรันเครื่องมือค้นคำแนะนำของ ui-ux-pro-max ได้
- ตรวจ README.md และ DESIGN.md ให้ตรงกับธีมใหม่ ผลทดสอบรอบแรกผ่าน 13 ข้อ (รวม screenshot capture); analyzer ไฟล์ UI ไม่มี error/warning มี info 5 ข้อ
- Emulator ตอบ ADB และ boot สำเร็จ แต่แอพอยู่สถานะ stopped/background และ Flutter debug session เก่าหลุด จึงเปิดแอพและรัน debug ใหม่
- หลังปรับ desktop/ขนาดปุ่มรอบสุดท้าย screenshot capture และ accessibility tests ผ่าน 5 ข้อ; analyzer ไม่มี error/warning มี info 5 ข้อ; Android debug build และติดตั้งสำเร็จ
- หน้าระบบ NotificationShade ของ emulator ไม่ตอบสนองต่อการย้อนกลับ/ปัด จึง reboot Android โดยไม่ล้างข้อมูลแอพ
- หลัง reboot ยืนยันหน้า Sign in ธีมใหม่แสดงผล และช่อง Username รับ focus/เปิด keyboard ได้แล้ว ผู้ใช้ต้องเข้าสู่ระบบเพื่อทดสอบหน้าข้อมูลจริงต่อ

### 20 พฤศจิกายน 2026 — ทดลองสูตรเงินเดือนรายเดือน

- เปลี่ยนหน้า Pay estimate เป็นเงินเดือนจำลอง 13,000 บาท อ่านสแกนอัตโนมัติ คำนวณรายวันจาก 26 วัน และแสดงเวลาโบนัสหลัง 17:00 โดยไม่ตีราคาโบนัส
- อ้างอิงสูตรหาอัตรารายวันจากบทความ HumanSoft; 26 วันเป็นสมมติฐานของโปรเจค
- ตรวจ README.md และแก้ความสามารถที่เปลี่ยน; ไม่เปลี่ยน Backend หรือข้อมูลใบลา
- ทดสอบสูตรและหน้าจอที่เกี่ยวข้อง 18 ข้อผ่าน; analyzer ไฟล์ที่แก้ไม่มี error/warning

### 20 พฤศจิกายน 2026 — จัดเอกสารถาวร

- ใช้ README.md สำหรับภาพรวม และ TASK_STATUS.md สำหรับงานทำแล้ว/ยังไม่ทำ แก้ข้อมูลจำนวนแท็บและผลตรวจที่ล้าสมัยใน README
- เพิ่ม AGENTS.md เพื่อกำหนดให้อ่านและอัปเดตเอกสารหลักหลังการเปลี่ยนแปลงทุกครั้ง
- สรุปสถานะตั้งต้นจากโค้ดและบทสนทนา โดยแยกแผนเงินเดือนรายเดือน/bonus ออกจากฟีเจอร์ทดลองปัจจุบัน

### 20 พฤศจิกายน 2026 — ปรับ UI ด้วย Oil UI

- ปรับ shared theme, navigation, attendance action, Login และฟอร์ม Pay & Leave
- ปรับ keyboard activation, การตัดข้อความ และสถานะ disabled พร้อม focused tests ผ่าน 21 ข้อ
- คงบริการ API, models, environment, dependencies และสูตรคำนวณเดิ

### งานก่อนจัดทำบันทึกนี้

- ตรวจโปรเจค เตรียม Flutter/emulator ตั้ง IP ของ API และเพิ่มฟีเจอร์ทดลองค่าแรง/ใบลา ตามรายการทำแล้วด้านบน
- บันทึกย้อนหลังเป็นภาพรวม เนื่องจากไม่มีประวัติ version control ใน workspace นี้ที่ใช้ยืนยันวันที่ของแต่ละรายการ

### 20 พฤศจิกายน 2026 — ปุ่มลงเวลาวงกลมและไทม์ไลน์

- ทำแล้ว: ปรับปุ่ม Check In / Check Out เป็นวงกลม ลดขนาดแผงนาฬิกาบนมือถือ และเชื่อมสี่ช่วงเป็นไทม์ไลน์แสดง Recorded, Open, Passed และ Pending ทั้งมือถือและ desktop
- เวลาเปิดรอบถัดไปยังรอข้อมูลจาก Backend ตรวจฟิลด์สถานะพนักงานบน Pixel พบ currentWindowCode และ serverTime แต่ไม่มีเวลาเปิดรอบถัดไป แอปแสดงชื่อช่วงถัดไปเมื่อระบุได้ พร้อม Opening time unavailable
- ตรวจแล้ว: Flutter tests ผ่านทั้ง 111 ข้อรวมภาพจำลองและกรณีปิดส่งซ้ำ Analyzer รายงาน info 42 รายการ ไม่มี warning หรือ error ติดตั้ง debug APK แบบเก็บข้อมูลเดิมและตรวจพบ Check In กับ Opening time unavailable บน Pixel โดยไม่ได้ส่งรายการลงเวลาจริง
- ตรวจและปรับ README.md กับ DESIGN.md ให้ตรงกับหน้าใหม่

### 20 พฤศจิกายน 2026 — ขยายปุ่มหลักหน้า Attendance

- ขยายวงกลมจาก 156 เป็น 261 logical pixels บนจอกว้าง 390 เพิ่มขอบ deep navy ไอคอนและตัวอักษร ย่อนาฬิกาบนมือถือให้เหลือบรรทัดเดียวเมื่อพื้นที่พอ
- Flutter tests ผ่าน 111 ข้อ ตรวจภาพสถานะเปิดจากข้อมูลจำลองบนจอ 390 × 844 แล้ว ติดตั้ง APK และเปิดแอปบน Pixel emulator โดยเก็บข้อมูลเดิม
- ตรวจและอัปเดต README.md และ DESIGN.md ข้อจำกัดเรื่องเวลาเปิดรอบและการทดสอบลงเวลาจริงยังเหมือนเดิม

### 28 พฤศจิกายน 2026 — ปลดล็อกสแกนลงเวลาในแอปสำหรับโหมดช่างเมื่อยังไม่มี Job Code

- **ทำแล้ว:**
  - **ปลดล็อกปุ่มวงกลมหลักในโหมดช่าง (`lib/screens/attendance_screen.dart`, `lib/widgets/technician_attendance_section.dart`):**
    - สิ่งที่ทำ: ส่งสถานะช่วงเวลาลงเวลาที่เปิดอยู่ (`Morning In`, `Lunch Out`, `Afternoon In`, `Leave`) และ callback `_checkIn(windowCode)` เข้า `TechnicianJobActionZone` เพื่อเปิดให้กดสแกนลงเวลาผ่านแอปได้โดยตรง (`Scan · <Window>`) เมื่อยังไม่ได้เลือก Job Code
    - ปัญหาที่พบ → วิธีแก้ไข: เดิมปุ่ม `CHECK IN` โหมดช่างล็อกบังคับให้เลือก Job Code ก่อนเสมอ ทำให้วันที่ยังไม่มีงานเข้า (`NO JOBS AVAILABLE TODAY`) ช่างกดสแกนเข้างานผ่านแอปไม่ได้ทั้งที่ช่วง `MORNING IN` เปิดอยู่ → เพิ่มเงื่อนไขปลดล็อกปุ่มเมื่อช่วงเวลาลงเวลาเปิดอยู่และยังไม่เคยสแกนช่วงนั้น (ปรับ `_pendingLookup == null || absent` และใช้ `openAttendanceWindowKind == 'in'` เพื่อให้ `lunch_out` แสดงเป็น `Check Out` ตรงตามช่วงเวลา; เพิ่มเทสต์ใน `test/technician_attendance_test.dart`)
  - **ซิงก์สถานะสแกนลงเวลาแบบเรียลไทม์อัตโนมัติ (`lib/screens/attendance_screen.dart`):**
    - สิ่งที่ทำ: เพิ่ม `_ensureAttendancePolling()` และ `_pollAttendanceStatusSilently()` ดึง `/app-attendance/status` และ `/my-scans` เงียบๆ ทุก 15 วินาทีขณะเปิดแอปอยู่หน้าหลัก และรีเฟรชทันทีเมื่อสลับกลับเข้าแอป (`AppLifecycleState.resumed`) ทั้งบัญชี Office และ Technician พร้อมหยุด timer เมื่อพับแอป (`paused`/`detached`)
    - ปัญหาที่พบ → วิธีแก้ไข: เดิมระบบ poll อัตโนมัติเฉพาะรายการ Job Code ของช่าง ทำให้เวลาพนักงานไปสแกนที่เครื่องสแกนนิ้วแล้วกลับมาดูแอป สถานะปุ่มและไทม์ไลน์ไม่อัปเดตจนกว่าจะกด Refresh เอง → เพิ่ม foreground polling แยกเฉพาะสถานะสแกนและปิดอัตโนมัติใน Widget Test (`_isWidgetTest`) เพื่อไม่ให้ค้าง timer ในชุดทดสอบ
  - **สร้างเอกสาร Spec จัดระเบียบรายงานช่างสำหรับฝั่งเว็บ (`docs/REPORT_FORMAT_SPEC.md`):**
    - สิ่งที่ทำ: สรุป Marker หัวข้อใน `workDescription` (`[ปัญหาที่พบ / Issues]`, `[งานค้างต่อ / Recommendations]`, `[ส่งรายงานช้า / Late Report: +N min]`), ตัวอย่าง JSON จริง, และโค้ด TypeScript Parser พร้อมแนวทางแสดงผลแยกกล่องสีบนเว็บ
    - ปัญหาที่พบ → วิธีแก้ไข: ฝั่งเว็บรับข้อความรวมก้อนเดียวจาก `workDescription` จึงดูกลืนกัน → ทำไฟล์ Spec ส่งทีมเว็บแยกแสดงผลฝั่ง Frontend โดยไม่กระทบ Backend/Database เลย 100%
  - **ปรับรอบตัดเงินเดือนหน้า Pay Estimate เป็นตัดวันที่ 25 · เงินเข้าวันที่ 5 (`lib/models/payroll_calculator.dart`, `lib/screens/earnings_trial_tab.dart`):**
    - สิ่งที่ทำ: เพิ่ม `PayrollCycle` (`26 เดือนก่อน → 25 เดือนนี้`, `payday` วันที่ 5 เดือนถัดไป) พร้อมแถบ `payroll-cycle-banner` แสดงช่วงวันตัดรอบ, วันเงินเข้า, และตัวนับถอยหลัง โดยยังคงหน้า `History` เป็นเดือนปฏิทินตามเดิม
    - ปัญหาที่พบ → วิธีแก้ไข: (1) เดิมคำนวณวันที่ `1–สิ้นเดือน` ไม่ตรงรอบบริษัท และ (2) AI Subagent (`Payroll Cycle Auditor`) ตรวจพบเทสต์เก่าที่ใช้ `วันที่ 2 ของเดือนปฏิทิน` ตกนอกรอบเมื่อรันหลังวันที่ 25 รวมถึง `daysUntilPayday` ข้าม DST → ปรับใช้ `PayrollCycle.forDate(...)`, `DateTime.utc` ในการนับวัน, `AppStrings.monthShort` กันข้อความล้น และเพิ่ม unit tests (`test/payroll_calculator_test.dart`, `test/work_trial_screen_test.dart`, `test/pay_calculator_screen_test.dart`)
  - **สแกนและอุดช่องโหว่ + Human Error 7 จุด โดยไม่กระทบ UI/UX และ Backend (AI Subagents: Security & UX Auditors):**
    - สิ่งที่ทำ: (1) ล้าง `_cachedTeamMemberId` และ `lastDashboardData` ทั้งใน `AuthService._clearLocalSession()`, `switchToAccount()`, และ `AttendanceScreen._logout()` พร้อมยกเลิก Work Timer Notification; (2) ส่ง `authenticated: true` ให้ `POST /auth/logout` และเพิ่ม `.timeout(authRequestTimeout)` ใน `AuthService._request`; (3) ล้างคีย์ให้ครบใน `switchToAccount()` rollback เมื่อ `prev* == null`; (4) เพิ่ม `try/catch` ปิด `switching-account-dialog` ใน `ProfileScreen` ไม่ให้ค้าง; (5) ป้องกัน `TypeError`/`FormatException` ใน `AttendanceService` (`Map<String, dynamic>.from` และ `MediaType.parse` fallback); (6) เพิ่มตัวกันกดซ้ำ (`saving` ใน `PayrollManagementScreen._openItemDialog`, `_submitting` หลัง dialog ใน `TechnicianReportScreen._submit`); (7) หยุด `_techPollTimer` เมื่อแอปพับเข้า background
    - ปัญหาที่พบ → วิธีแก้ไข: เดิมสลับบัญชี/ออกจากระบบอาจเหลือ cache ช่างคนเก่า, dialog สลับบัญชีอาจค้างถ้า throw error, และกดบันทึกซ้ำเร็วๆ ในฟอร์มค่าแรง/รายงานอาจยิงซ้อน → อุดทุกจุดฝั่ง client โดยไม่แตะ UI/UX, Storage format, หรือ Backend API
  - **ขัดเกลา `AppBottomNav` ให้สมูทและมีมิติขึ้น (`lib/widgets/app_bottom_nav.dart`):**
    - สิ่งที่ทำ: ปรับจังหวะเลื่อนเป็น `380ms Curves.easeOutQuart`, เพิ่ม `AnimatedSwitcher` (`easeOutBack` + `FadeTransition`) ให้ไอคอนในฟองลอย, ไล่สี label ด้วย `Color.lerp`, เพิ่มขอบบางๆ (`cardBorder`) รอบ `_NavigationSurface` และเงาสองชั้น + ขอบ Teal จางๆ บนฟองลอย
    - ปัญหาที่พบ → วิธีแก้ไข: เดิมสีข้อความใต้ฟองตัดเปลี่ยนทันทีที่ `progress > 0.5` และตัวแถบไม่มีเส้นขอบแยกจากพื้นหลังในธีมสว่าง → ใช้ `Color.lerp` ไล่สีและเพิ่ม hairline stroke บน path รอยเว้าโดยคงทุก key และรองรับ reduced motion เต็มรูปแบบ
  - **เพิ่มการ์ด `ASSIGNED CREW` + ย่อรายชื่อทีม + สี Priority ตรงกับเว็บ (`lib/screens/technician_jobs_screen.dart`):**
    - สิ่งที่ทำ: เพิ่มการ์ด `ASSIGNED CREW (N)` (`Key('job-assigned-crew-card')`) แสดงชิปทีมช่างพร้อมอักษรย่อและไฮไลต์ป้าย `YOU / คุณ` ในหน้า `TechnicianJobDetailScreen`, ย่อรายชื่อบนการ์ดเป็น `A, B +N` เมื่อมี 3+ คน, และปรับสี `_priorityPill` (`urgent` แดง, `high` ส้ม, `medium` ฟ้า) ให้ตรงกับ `SYSTEM_OVERVIEW.md`
    - ปัญหาที่พบ → วิธีแก้ไข: เดิม `assignedToName` แสดงเป็นข้อความยาวบรรทัดเดียวทำให้ล้นเมื่อมีช่างหลายคนและไม่เน้นตัวผู้ใช้ → แยกเป็น `_parseCrewNames` + `_formatCompactCrew` และเพิ่มเทสต์ใน `test/technician_attendance_test.dart`
  - **อัปเดตป้ายเวอร์ชันใน Settings เป็น Beta (`lib/screens/settings_screen.dart`):**
    - สิ่งที่ทำ: เปลี่ยนข้อความแสดงเวอร์ชันใน `About` จาก `1.0.0 (Build 2026.11)` เป็น `1.0.0-beta (Build 2026.11)` (EN/TH/MS)
    - ปัญหาที่พบ → วิธีแก้ไข: แอปยังอยู่ในช่วงทดสอบภาคสนาม จึงติดป้าย `-beta` ให้ผู้ใช้และทีมเห็นชัดเจน
  - **เพิ่มหน้า `Help & Guide` / คู่มือ & คำถามที่พบบ่อย (`lib/screens/help_faq_screen.dart`, `lib/screens/settings_screen.dart`):**
    - สิ่งที่ทำ: สร้าง `HelpFaqScreen` แบบ Accordion แตะกาง/ยุบได้ 5 คำถามสำคัญสำหรับผู้ใช้จริง (สแกนแอปกับเครื่องนิ้ว, ขั้นตอนช่าง, ส่งรายงานก่อน 07:00 น., รอบเงินเดือน 26–25/เงินเข้าวันที่ 5 & ใบลา PDF, แก้ปัญหาเบื้องต้นกล้อง/GPS) รองรับ EN/TH/MS และทั้ง 3 ธีม เชื่อมเข้าจาก `Settings > ABOUT` พร้อมอัปเดต `PROJECT_STRUCTURE.md` และเพิ่มเทสต์ใน `test/settings_screen_test.dart`
    - ปัญหาที่พบ → วิธีแก้ไข: ช่วงปล่อย Beta พนักงานและช่างมักถามซ้ำเรื่องเครื่องสแกนนิ้ว, เวลาส่งรายงาน 07:00 น. และรอบตัดเงินเดือน → คัดเฉพาะ 5 ข้อสำคัญและย่อคำตอบให้กระชับ 1–2 ประโยคพร้อมพับเริ่มต้นเพื่อให้อ่านง่ายในหน้าเดียวโดยไม่ต้องแก้ Backend
  - **กรองงานที่ส่งรายงานจบแล้วออกจาก Notification งานใหม่ (`lib/screens/attendance_screen.dart`):**
    - สิ่งที่ทำ: เพิ่มเงื่อนไข `j.isSelectableForCheckIn` ใน `_pollTechnicianJobsSilently()` ตอนคำนวณ `newJobs`
    - ปัญหาที่พบ → วิธีแก้ไข: เดิม `newJobs` เช็กแค่ `!prevIds.contains(j.id)` ทำให้เมื่อ Backend ส่งงานเก่าที่ช่างคนนั้นส่งรายงานจบแล้วกลับมาในลิสต์ แอปเด้งแจ้งเตือน `New Job` หลอกทั้งที่หน้าจอขึ้น `NO JOBS AVAILABLE TODAY` → กรองด้วย `isSelectableForCheckIn` ให้แจ้งเตือนเฉพาะงานที่ทำได้จริง
- **ตรวจแล้ว:**
  - `F:\bin\flutter.bat analyze --no-fatal-infos`: 0 error, 0 warning (มีเฉพาะ SDK `material.dart` deprecation info)
  - `F:\bin\flutter.bat test test\settings_screen_test.dart`: ผ่านครบทุกข้อ (รวม `HelpFaqScreen`)
  - Build split release APK: `app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk` และติดตั้งลงเครื่องทดสอบ

### 27 พฤศจิกายน 2026 — จับคู่ teamMemberId + แยก Error 502 จากไม่มีงาน + ตรวจเทสต์ทั้งโปรเจกต์

- **ทำแล้ว:**
  - เพิ่มการดึง `GET /team-members` และ `_resolveTeamMemberFromList(...)` ใน `lib/services/technician_service.dart` เพื่อจับคู่ `core.users.id ↔ hr.team_members.id` (และชื่อช่าง) ให้การจัดหมวด `YOUR JOB` และ `teamMemberId` ที่ส่งเข้า `POST /work-sessions` แม่นยำตลอด
  - ปรับ `_getMyJobsFromNestApi` ให้โยน `TechnicianApiException` ทันทีเมื่อ `GET /work-orders` ตอบกลับ non-2xx (เช่น `502 Bad Gateway`) แทนการคืนลิสต์ว่าง และเพิ่มสถานะ **แตะเพื่อลองใหม่ (`onRetry: _loadInitial`)** ใน `TechnicianJobActionZone` (`lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`) เพื่อแยกชัดระหว่าง *"ยังไม่มีงานวันนี้"* กับ *"โหลดงานไม่สำเร็จจากเซิร์ฟเวอร์"*
  - เคลียร์ `use_null_aware_elements` lint ใน `lib/services/technician_service.dart` (8 จุด) และ `lib/services/attendance_service.dart` (5 จุด) จนทั้ง `lib/` เหลือ 0 non-`material.dart` issues
  - เปลี่ยนชื่อแอปใน `android/app/src/main/AndroidManifest.xml` เป็น `Cirrus EMS` และเพิ่มตัวกรองสถานะ (`All` / `Completed` / `In Progress`) + ปุ่ม `Retry` ใน `lib/screens/technician_history_screen.dart`
  - เพิ่มฟีเจอร์ในหน้า `Settings > SYSTEM`: **Device & Connection Check** (`lib/screens/device_check_screen.dart` ตรวจเซิร์ฟเวอร์ EMS `/health` แบบไม่โชว์ URL ดิบ, จัดชิดบนพร้อมเวลา `Last checked`, ตรวจสิทธิ์ GPS และกล้อง), สวิตช์ **Haptic Feedback** และ **New Job Alerts** (`lib/services/app_preferences_service.dart` + เชื่อมใน `lib/screens/attendance_screen.dart`), และหน้า **Storage & Cache** แบบกราฟวงแหวน Telegram-style (`lib/screens/storage_cache_screen.dart` แยกสัดส่วน Image Memory / Temp Camera Photos / PDF & Documents / Other Temp พร้อม Dialog ยืนยันก่อนล้างแคชโดยไม่หลุด session) พร้อมอัปเดต `AGENTS.md` และ `PROJECT_STRUCTURE.md`
  - ปรับระบบ **Switch Account** (`lib/services/auth_service.dart`, `lib/screens/profile_screen.dart`): หน้า Quick Sheet แสดงเฉพาะ **3 บัญชีล่าสุดที่สลับ** (พร้อมเลื่อนบัญชีที่สลับสำเร็จขึ้นอันดับ 1 อัตโนมัติ, เก็บประวัติได้สูงสุด 30 บัญชี) และเพิ่มหน้าแยก **All Switched Accounts** (`lib/screens/saved_accounts_screen.dart`) สำหรับค้นหา ลบ และสลับบัญชีทั้งหมดที่เคยเข้าใช้งาน
  - ปรับสัดส่วนฟอนต์ภาษาไทย (`IBMPlexSansThai`) ใน `lib/theme/app_theme.dart` และ `0.93` optical scale ใน `lib/main.dart` ให้สมสัดส่วนและไม่ตัดสระ/วรรณยุกต์ทั้งแอป
  - เพิ่มตัวช่วยสำหรับช่างหน้างาน: เพิ่มตัวเลือกขนาดตัวอักษร **`XL / ใหญ่มาก` (`1.24x`)** ใน `lib/services/theme_service.dart` + `lib/screens/appearance_settings_screen.dart` และระบบ **Auto-Save ร่างรายงานอัตโนมัติ** (`ems.reportDraft.<id>`, กู้คืน + ปุ่มล้าง + ลบอัตโนมัติเมื่อส่งสำเร็จ) ใน `lib/screens/technician_report_screen.dart` พร้อมเพิ่มเทสต์ใน `test/technician_attendance_test.dart`
  - ยืนยัน `Check-In` และ `Check-Out` จริงบน `api.cirrusmarine.site` สำเร็จแล้ว (`WO-000017`), ปรับ `_closeSessionViaNestApi` ให้ยิง `POST /work-sessions/:id/check-out` + `POST /work-sessions/:id/confirm-job-status` และ `POST /work-sessions/:id/break` ก่อน, ปรับ **`Take a Break`** ให้กดยืนยัน + GPS โดยไม่ต้องถ่ายรูป, และตัดฟิลด์ `findings` / `recommendations` ระดับบนออกจาก `POST /technician-reports` พร้อม auto-confirm job status อัตโนมัติก่อนส่งรายงาน
  - เพิ่ม **Dialog แจ้งเตือนกลางหน้าจอตอนเปิดแอป** (`pending-report-startup-dialog`) เมื่อช่างมีรายงานการทำงานที่ค้างส่ง กด **ตกลง (`OK`)** แล้วเด้งเข้าหน้า `TechnicianReportScreen` ของงานที่ค้างไว้ทันที (`lib/screens/attendance_screen.dart`)
  - ยืนยันการส่งรายงานการทำงานจริงบน `api.cirrusmarine.site` (`WO-000017`) สำเร็จแล้วหลังปรับ `confirm-job-status` retry ใน `lib/services/technician_service.dart`
  - ปรับหน้า `TechnicianHistoryScreen` (`lib/screens/technician_history_screen.dart`) ให้ **ซ่อนรายละเอียดรายงาน** (`workDescription`, `findings`, `recommendations`) เป็นค่าเริ่มต้นและแตะที่การ์ดเพื่อกาง/ย่อ (`Details` / `Hide`) พร้อมย่อ UUID ของเลขรายงานเป็น `#XXXXXXXX` เพื่อความกระชับ (อัปเดตเทสต์ใน `test/technician_attendance_test.dart`)
  - เสริมระบบป้องกัน **Human Error & System Error** ครบชุด: (1) `PopScope` เตือนก่อนกด Back หากแนบรูปถ่ายไว้ใน `TechnicianReportScreen`, (2) Dialog ยืนยันก่อนกด `Clear` ร่างรายงาน, (3) Dialog ยืนยันก่อนกด `Submit Work Report` พร้อมเตือนหากยังไม่มีรูปแนบ, (4) แจ้งเตือนก่อน Log Out / Switch Account ใน `ProfileScreen` เมื่อช่างยัง `ON SITE` หรือมีรายงานค้างส่ง (`TechnicianService.lastDashboardData`), (5) จำ `storageKey` ของรูปที่อัปโหลดแล้วใน `TechnicianReportScreen` เพื่อกันอัปโหลดซ้ำตอน Retry, (6) แจ้งเตือนแบบไม่บล็อกงานเมื่อจับพิกัด GPS ไม่ได้ (`LocationService` คืนค่า `null`), และ (7) แปลง error เครือข่าย/timeout/5xx เป็นภาษาที่อ่านเข้าใจง่ายผ่าน `AppStrings.friendlyError` (`lib/l10n/app_strings.dart`, `attendance_screen.dart`, `technician_report_screen.dart`, `technician_history_screen.dart`)
  - ปรับหน้า `ALL JOB CODES` (`lib/screens/technician_jobs_screen.dart`, `lib/services/technician_service.dart`, `lib/widgets/technician_attendance_section.dart`) แยกสถานะงานแบบ 3 กรณี: (1) ซ่อนงานที่ Backend ปิดแล้ว (`completed`/`closed`/`cancelled`), (2) ย้ายงานที่ช่างส่งรายงานเสร็จแล้ว (`Completed`) แต่เว็บยัง `OPEN` ไปอยู่หมวดล่าง **`SUBMITTED · AWAITING CLOSE`** พร้อมป้ายเขียว `REPORT SUBMITTED ✓` และล็อกไม่ให้กด Check-In ซ้ำ, (3) งานที่ส่งรายงานแบบ `In Progress` ยังอยู่ด้านบนเพื่อทำต่อได้ (เพิ่มเทสต์ใน `test/technician_attendance_test.dart`)
  - ปรับปุ่มโหมดช่างใน `TechnicianJobActionZone` (`lib/widgets/technician_attendance_section.dart`, `lib/screens/attendance_screen.dart`): หากช่างสแกนเข้างานวันนี้แล้ว (เช่น สแกนจากเครื่องสแกนนิ้ว) ปุ่มจะเปลี่ยนจาก **`Check In / เช็คอิน`** เป็น **`Start Job / เริ่มงาน`** อัตโนมัติ (เพิ่มเทสต์ใน `test/technician_attendance_test.dart`)
  - อัปเดตเทสต์กล้องเก่าที่ยังคาดหวังข้อความ `'Confirm'` ให้ตรงกับปุ่ม `'Use Photo'` ใน `test/attendance_camera_switching_test.dart` และ `test/attendance_screen_checkin_test.dart` และเพิ่มเทสต์ใน `test/settings_screen_test.dart` (Haptics, Clear Cache, DeviceCheckScreen)
  - **ลดขนาดแอปบนมือถือ (App Size Optimization) โดยคงคุณภาพ UI/ฟีเจอร์เดิม 100%:**
    - ตัด dependency ที่ไม่ได้ใช้งาน (`cupertino_icons`, `flutter_animate`) และ asset ที่ไม่ได้อ้างอิง (`lib/assets/Cirrus_app_logo.png`) ออกจาก `pubspec.yaml`
    - เปิด R8 code shrinking (`isMinifyEnabled = true`), resource shrinking (`isShrinkResources = true`), `localeFilters += listOf("en", "th", "ms")` และ `packaging.jniLibs.useLegacyPackaging = false` ใน `android/app/build.gradle.kts` พร้อม `android/app/proguard-rules.pro` (fallback ไปใช้ debug keystore เมื่อไม่มี `android/key.properties` สำหรับ build release ทดสอบในเครื่อง)
    - Build แบบ `--release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols` พร้อม `--tree-shake-icons` (ลด `MaterialIcons-Regular.otf` จาก 1,645,184 bytes เหลือ 22,192 bytes, ลดลง 98.7%)
  - **แจ้งเตือนไปสแกนเข้างาน + ล็อกหน้ารายงานการทำงานแบบเข้มงวด:**
    - แก้ `_hasScannedAttendanceToday` ใน `lib/screens/attendance_screen.dart` ให้ตรวจ `workDate`/`scannedAt` ของวันนี้จริง (ไม่ดึงสแกนค้างจากวันก่อนมาขึ้นปุ่ม `Start Job`), เพิ่มข้อความเตือนสแกนเข้างานใน SnackBar เมื่อมี Job Code ใหม่เข้า และเพิ่มแบนเนอร์ `technician-scan-reminder-banner` ใน `lib/widgets/technician_attendance_section.dart` แสดงตลอดเมื่อวันนี้ยังไม่ได้สแกนเข้างาน (ทั้งกรณีมี Job Code และยังไม่มี Job Code) พร้อมแปลข้อความ error `MORNING_IN` ใน `lib/l10n/app_strings.dart`
    - ล็อกหน้ารายงานการทำงานแบบเข้มงวด: `PopScope(canPop: false)` บน `pending-report-startup-dialog`, ซ่อนปุ่ม Back บน AppBar และบล็อก `PopScope` (`report-locked-snackbar`) ใน `lib/screens/technician_report_screen.dart` จนกว่าจะส่งรายงานสำเร็จ, เปิดผ่าน `rootNavigator: true` พร้อม `_reportScreenOpen` กัน background poll ซ้อน และเพิ่ม `WidgetsBindingObserver` flush ร่างรายงานทันทีเมื่อแอปเข้า `inactive`/`paused` (รองรับกรณีปัดแอปทิ้ง)
  - **แจ้งเตือนจับเวลาทำงานสดบนแถบ Status Bar / Notification ของ Android (`Chronometer`):**
    - เพิ่ม `MethodChannel('com.cirrusgroup.ems/work_timer')` ใน `android/app/src/main/kotlin/com/cirrusgroup/ems/MainActivity.kt` และสิทธิ์ `POST_NOTIFICATIONS` ใน `android/app/src/main/AndroidManifest.xml` (ขอสิทธิ์อัตโนมัติบน Android 13+) แสดง notification แบบ `setUsesChronometer(true)` + `setOngoing(true)` นับเวลาต่อเนื่องตาม `checkInAt` ของ `activeSession` แม้พับแอป
    - สร้าง `lib/services/work_timer_notification_service.dart` และเชื่อมใน `lib/screens/attendance_screen.dart` (แสดงเมื่อมี `activeSession`, ยกเลิกเมื่อ `Break` / `Check Out`) และ `lib/screens/profile_screen.dart` (ยกเลิกเมื่อ Log Out)
  - **ชุดไฟล์ SQL Migration & API Spec สำหรับทีม Backend (`sql/`):**
    - สร้าง `sql/001_employee_payroll_items.sql` (idempotent migration สร้างตาราง `hr.employee_payroll_items` + index + seed component มาตรฐาน 3 ตัวใน `hr.payroll_components`)
    - สร้าง `sql/PAYROLL_API_SPEC.md` (สเปก 6 endpoints และ RBAC สำหรับเชื่อมเมนู `Payroll & Deductions`)
  - **ปรับ UI หน้า Local Leave (`lib/screens/leave_trial_tab.dart`, `lib/screens/leave_drafts_screen.dart`):** ลบปุ่ม `View all drafts` ซ้ำซ้อนด้านล่างออก คงไว้เฉพาะลิงก์ `View all (N) >` ด้านบนหัวข้อ `YOUR LEAVE DRAFTS`, ซ่อนปุ่ม `Cancel draft` พร้อมแสดงป้าย `Passed / ผ่านวันที่ลาแล้ว` สำหรับใบลาที่ผ่านวันที่ลาไปแล้ว, แยกการ์ดหัวข้อ `AmbientPanel` ออกจากฟอร์ม `Card` ไม่ให้ซ้อนขอบ, เปลี่ยน `One day` เป็น `Switch.adaptive` พร้อมซ่อนช่อง `End date` เมื่อเลือกวันเดียว, จัดชิปเหตุผลให้อยู่แถวเดียวเลื่อนแนวนอนได้ และปรับปุ่ม `View PDF` เป็น `OutlinedButton.icon` ทรง pill
  - **QoL ใช้งานจริง (`lib/screens/technician_report_screen.dart`, `lib/screens/main_shell.dart`, `lib/screens/profile_screen.dart`):** แสดงความคืบหน้าการอัปโหลดรูปทีละรูป (`กำลังอัปโหลดรูป 1/4...`) บนปุ่มส่งรายงาน, เพิ่ม `PopScope` กันเผลอปัดขอบจอกลับในหน้าหลัก (`กดย้อนกลับอีกครั้งเพื่อออกจากแอป` ภายใน 2 วินาที), และแสดง Dialog โหลดแจ้งชื่อบัญชีระหว่างสลับบัญชี (`ท่านกำลังสลับไปใช้บัญชี ...`)
  - **สรุปสถิติการเข้างานรายเดือนบนหน้า History (`lib/screens/history_screen.dart`):** เพิ่มการ์ด Insights 2×2 (`Work days`, `Late`, `Early leave`, `Overtime`) ใต้การ์ดชั่วโมงทำงาน พร้อมแตะกรองวันที่มีสาย/ออกก่อน/OT, ปุ่มลัด `This month / เดือนนี้` ใต้ตัวเลือกเดือน, และป้ายสรุปบนการ์ดรายวัน (`Late` / `Early leave (HH:mm)` / `OT`)
  - **ดึงฐานเงินเดือนจาก `GET /compensation` (`lib/services/payroll_service.dart`, `lib/screens/earnings_trial_tab.dart`):** ให้ `PayrollService.getMyPayrollConfig()` ข้าม `GET /payroll/my-config` บนเซิร์ฟเวอร์จริง (เรียกเฉพาะ Local Bridge) เพื่อไม่ให้ไปชน route `@Get('payroll/:id')` จนเกิด error `invalid input syntax for type uuid: "my-config"` และยิง `GET /compensation` ตรงแทน (เพิ่มเทสต์ใน `test/payroll_management_test.dart`)
  - **ข้อมูลเรือและอุปกรณ์ในหน้า Job Details (`lib/services/technician_service.dart`, `lib/screens/technician_jobs_screen.dart`):** ดึงรายละเอียดเรือ (`/vessels`) และอุปกรณ์ (`/assets`) มาแสดงเป็นการ์ด `VESSEL & EQUIPMENT` ใน `TechnicianJobDetailScreen` (ประเภทเรือ, รุ่น, ทะเบียน/IMO, ชื่ออุปกรณ์, รุ่น, Serial No.) พร้อมเพิ่มเทสต์ใน `test/technician_attendance_test.dart`
  - **แจ้งเตือน Job Code ใหม่แบบ Heads-Up + สั่น (`MainActivity.kt`, `AndroidManifest.xml`, `work_timer_notification_service.dart`, `attendance_screen.dart`):** เพิ่มช่อง Notification `cirrus_new_jobs` (`IMPORTANCE_HIGH` + `VIBRATE`) เด้งเตือนพร้อมสั่นแม้อยู่นอกแอป/พับแอป/ล็อกจอ (แตะเปิดเข้าหน้างานได้ทันที)
  - **กำหนดส่งรายงานก่อน 07:00 น. วันถัดไป + นับนาทีสาย (`technician_service.dart`, `technician_report_screen.dart`, `attendance_screen.dart`):** เพิ่ม `reportDeadlineLocal`, `reportLateMinutes()`, `reportRemainingTime()` บน `TechnicianWorkSession`, แสดงแบนเนอร์เตือนเวลาที่เหลือหรือจำนวนนาทีที่เกิน 07:00 น. บนหน้ารายงานและ Dialog เปิดแอป และแนบ `[ส่งรายงานช้า / Late Report: +N min]` ใน `workDescription` เมื่อเกินกำหนด (เพิ่ม unit/widget tests ใน `test/technician_attendance_test.dart`)
  - **ล้าง Job Code ที่ส่งรายงานเสร็จแล้วออกจากหน้า Attendance อัตโนมัติ + หน้าต่างยินดีเมื่อจบงาน (`lib/screens/attendance_screen.dart`):**
    - ใน `_loadInitial()`, `_pollTechnicianJobsSilently()` และ `_openTechnicianReport()` ให้เคลียร์ `_selectedTechJob` ทันทีเมื่องานนั้นมี `isSelectableForCheckIn == false` เพื่อไม่ให้งานที่ `Completed` ค้างอยู่บนปุ่ม `START JOB`
    - เพิ่ม AlertDialog แสดงความยินดี (`Key('job-completed-dialog')`, `Job Completed!` / `ยินดีด้วย! จบงานเรียบร้อยแล้ว`) พร้อม Haptic Feedback และปุ่ม `เยี่ยมเลย / Great!` (`Key('job-completed-ok-button')`) เมื่อช่างกดจบงานแบบ `completed` และส่งรายงานการทำงานสำเร็จ (เพิ่มเทสต์ใน `test/technician_attendance_test.dart`)
  - **เพิ่มกติกาการบันทึกเอกสาร `.md` (`AGENTS.md`):** ปรับกติกาใน `AGENTS.md` ให้บันทึกอัปเดตระบุทั้ง **สิ่งที่ทำ/สิ่งที่เปลี่ยน** คู่กับ **ปัญหาที่พบและวิธีแก้ไข** ในความยาวระดับปานกลาง กระชับ ตรงประเด็น ไม่เวิ้นเว่อ (แก้ปัญหาการจดแค่รายการที่ทำแล้วไม่เห็นสาเหตุและวิธีแก้ย้อนหลัง)
  - **เพิ่ม UI/UX Micro-Animations 6 จุด (Zero New Packages + 60fps Safe):**
    - สิ่งที่ทำ: (1) เพิ่ม `_LivePulseDot` ข้างป้าย `ON SITE` และ `AnimatedSize`/`AnimatedSwitcher` สลับการ์ดสถานะใน `lib/widgets/technician_attendance_section.dart`; (2) แยก `JobCompletedDialog` (`lib/widgets/job_completed_dialog.dart`) พร้อม `_ConfettiBurstPainter` (1.2 วินาทีจบในตัว) และไอคอน `elasticOut`; (3) เพิ่ม `AnimatedSwitcher` ชื่อเดือน + `TweenAnimationBuilder<int>` นับชั่วโมงและ Insights 2×2 ใน `lib/screens/history_screen.dart`; (4) เพิ่ม `AnimatedRotation` ลูกศรกางรายละเอียดใน `lib/screens/technician_history_screen.dart`; (5) เพิ่ม pop-in รูปถ่าย + แถบความคืบหน้าการอัปโหลดบนปุ่มส่งรายงานใน `lib/screens/technician_report_screen.dart`; (6) เปิด `themeAnimationDuration: 260ms` ใน `lib/main.dart`
    - ปัญหาที่พบ → วิธีแก้ไข: แอนิเมชันวนซ้ำอาจทำให้ `tester.pumpAndSettle()` ค้าง และอาจกินแบตถ้าไม่แยก layer → ป้องกันใน `_LivePulseDot` ด้วยการปิด loop เมื่ออยู่ใน Widget Test หรือเปิด Reduced Motion พร้อมครอบ `RepaintBoundary` และให้ confetti ใน `JobCompletedDialog` เล่น `forward()` รอบเดียวแล้วหยุด
  - **ซ่อนงานที่ส่งรายงานจบแล้วออกจากหน้า `ALL JOB CODES` และการ์ดเลือกงานหน้า Attendance (`lib/screens/technician_jobs_screen.dart`, `lib/widgets/technician_attendance_section.dart`):**
    - สิ่งที่ทำ: กรอง `isSubmittedAwaitingClose` ออกจากทั้ง `myJobs` และ `otherJobs` พร้อมลบหมวด `SUBMITTED · AWAITING CLOSE` ใน `TechnicianJobsScreen` และปรับ `TechnicianJobActionZone` (`_jobSelectorCard`) ให้คำนวณ `openJobs` (เฉพาะงานที่ยังไม่ส่งรายงานจบและยังไม่ปิด) แทน `jobs.length`
    - ปัญหาที่พบ → วิธีแก้ไข: งานที่ช่างส่งรายงานจบแล้ว (`WO-000018`, `WO-000019`) แต่เว็บยังไม่ปิดใบงานยังทำให้ปุ่มเลือกงานขึ้น `Tap to view all Job Codes (2)` และโชว์ค้างในหน้ารายการงาน → กรอง `openJobs` ทั้งสองจุดให้เหลือเฉพาะงานที่ยังทำได้จริง เมื่อไม่มีงานค้างจะแสดง `No jobs available today` (อัปเดตเทสต์ใน `test/technician_attendance_test.dart`)
- **ตรวจแล้ว:**
  - `F:\bin\flutter.bat analyze --no-fatal-infos`: 0 error, 0 warning (มีเฉพาะ SDK `material.dart` deprecation info)
  - `F:\bin\flutter.bat test test\technician_attendance_test.dart test\settings_screen_test.dart test\ui_refresh_test.dart`: ผ่านครบ **40/40** ข้อ
  - Build split release APK: `app-arm64-v8a-release.apk` **22.0 MB**, `app-armeabi-v7a-release.apk` **20.2 MB**, `app-x86_64-release.apk` **23.4 MB**
  - ติดตั้ง `app-x86_64-release.apk` และเปิดแอปบน `emulator-5554` สำเร็จ
- **ตรวจ `README.md`:** ตรวจแล้วไม่มีผลกระทบต่อภาพรวม (`อัปเดตล่าสุด: 27 พฤศจิกายน 2026` ตรงแล้ว)

### 26 พฤศจิกายน 2026 — โหมดช่าง Check-In / Break พัก / Check-Out + แนบรูปและปัญหาที่พบในหน้ารายงานการทำงาน

- **ทำแล้ว (โหมดช่าง & รายงานการทำงาน):**
  - ปรับ flow โหมดช่าง (`Technician` & `Admin`) เป็น **Check-In → Break พัก (พร้อมปุ่ม "จะจบงานเลยไหม?" / กลับมาทำงานต่อ) → Check-Out** และเพิ่ม endpoint `/technician/break` + `/technician/end-from-break` ใน `.tools/ems_local_server.js` โดยคงสูตร OT/Bonus หลัง 17:00 น. ตามเดิม
  - อัปเกรดหน้า `TechnicianReportScreen` (`lib/screens/technician_report_screen.dart`): เพิ่มการ์ด **รูปภาพการทำงาน (`WORK PHOTOS`)** กดถ่ายรูปผ่าน `AttendanceCameraScreen` แนบได้สูงสุด 4 รูปพร้อม thumbnail ลบออกได้ และอัปโหลดผ่าน `AttendanceService.uploadAttendancePhoto(...)` ส่ง array ไปเก็บใน `operations.technician_reports.photos` (jsonb) โดยไม่แก้ schema DB
  - ปรับการ์ด **ปัญหาที่พบระหว่างทำงาน (`PROBLEMS / ISSUES ENCOUNTERED`, `Key('report-findings-field')`)** ให้ชัดเจนขึ้น พร้อมแสดงจำนวนรูป (`photoCount`) และกรอบไฮไลต์ปัญหาที่พบในหน้า `TechnicianHistoryScreen` (`lib/screens/technician_history_screen.dart`)
  - เพิ่ม **ตัวนับเวลาทำงานแบบเรียลไทม์ (`_TechnicianWorkTimer`, `HH:MM:SS`)** ครอบด้วย `RepaintBoundary` ในการ์ด `ON SITE` หลังช่างกด Check In (`lib/widgets/technician_attendance_section.dart`)
  - สลับ `.env` ไปใช้ **`https://api.cirrusmarine.site/api/v1/ems`** และเพิ่ม **NestJS Direct Endpoint Adapter** ใน `lib/services/technician_service.dart` ให้ fallback อัตโนมัติเมื่อเจอ `404` จาก `/technician/*` ไปเรียก `/work-orders`, `/work-assignments`, `/work-sessions`, `/technician-reports` โดยตรง (รองรับทั้ง `camelCase` และ `snake_case`)
  - เพิ่ม **Real-time Job Watcher** ใน `lib/screens/attendance_screen.dart` (silent poll ทุก 15 วินาที + รีเฟรชทันทีเมื่อสลับกลับเข้าแอป) เมื่อพบ Job Code ใหม่จะสั่นแจ้งเตือน (`HapticFeedback.heavyImpact`), เด้งแถบแจ้งเตือน `มี Job Code ใหม่เข้า: ...`, และอัปเดตรายการ + red badge อัตโนมัติทันที
  - แก้การจับคู่ช่างกับงานบน `api.cirrusmarine.site`: ตรวจ JSON จริงผ่าน log ชั่วคราว (ลบออกแล้ว) พบว่า `GET /work-orders` ส่งช่างมาใน **`technicians: [{id, name}]`** และ `GET /work-assignments` คืน 0 รายการ จึงเพิ่ม `_parseTechnicians()` อ่าน array นี้ (จับคู่ด้วย `core.users.id` + fallback username/ชื่อ เช่น `Bom V.2`), แสดงชื่อช่างทุกคนในช่อง Assigned Technician และดึง `GET /work-orders/:id` เพิ่มตอนเปิดหน้ารายละเอียดงาน
  - เพิ่มการดึงข้อมูล **ชื่อเรือ (`vesselName`) และโปรเจกต์ (`projectName`)** จาก `/projects`, `/vessels`, `/assets` บน `api.cirrusmarine.site` มาแสดงใน 3 จุด (หน้า All Job Codes ทั้ง `YOUR JOB` และ `OTHER JOBS`, หน้า Job Details แถว `Vessel`/`Project`, และหน้า Attendance ทั้งการ์ดรายละเอียดงานที่เลือกและสถานะ `ON SITE`) พร้อมป้ายชื่อเรือสี Turquoise ทึบแบบกะทัดรัด กล่องรายละเอียดสรุปบนการ์ด และ **Dialog ยืนยันก่อนเลือก Job Code (`confirm-job-selection-dialog`, มีปุ่ม `×` และ `No / Yes` คู่กัน)** เพื่อป้องกัน human error ก่อนเด้งกลับหน้า Check In
  - แก้ `uploadRequestId` ในการอัปโหลดรูปทั้งหมดของโหมดช่าง (`Check In`, `Break`, `Resume`, `Check Out`, และรูปรายงานการทำงาน) ให้ส่งเป็น **UUID v4 (`const Uuid().v4()`)** ตรงตาม validation ของ `POST /storage/uploads` บน `api.cirrusmarine.site`
  - ปรับ payload ของ `POST /work-sessions` (`_checkInViaNestApi`) ใน `lib/services/technician_service.dart` ให้ตรงกับ NestJS DTO (`workOrderId`, `teamMemberId`, `createdBy`, `notes` รวมพิกัด GPS), สั่งลงเวลาเข้างาน (`POST /app-attendance/events`) **ก่อน** สร้าง work session, และรองรับ `teamMemberId` ตอนดึง sessions/history (ใช้โหมดเชื่อม API จริง 100% บน `https://api.cirrusmarine.site/api/v1/ems` โดยไม่เก็บ session/report ปลอมในเครื่อง)
  - ปรับการส่งรายงานการทำงาน (`POST /technician-reports`) ใน `lib/services/technician_service.dart` ให้จัดรวมข้อความ (`[ปัญหาที่พบ / Issues]` และ `[งานค้างต่อ / Recommendations]`) ต่อท้ายใน `workDescription` อย่างเป็นระเบียบควบคู่กับฟิลด์ `findings`, `recommendations` และ `photos` หลังช่างกดจบงาน (Check-Out) และตัดฟิลด์ `projectId` ออกจาก payload หลังทดสอบจริงบน `api.cirrusmarine.site` พบว่า DTO ไม่อนุญาต (`property projectId should not exist`) — ตรวจ `README.md` แล้วไม่มีผลกระทบต่อภาพรวม
  - อัปเดต `start_emulator_and_backend.bat` ให้เช็กสถานะ `https://api.cirrusmarine.site/api/v1/ems/health` โดยตรงแทน Local Node Bridge, สร้างไฟล์ log ยิง API จริงที่ `problem/backend_api_error.log`, และอัปเดต `problem/BACKEND_INTEGRATION_REQUEST.md` (เพิ่ม log จริงและผลเทสต์ DTO ของ `POST /technician-reports` ที่ผ่านแล้ว — ตรวจ `README.md` แล้วไม่มีผลกระทบต่อภาพรวม)
  - เพิ่มและนำเมนูชั่วคราว **`Test Work Report Form`** ใน `Settings > TECHNICIAN` (`lib/screens/settings_screen.dart`) ออกเรียบร้อยแล้ว หลังใช้ทดสอบยืนยันบน `api.cirrusmarine.site` ว่า DTO ของ `POST /technician-reports` ผ่าน validation ครบถ้วน (ตรวจ `README.md` แล้วไม่มีผลกระทบต่อภาพรวม)
  - สร้างเอกสารส่งทีมเว็บ/Backend ที่ `docs/TECHNICIAN_API_GUIDE.md`
  - สร้างแผนผังระบบแบบมินิมอล 1 หน้าจอไว้ที่ `docs/attendance_flow_preview.html`
- **ตรวจแล้ว:**
  - `node --check .tools/ems_local_server.js` ผ่าน และรีสตาร์ท Local EMS Bridge บนพอร์ต 3000 แล้ว
  - `F:\bin\flutter.bat analyze lib/screens/technician_report_screen.dart lib/screens/technician_history_screen.dart lib/services/technician_service.dart test/technician_attendance_test.dart`: 0 error, 0 warning (มีเฉพาะ SDK `material.dart` deprecation info 3 รายการ)
  - `F:\bin\flutter.bat test test/technician_attendance_test.dart`: ผ่านครบ 7/7 ข้อ (รวมตรวจปุ่มแนบรูปการทำงาน, ช่องกรอกปัญหาที่พบ, และการแสดงจำนวนรูป/ปัญหาที่พบในหน้าประวัติรายงาน)
  - ตรวจและอัปเดต `README.md` ให้ตรงกับฟีเจอร์ล่าสุดแล้ว
