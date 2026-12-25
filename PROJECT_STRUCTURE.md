# แผนที่โครงสร้างโปรเจกต์ Cirrus EMS

อัปเดตล่าสุด 25 ธันวาคม 2026

เอกสารนี้ช่วยค้นหาตำแหน่งโค้ดสำหรับผู้พัฒนาและ AI agent อ่าน [README.md](README.md) เพื่อเข้าใจการทำงานและวิธีรัน อ่าน [TASK_STATUS.md](TASK_STATUS.md) เพื่อดูสถานะล่าสุด และอ่าน [AGENTS.md](AGENTS.md) สำหรับกติกาการแก้ไข ใช้ [DESIGN.md](DESIGN.md) เมื่อปรับ UI

โปรเจกต์เป็น Flutter app ฝั่งพนักงาน ใช้ EMS Backend ภายนอก โฟลเดอร์นี้ไม่มี source code ของ Backend หรือฐานข้อมูล ชื่อ package ของ Flutter คือ `cirrus_app` และ Android application ID คือ `com.cirrusgroup.ems`

## ภาพรวมการทำงาน

บันทึกส่งทีม Backend เรื่องสิทธิ์ช่างและ API วันที่ 30 พฤศจิกายนอยู่ที่ `problem/backend_diagnostic_2026-11-30.txt`

บันทึกภาษาอังกฤษสำหรับตรวจฐานเงินเดือนและข้อมูลหลังบัตร Pay อยู่ที่ `problem/pay_card_backend_diagnostic_2026-11-30.txt`

คำขอให้เว็บแสดงสถานะความคืบหน้างานแยกจากสถานะรายงานอยู่ที่ `problem/WORK_REPORT_PROGRESS_FOR_BACKEND.md`

`problem/backend_scheduled_job_report_draft.patch` เป็นร่างแก้ Backend สำหรับรายงาน Scheduled Job ใช้ตรวจทานและทดสอบเพิ่มเติมก่อนนำขึ้นระบบ ไม่ได้ deploy

ต้นแบบใน `prototypes/sonar/` รวมโลโก้แอปบนหน้าปัดโซนาร์และป้ายโลโก้ Cirrus Group ไว้ในฉากเดียวกัน เปิดแก้ใน Blender 5.1.2 ได้จาก [Cirrus Sonar.blend](prototypes/sonar/Cirrus%20Sonar.blend) ดู [ภาพนิ่ง](prototypes/sonar/preview.png) หรือ [คลิปวน 4 วินาที](prototypes/sonar/sonar-loop.mp4) ได้จากกล้องเดียวกัน โฟลเดอร์นี้อยู่นอกชุด assets ของ Flutter

`lib/main.dart` โหลด `.env` และเปิด `SplashScreen` ซึ่งตรวจ session ผ่าน `AuthService` แล้วนำไปหน้า Login หรือ `MainShell` ภายใน shell มี Attendance, History, Pay & Leave และ Profile

Attendance ส่งรูปและ event ผ่าน `AttendanceService` พร้อมจัดการรายการค้าง History อ่าน attendance records และ scan events จากคนละ endpoint ส่วน Pay estimate อ่าน scan events และคำนวณในแอป เงินเดือนอ่านจาก `GET /compensation/current` หลังยืนยันผู้ใช้ผ่าน `GET /auth/me`; คำขอลาอ่าน/ส่งผ่าน `/leave` และแบบร่างลาเก็บในเครื่อง โดยไม่มีการคำนวณยอดวันลาคงเหลือ

## โฟลเดอร์ระดับบนสุด

| ตำแหน่ง | หน้าที่ |
| --- | --- |
| `lib/` | โค้ด Dart หลักของแอป |
| `test/` | unit tests, widget tests และ test support |
| `assets/icon/` | ภาพต้นทางสำหรับสร้าง Android launcher icon |
| `assets/fonts/` | Bebas Neue, IBM Plex Sans Thai (4 น้ำหนัก), Sarabun และ TH Sarabun PSK (Regular/Bold สำหรับแบบฟอร์มใบลาไทย PDF) |
| `assets/manual/` | ภาพหน้าจอจริง 26 ภาพ (`step_01.png`–`step_26.png`) สำหรับคู่มือการใช้งานช่างทั้งในแอปและ PDF |
| `android/` | Android runner, Gradle, manifest, activity และ resources |
| `ios/` | iOS runner, Xcode project, Info.plist และ assets |
| `web/` | Web entry HTML, manifest และ icons |
| `windows/`, `linux/`, `macos/` | runner และ build configuration ของแต่ละ desktop platform |
| `docs/superpowers/` | แผนและข้อกำหนดงานทดลองที่บันทึกไว้ในอดีต ใช้ README และ TASK_STATUS ตรวจสถานะปัจจุบันประกอบ เพราะสูตรอาจเปลี่ยนแล้ว |
| `sql/` | ไฟล์ SQL migration (`001_employee_payroll_items.sql`) และเอกสารสเปก API (`PAYROLL_API_SPEC.md`) สำหรับส่งให้ทีม Backend เปิดใช้งานระบบ Payroll & Deductions |
| `.agents/skills/` | คำแนะนำ skill ภายในโปรเจกต์ รวม Official `flutter/skills` และ `dart-lang/skills` สำหรับ AI agent (ไม่ถูกรวมใน APK) |
| `.tools/python/` | Python portable สำหรับเครื่องมือด้านการออกแบบ |
| `.tools/ems_local_server.js` | Local EMS API Bridge พอร์ต `3000` สำหรับเชื่อมฐานข้อมูล PostgreSQL `cirrus_02` ในเครื่องพัฒนา |
| `start_emulator_and_backend.bat` | สคริปต์ดับเบิลคลิกสำหรับเปิด Local EMS Bridge + Android Emulator (`Pixel_10_Pro_XL_API_35`) และเปิดแอป Cirrus EMS อัตโนมัติ |
| `.oil-ui/screenshots/` | ภาพสำหรับตรวจ UI และอ้างอิง บางภาพอาจมีข้อมูลผู้ใช้จริง |
| `build/`, `.dart_tool/` | ผล build และข้อมูลที่ Flutter/Dart สร้างขึ้น |

## ไฟล์ระดับบนสุด

| ไฟล์ | หน้าที่ |
| --- | --- |
| `README.md` | ภาพรวม ความสามารถ API configuration และวิธีรัน |
| `TASK_STATUS.md` | งานที่ทำแล้ว งานค้าง ข้อจำกัด ผลตรวจ และประวัติ |
| `CHANGELOG.md` | ร่างบันทึกการเปลี่ยนแปลงตามเวอร์ชัน (ยังไม่เผยแพร่ รอปล่อยเวอร์ชันถัดไป เช่น `1.0.1`) |
| `DESIGN.md` | แนวทางธีมและ UI |
| `AGENTS.md` | กติกาสำหรับผู้พัฒนาและ agent |
| `PROJECT_STRUCTURE.md` | แผนที่โฟลเดอร์และไฟล์ฉบับนี้ |
| `pubspec.yaml` | Flutter dependencies, assets, SDK constraint และ launcher icon configuration |
| `pubspec.lock` | เวอร์ชัน dependencies ที่ resolve แล้ว |
| `.env` | ค่า API base URL ที่โหลดโดย `main.dart` และประกาศเป็น asset ใน `pubspec.yaml` |
| `analysis_options.yaml` | กฎวิเคราะห์ Dart |
| `.gitignore`, `.metadata` | การละเว้นไฟล์ของ Git และ metadata ของ Flutter |
| `flutter_01.log`, `flutter_02.log` | log จากการรันที่ผ่านมา |
| `.flutter-plugins-dependencies` | ข้อมูล plugins ที่ Flutter สร้าง |

## หน้าจอใน `lib/screens/`

| ไฟล์ | หน้าที่ |
| --- | --- |
| `splash_screen.dart` | Animated Welcome Splash 3 จังหวะ (1.25 วิ, 60fps) พร้อมตรวจ/กู้ session แล้วเฟดไป Login หรือ MainShell |
| `login_screen.dart` | ฟอร์มเข้าสู่ระบบ (ปุ่มหมุน 350ms + เฟด 260ms), สถานะโหลด, ข้อผิดพลาด และนำทางเข้า `CirrusBrandTransitionScreen` เมื่อ login สำเร็จ |
| `cirrus_brand_transition_screen.dart` | หน้าแอนิเมชันโลโก้ `cirrus GROUP` 6 บล็อกหลัง Login (2.1 วิ) พร้อม diagonal sheen และ radial circle reveal (620ms) เข้าสู่ `MainShell` |
| `main_shell.dart` | navigation หลัก 4 แท็บ (บัญชีทั่วไป) หรือ 5 แท็บ (เพิ่มแท็บ `Technician` สำหรับบัญชีช่าง) และกล่องยืนยันก่อนออกจากแอป ใช้ IndexedStack รักษา state พร้อมฟังทั้ง `ThemeService` และ `LanguageService` |
| `attendance_screen.dart` | รองรับ 3 โหมด (`combined`, `attendanceOnly` สแกนลงเวลา 4 ช่วงล้วน, `technicianWorkbench` แท็บงานช่าง `Job Code` / `Start Job` / `ON SITE` / `Break` / `Check Out` / การ์ดแจ้งเตือนรายงานค้าง) พร้อมกล้อง พิกัด และ pending retry |
| `technician_jobs_screen.dart` | หน้ารายการ Job Code ทั้งหมด (ปักหมุดงานของตัวเองเด่นบนสุด + ค้นหา) และหน้า `TechnicianJobDetailScreen` ดูรายละเอียดงานเต็มพร้อมปุ่มเลือกเพื่อเช็คอิน |
| `technician_schedule_screen.dart` | หน้าตารางงานช่างรายสัปดาห์ (จ.–อา.) ฟีลตารางเรียน สลับมุมมองรายวัน/สัปดาห์ และกดเปิดรายละเอียดงาน |
| `notifications_screen.dart` | หน้าศูนย์ประวัติการแจ้งเตือนแยกตามผู้ใช้ (งานใหม่, รายงานตีกลับ, แจ้งเตือนเบรก) |
| `technician_report_screen.dart` | หน้าบังคับเขียนและส่งรายงานการทำงาน (`operations.technician_reports`) หลัง Check Out เที่ยง/เย็น ก่อนเริ่มงานถัดไป |
| `technician_returned_reports_screen.dart` | หน้ารวมรายงานช่างที่ถูกตีกลับทั้งหมด (`needs_revision`) พร้อมหมายเหตุผู้ตรวจ ข้อความ "ไม่ต้องกด Check-in ใหม่" และปุ่มแก้ไข/ส่งใหม่แต่ละรายการ |
| `office_report_screen.dart` | หน้าเขียนและส่งรายงานประจำวันฝั่ง Office (`POST /technician-reports` แบบ `reportKind: "office"`, เปิดส่งตั้งแต่ 16:00 น. หรือหลังลงเวลาออกงาน) |
| `technician_history_screen.dart` | หน้าประวัติงานและรายงานช่าง (Technician / Admin); แตะการ์ดเพื่อเปิด `TechnicianReportDetailScreen` ดูรายละเอียดข้อความ/ซูมรูปเต็มจอ; ช่างแก้ข้อความและรูปใน draft ของตนได้ |
| `technician_manual_screen.dart` | หน้าคู่มือการใช้งานช่างพร้อมภาพจริง 26 ภาพ กรองตามบท ซูมดูรูปเต็มจอ และปุ่มดาวน์โหลด PDF (`Cirrus_EMS_Technician_Manual.pdf`) |
| `lead_team_monitor_screen.dart` | หน้าติดตามงานทีมช่างสำหรับ `Lead Technician` / `Admin` (`LEAD COMMAND`: KPI, วงแหวนความคืบหน้ารวม `%`, แท็บ `Jobs`/`Crew`, ดูรายงานลูกทีม) |
| `attendance_camera_screen.dart` | กล้องในแอป สลับกล้อง ถ่ายรูปและ preview |
| `history_screen.dart` | เลือกเดือน, Pull-to-Refresh, การ์ดชั่วโมง Deep Navy (ชู Hours Used for Pay เด่นด้านบน), Lazy `SliverList.builder` พร้อม precompute รายวัน และรายละเอียดรายวัน |
| `profile_screen.dart` | ข้อมูลพนักงานจาก API (Pull-to-Refresh, Shimmer skeleton, การ์ดรวม Account & Employment), ลิงก์ Settings, Switch Account (3 ล่าสุด) และ logout (ปุ่มหมุน 700ms + เฟด 260ms) |
| `saved_accounts_screen.dart` | หน้าดูบัญชีที่เคยสลับทั้งหมด (ค้นหา, ลบ, สลับบัญชี หรือเข้าสู่ระบบด้วยบัญชีใหม่) |
| `work_trial_screen.dart` | shell และสองแท็บของ Pay & Leave |
| `earnings_trial_tab.dart` | ประมาณค่าแรงจากสแกน (เรทต่อชั่วโมงตรง หรือ `เงินเดือน ÷ 30 ÷ 8`, fallback 300/8 ชม.), แสดงฐานเงินเดือนรายเดือนจาก `/compensation/current` และการ์ดรายการหัก/ยอดสุทธิเมื่อมีรายการ (`_PayrollDeductionsCard`) |
| `pay_calculator_screen.dart` | หน้าเสริมจำลองคำนวณค่าแรงเอง (custom เงินเดือน/วันฐาน `30/26/22` และชั่วโมง/นาที ฝั่งเครื่องเท่านั้น) |
| `payroll_management_screen.dart` | หน้าจัดการอัตราค่าแรงรายชั่วโมงและรายการหัก (ค่าที่พัก, ประกันสังคม, ค่าประกันงาน, กำหนดเอง) เฉพาะสิทธิ์ HR Officer / Admin / Accountant / Owner |
| `leave_trial_tab.dart` | ฟอร์มและรายการลา (ส่งคำขอลาเข้า HR DB + แบบร่างในเครื่อง + PDF) |
| `leave_approval_screen.dart` | หน้าอนุมัติ/ไม่อนุมัติใบลาพนักงานสำหรับ HR/Admin/Manager/Owner |
| `leave_drafts_screen.dart` | หน้าแยกแสดงรายการแบบร่างใบลาทั้งหมดพร้อมกรองสถานะ All / Active / Cancelled |
| `settings_screen.dart` | เมนูตั้งค่าหลักของแอป (`Appearance`, `Language`, `Management` เฉพาะสิทธิ์ HR/Admin/Accountant, `About`) นำทางไปยังการตั้งค่าย่อย |
| `changelog_screen.dart` | หน้าประวัติการอัปเดต (`What's New`) ดึง `changelog` จากพอร์ทัลดาวน์โหลด (`version.json`) รองรับ EN/TH/MS และ Pull-to-Refresh |
| `credits_screen.dart` | หน้าเครดิตลับ เปิดจากการแตะรายการเวอร์ชันใน Settings 10 ครั้งติดกัน |
| `appearance_settings_screen.dart` | หน้าย่อย `Appearance` (รวม `App Theme` + `Pay Card Style`) และหน้า `PayCardStyleScreen` แสดงตัวอย่างบัตร `PayWalletCard` จริงพร้อมวงกลมเลือกสี 5 แบบ |
| `theme_settings_screen.dart` | หน้าย่อยเลือกธีมแอป (Default, Pure White, Obsidian Black) พร้อมตัวอย่างเฉดสี |
| `language_settings_screen.dart` | หน้าย่อยสลับภาษาแสดงผล (English / ภาษาไทย) พร้อมตัวอย่างข้อความและฟอนต์ IBM Plex Sans Thai |
| `device_check_screen.dart` | หน้าตรวจความพร้อมหน้างาน (เซิร์ฟเวอร์ EMS `/health`, สิทธิ์ GPS และกล้อง) พร้อมปุ่มขอสิทธิ์/เปิดตั้งค่าแอป |
| `help_faq_screen.dart` | หน้าคู่มือและคำถามที่พบบ่อย (Attendance, โหมดช่าง, รอบเงินเดือน/ใบลา, แก้ปัญหาเบื้องต้น) เข้าจาก Settings > About |
| `storage_cache_screen.dart` | หน้า Storage & Cache แบบกราฟวงแหวน (Telegram-style) แสดงสัดส่วนแคชแต่ละแหล่งและเลือกล้างแคชได้ |
| `welcome_screen.dart` | หน้า Welcome ที่มีอยู่ในโค้ด ตรวจ routes/callers ก่อนนำมาใช้ |

## Services และข้อมูล

| ไฟล์ | หน้าที่ |
| --- | --- |
| `lib/services/auth_service.dart` | เลือก base URL, HTTP auth, login/logout, session, Web SSO และตรวจสิทธิ์ RBAC (`canManagePayroll`, `isTechnician`) |
| `lib/services/secure_token_store.dart` | เข้ารหัสและจัดเก็บ JWT + Switch-Account tokens ด้วย `flutter_secure_storage` (Android Keystore / iOS Keychain) พร้อม auto-migrate จาก `SharedPreferences` |
| `lib/services/technician_service.dart` | REST client โหมดช่าง ใช้ routes `/work-sessions`, `/work-orders/scheduling`, `/technician-reports` รวมถึงตรวจรายงานส่งกลับและแก้รายงาน draft |
| `lib/data/technician_manual_data.dart` | ข้อมูลเนื้อหาคู่มือการใช้งานช่างแบบ single-source (6 บท + เคสพิเศษ + ภาพ 26 ภาพ) ใช้ร่วมกันทั้งในแอปและ PDF |
| `lib/services/technician_manual_pdf_builder.dart` | สร้างไฟล์ PDF คู่มือการใช้งานช่างขนาด A4 (12 หน้า, ฟอนต์ Sarabun, ภาพจริง 26 ภาพ) |
| `lib/services/office_report_service.dart` | REST client และตัวจัดการร่าง/กันส่งซ้ำสำหรับรายงานประจำวันฝั่ง Office (`GET`/`POST /technician-reports`) |
| `lib/services/daily_break_quota_store.dart` | เก็บยอดเวลาพักเบรกสะสมรายวันของช่าง (สูงสุด 1 ชม./วัน ตามเวลาไทย UTC+7 แยกตาม userId) ใน `SharedPreferences` |
| `lib/services/notification_history_store.dart` | เก็บประวัติการแจ้งเตือนแยกตาม userId ใน `SharedPreferences` พร้อม `unreadCountNotifier` |
| `lib/services/new_job_tracker.dart` | ติดตาม baseline งานที่เช็กอินได้แยกตาม `userId` เพื่อตรวจจับงานใหม่ (รวม `isMine: false -> true`) |
| `lib/services/error_log_service.dart` | เก็บบันทึก uncaught error ในเครื่อง (สูงสุด 20 รายการ, ลบ JWT/Bearer อัตโนมัติ) พร้อมจัดรูปแบบคัดลอก |
| `lib/services/network_status_service.dart` | `ResilientHttpClient` (auto-retry GET/HEAD 1 ครั้งเมื่อเน็ตหลุด/502-504) พร้อมติดตามสถานะเน็ต (`online`/`degraded`/`offline`) และบันทึก API log (ไม่เก็บ query/token) |
| `lib/services/work_timer_notification_service.dart` | แสดง/ยกเลิก Android Chronometer notification นับเวลาทำงานสด (`ON SITE`), แจ้งเตือนงานใหม่, และตั้งเวลาแจ้งเตือนลืมส่งรายงาน (`ReportReminderReceiver.kt`: 3 ครั้งใน 2 ชม. แรก แล้วทุก 30 นาที) |
| `lib/services/payroll_service.dart` | REST client ยืนยันตัวตนผ่าน `GET /auth/me`, อ่าน compensation ปัจจุบันจาก `GET /compensation/current?employeeId=...`, ตรวจ `employeeId` ใน response และอ่านรายละเอียดการจ้างงานจาก `GET /team-members/:userId`; จัดการ payroll สำหรับ HR (`hr.employee_payroll_items`) |
| `lib/services/leave_service.dart` | REST client ส่ง/อ่านคำขอลาผ่าน `POST /leave` และ `GET /leave?employeeId=...`, ส่งรายการอนุมัติ/ปฏิเสธ; ไม่เรียก balance/types/cancel route ที่ไม่มีสัญญารองรับ |
| `lib/services/attendance_service.dart` | API สถานะ สแกน ประวัติ อัปโหลดรูป ส่ง event และจัดการ pending request รวม request ID สำหรับ retry |
| `lib/services/location_service.dart` | ขอพิกัดปัจจุบันตามสิทธิ์อุปกรณ์ |
| `lib/services/local_photo_store.dart` | เก็บ อ่าน และลบรูปใน app documents สำหรับ retry บนแพลตฟอร์มที่รองรับ |
| `lib/services/leave_pdf_builder.dart` | สร้าง PDF ใบลา 2 ภาษา (`LeavePdfLanguage.th` แบบฟอร์มใบลาไทยทางการ เติมอัตโนมัติ `เรียน หัวหน้า HR` และ `LeavePdfLanguage.en` แบบฟอร์มอังกฤษ `To: HR Manager`) พร้อมฝังฟอนต์ Sarabun และโลโก้ |
| `lib/services/file_download_service.dart` | บันทึกไฟล์ลง Downloads folder โดยตรง: MediaStore API (Android ≥29 ผ่าน MethodChannel), path_provider fallback, Desktop และ Web; มี `debugDownloadOverride` สำหรับ tests |
| `lib/services/theme_service.dart` | จัดการสถานะธีมแอป (Default, White, Black) พร้อมบันทึกและโหลดค่าจาก SharedPreferences |
| `lib/services/language_service.dart` | จัดการภาษาที่แสดงผล (`en` / `th`) พร้อมบันทึกและโหลดค่าจาก SharedPreferences (`ems.language`) |
| `lib/services/app_preferences_service.dart` | จัดการตั้งค่าการสั่น (Haptics) และแจ้งเตือน Job Code ใหม่ลง SharedPreferences |
| `lib/l10n/app_strings.dart` | ศูนย์รวมข้อความแสดงผล 2 ภาษา (EN/TH) สำหรับทุกหน้าและฟอร์แมตวันที่/เดือน/ประเภทใบลา |
| `lib/services/work_trial_store.dart` | โมเดลและ SharedPreferences สำหรับ leave drafts และการตั้งค่ารุ่นทดลอง แยกตาม user ID |
| `lib/services/api_client_factory.dart` | เลือก HTTP client ตามแพลตฟอร์มผ่าน conditional import |
| `lib/services/api_client_factory_stub.dart` | HTTP client สำหรับแพลตฟอร์มที่ใช้ implementation ทั่วไป |
| `lib/services/api_client_factory_web.dart` | Web HTTP client สำหรับการส่ง credentials |
| `lib/models/captured_photo.dart` | ข้อมูลรูปที่ถ่าย เช่น bytes, filename และ MIME type |
| `lib/models/payroll_calculator.dart` | จับคู่สแกน, สูตรค่าแรงจากฐานเงินเดือน (`เงินเดือน ÷ 30 ÷ 8`, fallback 300/8 ชม.), แยกนาทีทำงานและโบนัสหลัง cutoff และตรวจข้อมูล |
| `lib/models/technician_models.dart` | โมเดลข้อมูลและ exception ของโหมดช่าง (`TechnicianJob`, `TechnicianWorkSession`, `TechnicianDashboardData`, `TechnicianHistoryItem`, `TechnicianHistoryResponse`, `TechnicianApiException`) แยกจาก `technician_service.dart` (re-export กลับเพื่อคง import เดิม) |
| `lib/theme/app_theme.dart` | สี ระยะห่าง รัศมี breakpoint และ Material theme |
| `lib/assets/` | โลโก้ Cirrus (`Cirrus_app_logo.svg` / `.png`) และโลโก้แนวนอน `cirrus_group_logo.png` สำหรับหัวกระดาษ PDF ใบลา |

## Widgets ใช้ร่วมกันใน `lib/widgets/`

| ไฟล์ | หน้าที่ |
| --- | --- |
| `app_bottom_nav.dart` | แถบนำทางมือถือ (4 แท็บทั่วไป / 5 แท็บเมื่อเป็นช่าง) พร้อม animation และ notch ปรับตามจำนวนแท็บ |
| `app_quick_drawer.dart` | เมนูลัด (Drawer `☰`) แสดงฟีเจอร์นอก Bottom Nav ตาม Role ผู้ใช้ |
| `app_side_nav.dart` | แถบนำทาง desktop (236px พร้อมแบรนด์ **CIRRUS EMS** เมื่อ `>= 1160px`, rail 96px เมื่อ 900–1159px; รองรับ 4/5 แท็บตาม Role) |
| `success_feedback_overlay.dart` | แอนิเมชัน + เสียงแจ้งเตือนเมื่อส่งคำขอ/อนุมัติ/บันทึกสลิปสำเร็จ |
| `app_logo.dart` | แสดงโลโก้กลม Cirrus Ribbon `C` (`ClipOval` + ขอบ teal บางๆ) |
| `web_photo_picker_overlay.dart`, `web_photo_picker_overlay_stub.dart`, `web_photo_picker_overlay_web.dart` | Pure-DOM Bottom Sheet เลือกรูปนอก `<flutter-view>` สำหรับ iOS Safari / PWA (stub คืน `child` ตรงๆ บน native/tests) |
| `ambient_panel.dart` | พื้นหลังตกแต่ง navy/turquoise |
| `pay_wallet_card.dart` | การ์ดประมาณการค่าแรงสไตล์ Wallet Card พร้อม EMV chip, รหัสพนักงานจริง และแอนิเมชันแตะพลิก 3D |
| `live_clock.dart` | นาฬิกาเวลา Bangkok สำหรับแสดงผล |
| `time_action_button.dart` | ปุ่มวงกลมลงเวลา |
| `marine_motion_loaders.dart` | ตัวโหลดธีม Cirrus Marine (`MarineWaveBarsLoader` และ `MarinePortholeLoader`) แปลงจากชุด 21st.dev |
| `notification_bell_button.dart` | ปุ่มกระดิ่งแจ้งเตือนพร้อมจุดแดงนับรายการที่ยังไม่อ่านบน AppBar |
| `dynamic_island_toast.dart` | แจ้งเตือน Dynamic Island ด้านบนจอแบบเด้งสปริง ปุ่มลัดดูงาน และวงแหวนนับถอยหลัง (แปลงจาก 21st.dev `Dynamic Island` + `Hover-Fill Dismiss Alert`) |
| `new_job_popup_dialog.dart` | หน้าต่าง Pop-up แจ้งเตือนงานใหม่เข้าพร้อมรหัสงาน ชื่อเรือ เตือนสแกน และปุ่มเลือกดูงานทันที |
| `job_completed_dialog.dart` | หน้าต่างแสดงความยินดีพร้อม confetti burst และไอคอนเด้งเมื่อจบงานแบบ `completed` |
| `primary_cta_button.dart`, `primary_action_button.dart` | ปุ่มหลักและปุ่มรองที่ใช้ร่วมกัน |
| `status_banner.dart`, `status_chip.dart`, `empty_note.dart` | แสดงสถานะ ข้อผิดพลาด และข้อมูลว่าง |
| `detail_row.dart` | แถวข้อมูลรายละเอียด |
| `fade_slide_entry.dart` | animation เข้าแสดง widget พร้อมรองรับ reduced motion |
| `shimmer_box.dart` | skeleton loading แบบ shimmer สำหรับการ์ดและแถวข้อมูล พร้อมรองรับ reduced motion |
| `session_transition.dart` | transition สำหรับการเข้าสู่ระบบและออกจากระบบ |

## การทดสอบใน `test/`

| ไฟล์ | หน้าที่ |
| --- | --- |
| `auth_service_test.dart`, `splash_screen_test.dart`, `cirrus_brand_transition_test.dart` | auth, session, เส้นทางเริ่มแอป และแอนิเมชันโลโก้หลัง Login |
| `report_revision_test.dart`, `report_reminder_schedule_test.dart` | ตรวจ payload แก้รายงานใบเดิม, ป้องกันส่งเมื่อข้อมูลเปลี่ยน และตารางเวลาแจ้งเตือนลืมส่งรายงาน |
| `new_job_alerts_test.dart` | ทดสอบ `NewJobTracker`, `showNewJobPopupDialog` และ Pop-up แจ้งเตือนงานใหม่บน `AttendanceScreen` |
| `attendance_service_test.dart` | API และการจัดการ pending attendance/retry |
| `attendance_screen_checkin_test.dart`, `attendance_screen_progress_test.dart` | ขั้นตอนเช็กอินและสถานะช่วงเวลาบนหน้าจอ |
| `attendance_camera_screen_test.dart`, `attendance_camera_switching_test.dart` | กล้องและการสลับกล้อง |
| `local_photo_store_test.dart` | การเก็บรูปสำหรับ retry |
| `payroll_calculator_test.dart` | การคำนวณจากสแกนและกรณีข้อมูลผิดหรือทับซ้อน |
| `payroll_management_test.dart` | RBAC, compensation/current และการแปลง amount ตาม compensation type/frequency |
| `leave_service_test.dart`, `leave_approval_test.dart` | route/payload DTO ของคำขอลาและการตรวจ UI อนุมัติ/ปฏิเสธ |
| `leave_pdf_builder_test.dart` | ตรวจสร้าง PDF, ข้อมูลเก่า, ข้อความไทยและเหตุผลยาว |
| `work_trial_store_test.dart`, `work_trial_screen_test.dart`, `pay_calculator_screen_test.dart` | storage, สูตรเงินเดือน, หน้าทดลอง Pay & Leave และหน้า Pay Simulator |
| `ui_refresh_test.dart`, `app_bottom_nav_test.dart`, `widget_test.dart` | UI, accessibility และ navigation |
| `settings_screen_test.dart`, `language_settings_test.dart` | ทดสอบ Settings, ระบบสลับธีม 3 แบบ และระบบสลับภาษา ไทย/อังกฤษ พร้อมฟอนต์ IBM Plex Sans Thai |
| `oil_ui_capture_test.dart` | จับภาพ Flutter โดยใช้ข้อมูลจำลองเมื่อกำหนด `OIL_UI_CAPTURE` |
| `support/fake_camera_platform.dart`, `support/preview_fonts.dart` | กล้องจำลองและฟอนต์สำหรับทดสอบ/จับภาพ |

## จุดที่ควรตรวจเมื่อแก้ฟีเจอร์

- **ลงเวลาและ retry** ตรวจทั้ง `attendance_screen.dart`, `attendance_service.dart`, `local_photo_store.dart` และ tests ที่เกี่ยวข้อง เพราะ request ID และรูปค้างสัมพันธ์กัน
- **History และ Pay estimate** ใช้สแกนจาก API เดียวกัน แต่กติกาชั่วโมงต่างกัน History อาจใช้เวลาอ้างอิงเมื่อสแกนขาด ส่วนค่าแรงนับคู่สแกนครบก่อน 17:00 โดยแสดงเวลาโบนัสแยก
- **Leave** แบบร่างเก็บใน SharedPreferences; คำขอที่ส่งแล้วอ่าน/เขียนผ่าน `/leave`. ไม่มี endpoint ยอดวันลาคงเหลือที่ปลอดภัยหรือ endpoint ยกเลิกคำขอใน Backend revision ที่ตรวจ
- **iOS/Web/Desktop** มีโฟลเดอร์ runner อยู่แล้ว ตรวจสถานะการทดสอบจริงใน TASK_STATUS ก่อนสรุปว่าฟีเจอร์ทำงานครบ
- **เอกสาร** หลังเปลี่ยนโครงสร้างหรือหน้าที่ไฟล์ ให้อัปเดตเอกสารนี้พร้อม README, TASK_STATUS และ AGENTS ตามกติกาโปรเจกต์
