# แจ้งพร้อมทดสอบ: ระบบรายงานประจำวันฝั่ง Office ใน EMS App

วันที่: 16 ธันวาคม 2026  
อ้างอิงเอกสารส่งต่อ: `hr/docs/OFFICE_REPORT_EMS_APP_HANDOFF.md`  
สภาพแวดล้อมทดสอบปัจจุบัน: `http://192.168.1.13:3000/api/v1/ems` (ติดตั้งบน Emulator `emulator-5554` แล้ว; ยังไม่ push ขึ้น GitHub / Production)

---

## 1. สิ่งที่เพิ่มในฝั่ง EMS App แล้ว

- **หน้าเขียนและส่งรายงาน Office (`lib/screens/office_report_screen.dart`):**
  - แยกออกจากหน้ารายงานช่าง (`TechnicianReportScreen`) โดยสมบูรณ์
  - มีชิปหัวข้อแทรกด่วน (`งานประจำวัน`, `ประชุม/ประสานงาน`, `เอกสาร/ข้อมูล`, `งานค้าง/ติดตามต่อ`), ตัวนับตัวอักษร, บันทึกแบบร่างอัตโนมัติในเครื่อง (`SharedPreferences` แยกตาม `userId` และวันเวลาไทย), การ์ดยืนยันเมื่อส่งของวันนี้แล้ว และรายการประวัติรายงาน Office ล่าสุด
- **Service จัดการ API และกันส่งซ้ำ (`lib/services/office_report_service.dart`):**
  - อ่านประวัติจาก `GET /technician-reports` โดยกรองเฉพาะ `reportKind == "office"` และของผู้ใช้ปัจจุบัน
  - ส่งรายงานผ่าน `POST /technician-reports` ตาม Contract ของฝั่ง HR/Backend
- **ทางเข้าใช้งาน (เฉพาะบัญชีที่ไม่ใช่ Role `Technician`):**
  1. เด้งเปิดหน้าเขียนรายงานให้อัตโนมัติทันทีหลังกดลงเวลาออกงาน (`Leave Check-Out`) สำเร็จบนหน้า Attendance
  2. ปุ่ม **`รายงานประจำวัน (Office)`** บนหน้า Attendance (`office-report-entry-btn`)
  3. เมนู **`รายงานประจำวัน (Office)`** ในแถบเมนูด้านข้าง (`AppQuickDrawer`)

---

## 2. API Payload และเงื่อนไขที่แอปใช้งาน

```json
POST /api/v1/ems/technician-reports
{
  "workDescription": "สรุปงานที่ทำในวันนี้",
  "status": "submitted"
}
```

- **ไม่ส่ง** `workOrderId`, `scheduledJobId`, และ `photos` เพื่อให้ Backend ใช้เส้นทางรายงาน Office และกำหนด `reportKind: "office"` อัตโนมัติ
- **ใช้ตัวตนจาก JWT Token** ของบัญชีที่ล็อกอินเท่านั้น (ไม่ส่ง `technicianId` แทนผู้อื่น)
- **การจัดการ Error และกันส่งซ้ำ:**
  - `409`: แสดงข้อความแจ้งว่าต้องลงเวลาเข้างานและออกงานของวันนี้ให้ครบก่อนส่งรายงาน พร้อมเก็บข้อความร่างไว้
  - `403` / `401`: แจ้งสิทธิ์ไม่เพียงพอ (`field_only` หรือขาด `technician_reports.create`) / เซสชันหมดอายุ พร้อมเก็บข้อความร่างไว้
  - เน็ตหลุด / Timeout / `5xx`: เก็บร่างไว้และตั้งสถานะรอยืนยัน (`uncertain`) — รอบถัดไปแอปจะเช็ก `GET /technician-reports` ก่อนเพื่อป้องกันการสร้างรายงานซ้ำ

---

## 3. ผลตรวจฝั่งแอปและข้อจำกัดที่รอประสานงาน

- **ผลตรวจโค้ด:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test test/office_report_test.dart test/ui_refresh_test.dart` ผ่าน **15/15 ข้อ**
- **รายการที่รอทดสอบร่วมกัน (E2E):** ทดสอบลงเวลาเข้า–ออกด้วยบัญชี Office จริง ส่งรายงานจากแอป แล้วเปิดตรวจบนหน้า `/office-reports` ของเว็บ Cirrus HR
- **ข้อจำกัดเรื่องส่งรายงานย้อนหลังข้ามวัน:** ปัจจุบัน `POST /technician-reports` (`CreateTechnicianReportDto`) ยังไม่มีฟิลด์ `workDate` สำหรับระบุวันที่ย้อนหลัง หากฝั่ง Backend เพิ่ม `workDate?: string` และรองรับการตรวจเวลาเข้า–ออกของวันย้อนหลังแล้ว ฝั่งแอปพร้อมเพิ่มตัวเลือกวันที่ย้อนหลังให้ได้ทันที
