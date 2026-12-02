# Cirrus EMS

แอปลงเวลาทำงานและติดตามงานภาคสนามสำหรับพนักงานและช่างของ Cirrus Group (Flutter / Dart) เชื่อมต่อกับ EMS Backend ภายนอก

อัปเดตล่าสุด: 2 ธันวาคม 2026

---

## ฟีเจอร์หลัก

- **Attendance:** ลงเวลาเข้า–ออกงานพร้อมถ่ายรูปและแนบพิกัด GPS, ไทม์ไลน์ 4 ช่วงเวลา, จัดการเวลาออกค้าง และส่งรายการค้างซ้ำอัตโนมัติ
- **Technician Mode:** สำหรับสิทธิ์ `Technician` — เลือก Job Code (ปักหมุดงานตัวเองพร้อมชื่อเรือและโปรเจกต์), ดูตารางงานรายสัปดาห์ฟีลตารางเรียน (`TechnicianScheduleScreen`), แสดงเวลาตั้งแต่เช็กอิน, พักเบรก (สะสมสูงสุด 1 ชม./วัน และกลับเข้าทำงานอัตโนมัติ) / จบงาน และเขียนรายงานการทำงานแนบรูปสูงสุด 4 รูป (Auto-Save ร่างอัตโนมัติ)
- **Notifications:** ปุ่มกระดิ่งพร้อมตัวนับแจ้งเตือนบนแถบด้านบนของทุกแท็บหลัก เปิดดูประวัติงานใหม่ รายงานตีกลับ และการแจ้งเตือนพักเบรกแยกตามบัญชีผู้ใช้
- พักและกลับเข้าทำงานใช้ `POST /work-sessions/:id/break` และ `/resume` ภายใน session เดิม อ่านสถานะจาก `currentSegmentType`; เวลาที่แสดงตั้งแต่เช็กอินรวมเวลาพัก ไม่ใช่ยอดชั่วโมงทำงานสุทธิ
- เมื่อเริ่มงานผ่าน `POST /work-sessions/check-in` แอปส่ง ID ตามประเภทงาน พร้อมรูป พิกัดที่มี และ `startNow`; Backend ระบุผู้ใช้จาก JWT ไม่ส่ง `teamMemberId` หรือ `createdBy` ในคำขอเช็กอินตนเอง
- **Scheduled Job:** แสดงกะที่ Backend มอบหมายให้บัญชีปัจจุบันจาก `/work-orders/scheduling` และ `/work-assignments` แยกตาม Scheduled Job ID แม้อยู่ใต้ Work Order เดียวกัน; เปิดให้เลือกและเริ่มงานเพื่อทดสอบ วันที่เวลาที่มีเขตเวลาจะแสดงเป็นเวลาไทย
- การส่งรายงานกะส่ง `workSessionId` และ `scheduledJobId` ไปยัง `POST /technician-reports` และตรวจรายการที่ส่งกลับว่าตรงกับ session และกะก่อนยืนยันสำเร็จ; หากตรวจไม่สำเร็จ แอปเก็บแบบร่างและตรวจซ้ำโดยไม่ส่งรายงานซ้ำ ผล API จริงเคยพบสองรายงานกะสถานะ submitted แต่การแสดงในเว็บต้องตรวจร่วมกับ Backend
- ในประวัติงาน ช่างเปิดรายงาน draft ของตนที่ผูกกับ session เพื่อแก้ข้อความ เพิ่มหรือลบรูป และส่งใบเดิมด้วย `PATCH /technician-reports/:id`; รายการประวัติยังไม่แสดงรายงานที่ไม่มี session
- เมื่อเปิดแอป บัญชีช่างตรวจรายงานที่ถูกขอแก้ไขทุก 10 วินาทีผ่าน `GET /technician-reports` และแสดงข้อความกลางจอพร้อมเปิดแก้รายงานใบเดิมโดยตรง รวมถึงรายงานที่ไม่แสดงในประวัติ; ไม่ใช่ push notification และไม่ตรวจขณะพักหรือปิดแอป
- หน้า Job Code แยกรายงานที่ต้องแก้ไขเป็นกลุ่มและตัวกรองของตนเอง กดเพื่อแก้รายงานเดิม ไม่ใช่การสร้างงานหรือรายงานใหม่
- แตะการ์ด Job Code เพื่อเปิดรายละเอียดจากตำแหน่งการ์ด แตะตัวกรองสถานะเดิมอีกครั้งเพื่อกลับมาดูทั้งหมด เมื่อรายงานถูกตีกลับ กล่องแจ้งเตือนแสดงเหตุผลล่าสุดจากผู้ตรวจ และกดเปิดใบเดิมเพื่อแก้ได้
- ก่อนส่งรายงานตีกลับ แอปตรวจว่ามีการแก้ข้อความหรือรูป และกลับไปอัปเดตรายการหลังส่งสำเร็จ; จุดแดงใน Profile และ Settings แสดงเมื่อมีรายงานรอแก้ URL รูป storage เก่าจะอ่านผ่าน API ปัจจุบันและยังขึ้นกับสิทธิ์ของผู้ใช้
- เมื่อส่งแก้รายงาน แอปลบบรรทัดเหตุผลขอแก้ไขออกจาก `workDescription` ตามรูปแบบที่เว็บกำหนด รูปเดิมถูกคงไว้แม้โหลดภาพตัวอย่างไม่ได้ และการลบรูปเดิมต้องยืนยันก่อน; หาก API ไม่ส่งข้อมูลรูปหรือรูปมีรูปแบบที่ไม่รู้จัก แอปจะไม่ส่งทับรายการรูป
- **History:** ดูประวัติสแกนและการมาทำงานรายเดือนพร้อมสรุปชั่วโมงที่ใช้คำนวณค่าแรง
- **Pay & Leave:** ประมาณการค่าแรงจากสแกน (`ฐานเงินเดือน ÷ 30 ÷ 8` หรือเรทต่อชม.), แสดงฐานเงินเดือนจาก Backend, Pay Simulator, จัดการเรท/รายการหัก (เฉพาะ HR/Admin/Accountant), ส่งคำขอลาผ่าน Backend และเก็บแบบร่างในเครื่องพร้อม PDF 2 ภาษา (TH/EN)

- **Profile & Switch Account:** แสดงข้อมูลพนักงาน, สลับบัญชีด่วน 3 บัญชีล่าสุด พร้อมหน้าดู/ค้นหาบัญชีทั้งหมด บัญชีที่ใช้งานภายใน 3 วันสลับได้หาก token ยังใช้ได้; Backend ที่ตรวจออก token อายุ 24 ชั่วโมง จึงอาจต้องใส่รหัสก่อนครบ 3 วัน
- **Settings:** เข้าผ่านเมนูสามขีดหรือ Profile; 3 ธีม (Default / Pure White / Obsidian Black), 3 ภาษา (EN / TH / MY), ขนาดตัวอักษร 4 ระดับ (ถึง XL), Device & Connection Check, Haptic Feedback / New Job Alerts และ Storage & Cache

หน้า Pay Estimate ยืนยันบัญชีจาก `GET /auth/me` แล้วเรียก `GET /compensation/current?employeeId=<user.id>` ซึ่งคืน `{ current: Compensation | null }`; ใช้ `baseSalary` เป็นฐานเงินเดือนรายเดือนเมื่อ `compensationType` เป็น `salary` และ `paymentFrequency` เป็น `monthly` เท่านั้น ข้อมูลการจ้างงานอ่านจาก `GET /team-members/:userId` แอปไม่ใช้เงินเดือนจาก local หรือ cache; หาก API ไม่มีรายการจะแสดง `Not set`, หากเรียก API ไม่สำเร็จจะแสดง `Unavailable` และประมาณการยังใช้ fallback 300 บาท/8 ชั่วโมงตามเดิม การอ่าน compensation ต้องมี permission `payroll.read` และ API ปัจจุบันยังไม่ตรวจ ownership ของ `employeeId` ฝั่งเซิร์ฟเวอร์

หน้า Leave ส่งคำขอและอ่านรายการผ่าน `POST /leave` และ `GET /leave?employeeId=<user.id>` ส่วนแบบร่างยังเก็บในเครื่อง Backend revision ที่ตรวจไม่มี `/leave/my-balances`, `/leave/types` หรือ route ยกเลิกคำขอ; `GET /leave/balances` คืนข้อมูลรวมโดยไม่มีข้อมูล `remaining` และไม่มีการกรองผู้ใช้ แอปจึงไม่แสดงยอดวันลาส่วนบุคคล และยกเลิกได้เฉพาะแบบร่างในเครื่อง

---

การสลับบัญชีตรวจ token ของบัญชีปลายทางก่อนเปลี่ยน session และเก็บ token ไว้เมื่อเครือข่ายขัดข้อง ส่วนรายการลงเวลาที่ยังส่งไม่สำเร็จเก็บแยกตามผู้ใช้เพื่อกลับมาส่งอีกครั้งหลังเข้าสู่บัญชีเดิม

Local EMS Bridge ใน `.tools/ems_local_server.js` รับการเชื่อมต่อเฉพาะ localhost ใช้รหัสผ่านจากฐานข้อมูล และลงลายเซ็น token ด้วยกุญแจชั่วคราวของ process การรีสตาร์ต Bridge ทำให้ token ที่ Bridge ออกก่อนหน้าใช้ไม่ได้

## Tech Stack

- **Framework:** Flutter 3.50.0 / Dart 3.14.0 (`cirrus_app`, Android ID `com.cirrusgroup.ems`)
- **State & Storage:** `SharedPreferences`, local photo store (`path_provider`)
- **Networking:** `http` (พร้อม idempotency key สำหรับ upload และ attendance event)
- **Fonts & PDF:** `Bebas Neue` (EN), `IBM Plex Sans Thai` (TH), `Sarabun` / `TH Sarabun PSK` (Leave PDF)

---

## การตั้งค่า (`.env`)

ไฟล์ `.env` ที่ root ของโปรเจกต์ใช้กำหนด API Base URL (รวม `/api/v1/ems` โดยไม่ใส่ `/` ท้าย):

```dotenv
API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_WEB=https://api.cirrusmarine.site/api/v1/ems
API_BASE_URL_IOS=https://api.cirrusmarine.site/api/v1/ems
```

---

## วิธีรันและทดสอบ

```powershell
# เตรียม alias Flutter (กรณี path มีภาษาไทย)
subst F: "C:\Users\yossa\OneDrive\เอกสาร\CostCal\.tools\flutter"

# ติดตั้ง dependencies และรันแอป
F:\bin\flutter.bat pub get
F:\bin\flutter.bat run -d <device-id>

# ตรวจโค้ดและรันเทสต์
F:\bin\flutter.bat analyze --no-fatal-infos lib/
F:\bin\flutter.bat test

# Build APK (Profile / Debug)
F:\bin\flutter.bat build apk --profile -t lib/main.dart
```

---

## เอกสารเพิ่มเติม

- [TASK_STATUS.md](TASK_STATUS.md) — สถานะงานล่าสุด, ข้อจำกัด และผลทดสอบ
- [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) — โครงสร้างโฟลเดอร์และหน้าที่ไฟล์ทั้งหมด
- [DESIGN.md](DESIGN.md) — แนวทาง UI และ Design Tokens
- [AGENTS.md](AGENTS.md) — กติกาและคำสั่งพัฒนาสำหรับทีมและ AI Agent
- [problem/BACKEND_INTEGRATION_REQUEST.md](problem/BACKEND_INTEGRATION_REQUEST.md) — สรุปจุดเชื่อมต่อ Backend โหมดช่างที่รออัปเดต
