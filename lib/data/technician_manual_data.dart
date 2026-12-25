/// Single-source structured content for the Cirrus EMS Technician User Manual.
///
/// Used by both the in-app [TechnicianManualScreen] and the standalone PDF
/// generator in `technician_manual_pdf_builder.dart`.
class TechnicianManualScreenshot {
  const TechnicianManualScreenshot({
    required this.assetPath,
    required this.captionTh,
    required this.captionEn,
  });

  final String assetPath;
  final String captionTh;
  final String captionEn;
}

class TechnicianManualStep {
  const TechnicianManualStep({
    required this.stepNumber,
    required this.chapterId,
    required this.titleTh,
    required this.titleEn,
    required this.subtitleTh,
    required this.subtitleEn,
    required this.bulletsTh,
    required this.bulletsEn,
    required this.screenshots,
    this.tipTh,
    this.tipEn,
    this.isWarning = false,
  });

  final String stepNumber;
  final String chapterId;
  final String titleTh;
  final String titleEn;
  final String subtitleTh;
  final String subtitleEn;
  final List<String> bulletsTh;
  final List<String> bulletsEn;
  final List<TechnicianManualScreenshot> screenshots;
  final String? tipTh;
  final String? tipEn;
  final bool isWarning;
}

class TechnicianManualChapter {
  const TechnicianManualChapter({
    required this.id,
    required this.number,
    required this.shortLabelTh,
    required this.shortLabelEn,
    required this.titleTh,
    required this.titleEn,
    required this.descriptionTh,
    required this.descriptionEn,
  });

  final String id;
  final String number;
  final String shortLabelTh;
  final String shortLabelEn;
  final String titleTh;
  final String titleEn;
  final String descriptionTh;
  final String descriptionEn;
}

class TechnicianManualSpecialCase {
  const TechnicianManualSpecialCase({
    required this.titleTh,
    required this.titleEn,
    required this.summaryTh,
    required this.summaryEn,
    required this.bulletsTh,
    required this.bulletsEn,
    this.badgeTh,
    this.badgeEn,
    this.isWarning = false,
  });

  final String titleTh;
  final String titleEn;
  final String summaryTh;
  final String summaryEn;
  final List<String> bulletsTh;
  final List<String> bulletsEn;
  final String? badgeTh;
  final String? badgeEn;
  final bool isWarning;
}

const String technicianManualVersion = 'v1.0.2';
const String technicianManualUpdatedDateTh = '25 ธันวาคม 2026';
const String technicianManualUpdatedDateEn = 'December 25, 2026';

const List<TechnicianManualChapter> technicianManualChapters = [
  TechnicianManualChapter(
    id: 'ch1',
    number: '1',
    shortLabelTh: '1. รับงาน',
    shortLabelEn: '1. Accept Job',
    titleTh: 'บทที่ 1: ภาพรวมและการรับงานใหม่',
    titleEn: 'Chapter 1: Overview & Accepting Jobs',
    descriptionTh:
        'รู้จักหน้าหลักแท็บ Technician การแจ้งเตือนงานใหม่ การค้นหารหัสงาน และการเลือกงานเพื่อเริ่มปฏิบัติงาน',
    descriptionEn:
        'Learn the Technician tab overview, new job alerts, searching Job Codes, and selecting a job to start.',
  ),
  TechnicianManualChapter(
    id: 'ch2',
    number: '2',
    shortLabelTh: '2. เริ่มงาน',
    shortLabelEn: '2. Start Job',
    titleTh: 'บทที่ 2: การเริ่มงานและถ่ายรูปยืนยันตัวตน',
    titleEn: 'Chapter 2: Starting a Job & Selfie Verification',
    descriptionTh:
        'ขั้นตอนการกด START JOB การถ่ายรูปยืนยันตัวตน ตรวจสอบรูปก่อนส่ง และหน้าจอสถานะขณะกำลังปฏิบัติงาน (ON SITE)',
    descriptionEn:
        'How to press START JOB, take and review your selfie verification photo, and monitor your active ON SITE session.',
  ),
  TechnicianManualChapter(
    id: 'ch3',
    number: '3',
    shortLabelTh: '3. จบงาน',
    shortLabelEn: '3. End Job',
    titleTh: 'บทที่ 3: การจบงาน (End Job) และเลือกสถานะงาน',
    titleEn: 'Chapter 3: Ending a Job & Selecting Status',
    descriptionTh:
        'การเลือกสถานะ In Progress หรือ Completed ระบบป้องกันการกดพลาด การถ่ายรูปยืนยันจบงาน และการบันทึกพิกัด GPS',
    descriptionEn:
        'Choosing In Progress or Completed, accidental check-out protection, checkout photo verification, and GPS recording.',
  ),
  TechnicianManualChapter(
    id: 'ch4',
    number: '4',
    shortLabelTh: '4. ส่งรายงาน',
    shortLabelEn: '4. Work Report',
    titleTh: 'บทที่ 4: การเขียนและส่งรายงานการทำงาน (Work Report)',
    titleEn: 'Chapter 4: Writing & Submitting Work Reports',
    descriptionTh:
        'กำหนดเวลาส่งรายงานก่อน 07:00 น. การกรอกรายละเอียดงาน แนบรูปภาพอย่างน้อย 4 รูป การตรวจสอบก่อนส่ง และยืนยันการส่งสำเร็จ',
    descriptionEn:
        'Meeting the 07:00 next-day deadline, filling work summary, attaching at least 4 photos, reviewing, and confirming submission.',
  ),
  TechnicianManualChapter(
    id: 'ch5',
    number: '5',
    shortLabelTh: '5. ประวัติ',
    shortLabelEn: '5. History',
    titleTh: 'บทที่ 5: การดูประวัติงานและรายละเอียดรายงานย้อนหลัง',
    titleEn: 'Chapter 5: Job History & Report Details',
    descriptionTh:
        'การเข้าเมนูข้าง Quick Menu Drawer ค้นหา/กรองประวัติงานย้อนหลัง และเปิดดูรายละเอียดข้อความพร้อมซูมรูปภาพเต็มจอ',
    descriptionEn:
        'Opening the Quick Menu Drawer, searching/filtering past sessions, and viewing submitted report details with zoomable photos.',
  ),
  TechnicianManualChapter(
    id: 'ch6',
    number: '6',
    shortLabelTh: '6. เคสพิเศษ',
    shortLabelEn: '6. Special Cases',
    titleTh: 'บทที่ 6: เคสพิเศษและข้อควรรู้หน้างาน',
    titleEn: 'Chapter 6: Special Cases & Field Tips',
    descriptionTh:
        'วิธีจัดการกรณีลืมสแกนเช้า พักเที่ยงระหว่างทำงาน รับหลายงานพร้อมกัน งานล่วงหน้า และรายงานที่ถูกตีกลับให้แก้ไข',
    descriptionEn:
        'Handling missed morning check-in, lunch breaks during active jobs, multiple concurrent jobs, upcoming jobs, and returned reports.',
  ),
];

const List<TechnicianManualStep> technicianManualSteps = [
  // Chapter 1: Overview & Accepting Jobs
  TechnicianManualStep(
    stepNumber: '1.1',
    chapterId: 'ch1',
    titleTh: 'หน้าหลักแท็บ Technician และการแจ้งเตือนงานใหม่',
    titleEn: 'Technician Home & New Job Alerts',
    subtitleTh: 'รู้จักหน้าแรกของโหมดช่างและวิธีจัดการเมื่อมีงานใหม่เข้า',
    subtitleEn: 'Understand the Technician home tab and handle incoming job alerts.',
    bulletsTh: [
      'กดแท็บ Technician (ไอคอนประแจด้านล่าง) เพื่อเข้าหน้าปฏิบัติงานช่าง โดยด้านบนจะแสดงเวลาปัจจุบันตามเวลาไทย (Bangkok Time)',
      'หากยังไม่มีงานใหม่ที่ได้รับมอบหมาย ช่อง JOB CODE จะแสดง "NO JOBS AVAILABLE TODAY" และด้านล่างจะแสดงประวัติรอบงานวันนี้ (TODAY\'S WORK SESSIONS)',
      'เมื่อหัวหน้างานมอบหมายงานใหม่ จะมีแถบแจ้งเตือนด้านบนและหน้าต่าง Pop-up แสดงรหัสงานและชื่องาน พร้อม 3 ปุ่ม:',
      '  • VIEW JOB — เปิดดูรายละเอียดใบงานนั้นทันที (ไม่เตือนซ้ำสำหรับงานนี้)',
      '  • ACKNOWLEDGE — รับทราบว่ามีงานแล้ว และปิดหน้าต่างโดยไม่เตือนซ้ำ',
      '  • LATER — ปิดชั่วคราว ระบบจะเตือนซ้ำเมื่อกลับเข้าแอปอีกครั้งตอนคุณว่าง',
    ],
    bulletsEn: [
      'Tap the Technician tab (wrench icon) to open the field workbench. The top card shows live Bangkok time.',
      'When no new jobs are assigned, JOB CODE displays "NO JOBS AVAILABLE TODAY" and TODAY\'S WORK SESSIONS lists earlier shifts.',
      'When a supervisor assigns a new job, a banner and 3-button pop-up appear:',
      '  • VIEW JOB — Opens the job details immediately (silences repeat reminders for that job).',
      '  • ACKNOWLEDGE — Marks the alert seen and dismisses it permanently.',
      '  • LATER — Dismisses temporarily and reminds you again next time you return while idle.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_01.png',
        captionTh: 'รูป 1.1: หน้าหลักแท็บ Technician',
        captionEn: 'Fig 1.1: Technician home screen',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_02.png',
        captionTh: 'รูป 1.2: แจ้งเตือนงานใหม่และ Pop-up 3 ปุ่ม',
        captionEn: 'Fig 1.2: New job alert & 3-button pop-up',
      ),
    ],
    tipTh: 'เมื่อกด Later หรือ Acknowledge แล้ว คุณยังสามารถเข้าไปดูงานทั้งหมดได้ตลอดเวลาจากช่อง JOB CODE หรือไอคอนกระดิ่งมุมขวาบน',
    tipEn: 'After tapping Later or Acknowledge, you can still access all assigned jobs anytime via JOB CODE or the bell icon.',
  ),
  TechnicianManualStep(
    stepNumber: '1.2',
    chapterId: 'ch1',
    titleTh: 'เปิดรายการงานทั้งหมด (All Job Codes) และเลือกรับงาน',
    titleEn: 'Browse All Job Codes & Select a Job',
    subtitleTh: 'ตรวจรายละเอียดงาน สถานที่ ทีมช่าง และกดเลือกงานสำหรับเช็กอิน',
    subtitleEn: 'Check schedule, location, crew, and select the job for check-in.',
    bulletsTh: [
      'เมื่อมีงานที่ได้รับมอบหมาย ช่อง JOB CODE จะขึ้นจุดแดงพร้อมจำนวนงาน เช่น "1 YOURS" และมีจุดแดงที่กระดิ่งแจ้งเตือน',
      'แตะที่ช่อง JOB CODE เพื่อเปิดหน้า ALL JOB CODES ซึ่งสามารถค้นหาและกรองสถานะ All / In Progress / Scheduled / Needs Revision ได้',
      'แตะการ์ดงานเพื่อเปิดหน้า JOB DETAILS ตรวจสอบรายละเอียดงาน วัน-เวลา (UTC+7) สถานที่ ความเร่งด่วน และรายชื่อทีมช่าง (ASSIGNED CREW)',
      'กดปุ่มสีเข้มด้านล่าง "SELECT THIS JOB FOR CHECK-IN" เพื่อนำใบงานนั้นไปพร้อมเริ่มงานในหน้า Technician',
    ],
    bulletsEn: [
      'Assigned jobs show a red badge count (e.g., "1 YOURS") on the JOB CODE card and notification bell.',
      'Tap JOB CODE to open ALL JOB CODES where you can search and filter by All / In Progress / Scheduled / Needs Revision.',
      'Tap a job card to open JOB DETAILS and verify description, schedule (UTC+7), location, priority, and ASSIGNED CREW.',
      'Tap "SELECT THIS JOB FOR CHECK-IN" at the bottom to load the job into the Technician screen.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_03.png',
        captionTh: 'รูป 1.3: จุดแดงและจำนวนงาน 1 YOURS',
        captionEn: 'Fig 1.3: Red badge & 1 YOURS count',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_04.png',
        captionTh: 'รูป 1.4: หน้ารายการงานทั้งหมด',
        captionEn: 'Fig 1.4: All Job Codes list',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_05.png',
        captionTh: 'รูป 1.5: หน้ารายละเอียดงานและปุ่มเลือกงาน',
        captionEn: 'Fig 1.5: Job Details & select button',
      ),
    ],
  ),

  // Chapter 2: Starting a Job & Selfie Verification
  TechnicianManualStep(
    stepNumber: '2.1',
    chapterId: 'ch2',
    titleTh: 'กดเริ่มงาน (Start Job) และถ่ายรูปยืนยันตัวตน',
    titleEn: 'Tap Start Job & Capture Verification Selfie',
    subtitleTh: 'ตรวจสอบใบงานที่เลือกและถ่ายรูปเซลฟี่หน้างานให้ชัดเจน',
    subtitleEn: 'Confirm the selected job and capture a clear on-site selfie.',
    bulletsTh: [
      'หลังเลือกงาน ระบบจะกลับมาหน้า Technician พร้อมกรอบสีเขียวมิ้นต์และปุ่มวงกลมใหญ่ "START JOB" (หากต้องการเปลี่ยนงาน แตะไอคอนสลับงาน หรือปุ่มกากบาท × มุมขวาบน)',
      'กดปุ่มวงกลม "START JOB" ระบบจะเปิดกล้องหน้าเพื่อถ่ายรูปยืนยันตัวตนก่อนเริ่มงาน',
      'จัดใบหน้าให้อยู่ในกรอบชัดเจนแล้วกดปุ่มชัตเตอร์วงกลมด้านล่าง',
      'ในหน้า REVIEW PHOTO ตรวจสอบความคมชัดของรูป หากรูปเบลอหรือมืดให้กด "RETAKE" หากชัดเจนแล้วกด "USE PHOTO"',
    ],
    bulletsEn: [
      'After selecting a job, the Technician screen displays a teal frame and a large "START JOB" button (use the swap or clear icon to change).',
      'Tap "START JOB" to open the front camera for your check-in selfie.',
      'Position your face clearly inside the frame and tap the shutter button.',
      'On REVIEW PHOTO, tap "RETAKE" if blurry/dark or "USE PHOTO" to proceed.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_06.png',
        captionTh: 'รูป 2.1: ปุ่มวงกลม START JOB',
        captionEn: 'Fig 2.1: Circular START JOB button',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_07.png',
        captionTh: 'รูป 2.2: หน้ากล้องถ่ายรูปยืนยัน',
        captionEn: 'Fig 2.2: Camera capture screen',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_08.png',
        captionTh: 'รูป 2.3: ตรวจสอบรูปก่อนใช้งาน',
        captionEn: 'Fig 2.3: Review photo screen',
      ),
    ],
    tipTh: 'หากวันนั้นยังไม่ได้สแกนเข้างานเช้าในแท็บ Attendance ปุ่มจะแสดง "CHECK IN & START" ระบบจะลงเวลาเข้างานพร้อมเริ่มงานให้ในกดเดียว',
    tipEn: 'If you have not clocked in yet today, the button reads "CHECK IN & START" and records morning attendance and job start together.',
  ),
  TechnicianManualStep(
    stepNumber: '2.2',
    chapterId: 'ch2',
    titleTh: 'รออัปโหลดรูปและสถานะกำลังปฏิบัติงาน (ON SITE)',
    titleEn: 'Upload Progress & Active ON SITE Status',
    subtitleTh: 'สังเกตแท็บสีเขียว ตัวจับเวลา และพิกัด GPS หลังเริ่มงานสำเร็จ',
    subtitleEn: 'Watch the emerald active tab, live timer, and GPS coordinates.',
    bulletsTh: [
      'หลังกด USE PHOTO ระบบจะแสดง "STARTING JOB..." พร้อมข้อความ "UPLOADING PHOTO..." และบันทึกพิกัด GPS อัตโนมัติ (อย่าเพิ่งปิดแอปจนกว่าจะเสร็จ)',
      'เมื่อเริ่มงานสำเร็จ จะมีแถบแจ้งเตือนสีเขียวด้านบน "STARTED" พร้อมรหัสงาน',
      'หน้าจอจะเปลี่ยนเป็นสถานะ "ON SITE" มีตัวจับเวลาทำงานสด (SINCE CHECK-IN) พิกัด GPS และไอคอนแท็บ Technician ด้านล่างจะเปลี่ยนเป็นสีเขียว Emerald เพื่อให้สังเกตง่ายว่ามีงานเปิดค้างอยู่',
      'รูปที่ถ่ายตอนเริ่มงานนี้จะถูกนำไปแสดงในหน้ารายงานการทำงาน (Work Report) ช่อง "Check-in" ให้อัตโนมัติ',
    ],
    bulletsEn: [
      'After tapping USE PHOTO, the screen shows "STARTING JOB..." while uploading your photo and capturing GPS. Keep the app open.',
      'Once started, a green "STARTED" banner appears at the top.',
      'Your status becomes "ON SITE" with a live timer, GPS coordinates, and the Technician bottom tab turns Emerald green.',
      'This check-in selfie is automatically attached to the "Check-in" slot of your Work Report later.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_09.png',
        captionTh: 'รูป 2.4: กำลังอัปโหลดรูปเริ่มงาน',
        captionEn: 'Fig 2.4: Uploading start photo',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_10.png',
        captionTh: 'รูป 2.5: สถานะ ON SITE พร้อมตัวจับเวลา',
        captionEn: 'Fig 2.5: Active ON SITE status',
      ),
    ],
  ),

  // Chapter 3: Ending a Job
  TechnicianManualStep(
    stepNumber: '3.1',
    chapterId: 'ch3',
    titleTh: 'กดจบงาน (End Job) และเลือกสถานะความคืบหน้า',
    titleEn: 'Tap End Job & Select Work Progress',
    subtitleTh: 'แยกระหว่างงานที่ยังไม่เสร็จ (ทำต่อกะหน้า) กับงานที่ปิดจบสมบูรณ์',
    subtitleEn: 'Choose between continuing next shift or closing the job as completed.',
    bulletsTh: [
      'เมื่อทำงานเสร็จหรือจบกะ ให้กดปุ่มวงกลม "END JOB" บนหน้า Technician',
      'เลือกสถานะงานให้ถูกต้องก่อนกดจบงาน:',
      '  • IN PROGRESS — งานยังไม่เสร็จสมบูรณ์ จะกลับมาทำต่อในรอบ/วันถัดไป',
      '  • COMPLETED — งานเสร็จเรียบร้อยแล้ว ต้องการปิดจบใบงานนี้',
      'กดปุ่มสีเข้ม "Take Photo & Check Out" เพื่อไปขั้นตอนถ่ายรูปยืนยันจบงาน',
      'หากเริ่มงานไปยังไม่ถึง 5 นาที ระบบจะขึ้นหน้าต่างเตือน "CHECKED IN JUST NOW" กันกดพลาด กด "STAY ON SITE" เพื่อทำงานต่อ หรือ "CHECK OUT" เพื่อยืนยันจบงานจริง',
    ],
    bulletsEn: [
      'When finishing your shift or job, tap the circular "END JOB" button.',
      'Select the appropriate job progress status:',
      '  • IN PROGRESS — Work is unfinished and will resume next shift/day.',
      '  • COMPLETED — Work is fully finished and ready to close.',
      'Tap "Take Photo & Check Out" to proceed to checkout photo verification.',
      'If less than 5 minutes have passed since check-in, a "CHECKED IN JUST NOW" safeguard appears. Tap "STAY ON SITE" to keep working or "CHECK OUT" to confirm.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_11.png',
        captionTh: 'รูป 3.1: เลือก IN PROGRESS หรือ COMPLETED',
        captionEn: 'Fig 3.1: Choose job progress status',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_12.png',
        captionTh: 'รูป 3.2: หน้าต่างกันกดพลาดเมื่อเริ่มไม่ถึง 5 นาที',
        captionEn: 'Fig 3.2: Early checkout safeguard',
      ),
    ],
    isWarning: true,
    tipTh: 'หากแค่ต้องการไปพักเที่ยงและกลับมาทำต่อ ห้ามกด END JOB — ให้สลับไปสแกน Lunch Out / Afternoon In ที่แท็บ Attendance แทนครับ',
    tipEn: 'For lunch breaks, do NOT tap END JOB. Switch to the Attendance tab to scan Lunch Out / Afternoon In instead.',
  ),
  TechnicianManualStep(
    stepNumber: '3.2',
    chapterId: 'ch3',
    titleTh: 'ถ่ายรูปยืนยันตอนจบงานและบันทึกพิกัด GPS',
    titleEn: 'Checkout Photo Verification & GPS Saving',
    subtitleTh: 'รอจนกว่าระบบจะบันทึกข้อมูลเสร็จและพาเข้าสู่หน้ารายงานอัตโนมัติ',
    subtitleEn: 'Wait for GPS/photo saving to finish before the Work Report opens.',
    bulletsTh: [
      'ถ่ายรูปเซลฟี่ยืนยันตัวตนตอนจบงานให้ชัดเจน แล้วตรวจสอบในหน้า REVIEW PHOTO กด "USE PHOTO" เพื่อยืนยัน (หรือ "RETAKE" เพื่อถ่ายใหม่)',
      'ระบบจะแสดงหน้าต่างโหลด "ENDING <รหัสงาน>" พร้อมข้อความ "RECORDING GPS & CHECK-OUT..." ระหว่างส่งข้อมูลเข้าเซิร์ฟเวอร์',
      'เมื่อบันทึกสำเร็จ ระบบจะเปิดหน้าเขียนรายงานการทำงาน (WORK REPORT) ให้อัตโนมัติทันที',
      'รูปที่ถ่ายตอนจบงานนี้จะถูกแนบในหน้ารายงานช่อง "Check-out" ให้อัตโนมัติเช่นกัน',
    ],
    bulletsEn: [
      'Capture your checkout selfie, review it on REVIEW PHOTO, and tap "USE PHOTO" (or "RETAKE").',
      'A loading dialog ("ENDING <Job Code>") appears while recording GPS and closing the session.',
      'Once saved, the app automatically opens the WORK REPORT screen for that job.',
      'This selfie is automatically attached to the "Check-out" slot of your report.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_13.png',
        captionTh: 'รูป 3.3: ถ่ายรูปยืนยันตอนจบงาน',
        captionEn: 'Fig 3.3: Checkout selfie capture',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_14.png',
        captionTh: 'รูป 3.4: ตรวจสอบรูปก่อนยืนยัน',
        captionEn: 'Fig 3.4: Review checkout photo',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_15.png',
        captionTh: 'รูป 3.5: กำลังบันทึก GPS และจบงาน',
        captionEn: 'Fig 3.5: Saving GPS & ending job',
      ),
    ],
  ),

  // Chapter 4: Work Report
  TechnicianManualStep(
    stepNumber: '4.1',
    chapterId: 'ch4',
    titleTh: 'กรอกประเภทงาน สรุปผลงาน และตรวจรูปลงเวลาอัตโนมัติ',
    titleEn: 'Work Type, Summary & Auto-Attached Attendance Photos',
    subtitleTh: 'ต้องส่งรายงานก่อน 07:00 น. ของวันถัดไปเพื่อไม่ให้ค้างระบบ',
    subtitleEn: 'Submit before 07:00 the next day to keep your queue clear.',
    bulletsTh: [
      'สังเกตแถบสีเหลืองด้านบนที่ระบุกำหนดเวลาส่งรายงาน ("SUBMIT BEFORE 07:00 TOMORROW") พร้อมเวลาคงเหลือ',
      'เลือกประเภทงาน (WORK TYPE): SERVICE, REPAIR, MAINTENANCE, INSPECTION, INSTALLATION หรือ OTHER',
      'พิมพ์รายละเอียดงานที่ทำจริงลงในช่อง WORK SUMMARY * (บังคับกรอก)',
      'ตรวจสอบการ์ด "CHECK-IN & ATTENDANCE PHOTOS": ระบบดึงเฉพาะรูปที่มีจริงมาแสดงพร้อมป้ายช่วงเวลา (Check-in, Lunch Out, Afternoon In, Check-out) และแนบเข้ากับรายงานให้อัตโนมัติ ไม่ต้องเลือกเองซ้ำ',
    ],
    bulletsEn: [
      'Check the amber banner at the top showing the submission deadline ("SUBMIT BEFORE 07:00 TOMORROW") and countdown.',
      'Select WORK TYPE: SERVICE, REPAIR, MAINTENANCE, INSPECTION, INSTALLATION, or OTHER.',
      'Enter a clear summary of work done in WORK SUMMARY * (required).',
      'Review "CHECK-IN & ATTENDANCE PHOTOS": only available period photos (Check-in, Lunch Out, Afternoon In, Check-out) are displayed and auto-attached.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_16.png',
        captionTh: 'รูป 4.1: หน้า WORK REPORT ส่วนบน',
        captionEn: 'Fig 4.1: Work Report header & type',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_17.png',
        captionTh: 'รูป 4.2: รูปลงเวลาที่แนบอัตโนมัติ',
        captionEn: 'Fig 4.2: Auto-attached attendance photos',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_18.png',
        captionTh: 'รูป 4.3: ตัวอย่างการกรอก WORK SUMMARY',
        captionEn: 'Fig 4.3: Example work summary text',
      ),
    ],
    tipTh: 'หากปิดหน้าต่างรายงานไปก่อน ระบบจะเก็บฉบับร่างไว้ในเครื่องให้ และขึ้นป้ายเตือนให้กลับมาส่งก่อนรับงานรอบถัดไป',
    tipEn: 'If you leave the report screen early, your draft is saved locally and a reminder stays visible until submitted.',
  ),
  TechnicianManualStep(
    stepNumber: '4.2',
    chapterId: 'ch4',
    titleTh: 'แนบรูปภาพหน้างาน (ขั้นต่ำ 4 รูป สูงสุด 50 รูป)',
    titleEn: 'Attach Work Photos (Min 4 · Max 50)',
    subtitleTh: 'ถ่ายสดหรือเลือกจากคลังภาพ และกรอกปัญหา/งานค้างต่อ (ถ้ามี)',
    subtitleEn: 'Take live photos or pick from gallery, plus optional issues/next steps.',
    bulletsTh: [
      'ในการ์ด "WORK PHOTOS * (0/50 · MIN 4)" ต้องแนบรูปหน้างานอย่างน้อย 4 รูปจึงจะส่งรายงานได้',
      'กด "TAKE PHOTO" เพื่อถ่ายรูปเพิ่ม หรือ "FROM DEVICE" เพื่อเลือกรูปจากคลังภาพ (ระหว่างโหลดไฟล์รูปจะมีหน้าต่างกำลังโหลดรูปแสดงความคืบหน้า)',
      'หากต้องการลบรูปที่เลือกผิด แตะปุ่มกากบาท (×) มุมขวาบนของรูปนั้น',
      'กรอกช่อง "PROBLEMS / ISSUES ENCOUNTERED" หากพบปัญหาหรืออะไหล่ขาด และ "NEXT STEPS / RECOMMENDATIONS" หากมีงานค้างต่อสำหรับรอบหน้า (ไม่บังคับกรอก)',
    ],
    bulletsEn: [
      'Under "WORK PHOTOS * (0/50 · MIN 4)", attach at least 4 work photos before submitting.',
      'Tap "TAKE PHOTO" to capture or "FROM DEVICE" to select from gallery (a loading pop-up shows progress while reading photos).',
      'Tap the (×) badge on any thumbnail to remove it.',
      'Optionally fill "PROBLEMS / ISSUES ENCOUNTERED" and "NEXT STEPS / RECOMMENDATIONS".',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_19.png',
        captionTh: 'รูป 4.4: การ์ดแนบรูปหน้างานขั้นต่ำ 4 รูป',
        captionEn: 'Fig 4.4: Work Photos card (min 4)',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_20.png',
        captionTh: 'รูป 4.5: แนบรูปครบและช่องปัญหา/งานค้างต่อ',
        captionEn: 'Fig 4.5: Attached photos & optional notes',
      ),
    ],
  ),
  TechnicianManualStep(
    stepNumber: '4.3',
    chapterId: 'ch4',
    titleTh: 'ยืนยันการส่งรายงาน รออัปโหลดรูป และจบขั้นตอน',
    titleEn: 'Confirm Submission, Upload Progress & Completion',
    subtitleTh: 'เปิดหน้าจอค้างไว้จนกว่าจะขึ้น JOB COMPLETED!',
    subtitleEn: 'Keep the screen open until the JOB COMPLETED! dialog appears.',
    bulletsTh: [
      'เมื่อข้อมูลครบแล้ว กดปุ่มสีเข้มด้านล่าง "SUBMIT WORK REPORT"',
      'ระบบจะขึ้นหน้าต่างสรุป "SUBMIT WORK REPORT?" แสดงจำนวนรูปทั้งหมด (Work Photos, Attendance Photos และ Daily Scan Photos) ตรวจสอบแล้วกด "SUBMIT"',
      'ระหว่างส่ง ระบบจะแสดง "UPLOADING PHOTO i/N..." พร้อมแถบความคืบหน้า — กรุณาอย่าปิดแอปหรือกดย้อนกลับ',
      'เมื่ออัปโหลดและบันทึกเรียบร้อย จะขึ้นหน้าจอ "JOB COMPLETED!" กด "GREAT!" เพื่อกลับสู่หน้าหลักแท็บ Technician',
    ],
    bulletsEn: [
      'Tap "SUBMIT WORK REPORT" at the bottom when ready.',
      'Review the summary dialog ("SUBMIT WORK REPORT?") showing photo counts, then tap "SUBMIT".',
      'During upload, "UPLOADING PHOTO i/N..." and a progress bar are shown. Keep the screen open.',
      'When complete, "JOB COMPLETED!" appears. Tap "GREAT!" to return to the Technician tab.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_21.png',
        captionTh: 'รูป 4.6: หน้าต่างยืนยันก่อนส่งรายงาน',
        captionEn: 'Fig 4.6: Confirmation dialog',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_22.png',
        captionTh: 'รูป 4.7: กำลังอัปโหลดรูปทีละรูป',
        captionEn: 'Fig 4.7: Photo upload progress',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_23.png',
        captionTh: 'รูป 4.8: ส่งรายงานสำเร็จ JOB COMPLETED!',
        captionEn: 'Fig 4.8: Job Completed confirmation',
      ),
    ],
  ),

  // Chapter 5: History & Report Details
  TechnicianManualStep(
    stepNumber: '5.1',
    chapterId: 'ch5',
    titleTh: 'เปิดประวัติงานและรายงานย้อนหลัง (Job & Report History)',
    titleEn: 'Open Job & Report History',
    subtitleTh: 'ค้นหาและดูรายงานที่เคยส่งทั้งหมด พร้อมซูมรูปภาพเต็มจอ',
    subtitleEn: 'Search past jobs and open full report details with zoomable photos.',
    bulletsTh: [
      'แตะไอคอนขีดสามขีดมุมซ้ายบนของหน้าหลักเพื่อเปิดเมนูข้าง (Quick Menu Drawer)',
      'เลือกเมนู "JOB & REPORT HISTORY" (หรือเข้าจาก Settings > Job & Report History)',
      'ในหน้าประวัติงาน จะแสดงสรุปจำนวน Total Jobs / Completed / Reports พร้อมช่องค้นหา และตัวกรอง All / Completed / In Progress (เวลาแสดงเป็นเวลาไทย UTC+7)',
      'แตะการ์ดงานใดก็ได้ (ที่มีปุ่ม Details ›) เพื่อเปิดหน้า "REPORT DETAILS" ดูข้อความทั้งหมดที่เคยส่ง ปัญหาที่พบ และกริดรูปภาพที่แนบไว้ — แตะรูปใดก็ได้เพื่อเปิดดูแบบเต็มจอและใช้นิ้วถ่างซูมเข้า-ออกได้',
    ],
    bulletsEn: [
      'Tap the 3-line menu icon in the top-left corner to open the Quick Menu Drawer.',
      'Select "JOB & REPORT HISTORY" (also available under Settings > Job & Report History).',
      'View totals (Total Jobs / Completed / Reports), search by job code/report/technician, and filter All / Completed / In Progress (Bangkok UTC+7).',
      'Tap any job card ("Details ›") to open "REPORT DETAILS" showing submitted text, findings, and the photo grid. Tap any photo for fullscreen pinch-to-zoom.',
    ],
    screenshots: [
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_24.png',
        captionTh: 'รูป 5.1: เมนูข้าง Quick Menu Drawer',
        captionEn: 'Fig 5.1: Quick Menu Drawer',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_25.png',
        captionTh: 'รูป 5.2: หน้าประวัติงานและรายงานช่าง',
        captionEn: 'Fig 5.2: Job & Report History list',
      ),
      TechnicianManualScreenshot(
        assetPath: 'assets/manual/step_26.png',
        captionTh: 'รูป 5.3: หน้ารายละเอียดรายงานฉบับเต็ม',
        captionEn: 'Fig 5.3: Full Report Details view',
      ),
    ],
  ),
];

const List<TechnicianManualSpecialCase> technicianManualSpecialCases = [
  TechnicianManualSpecialCase(
    badgeTh: 'ลืมสแกนเช้า',
    badgeEn: 'MISSED CHECK-IN',
    titleTh: 'ลืมสแกนลงเวลาตอนเช้า จะรับงานได้ไหม?',
    titleEn: 'Can I accept a job if I forgot morning check-in?',
    summaryTh: 'รับงานได้ทันที ไม่ต้องย้อนไปสแกนก่อน',
    summaryEn: 'Yes — you can accept and start immediately.',
    bulletsTh: [
      'หากยังไม่ได้สแกนเข้างานในแท็บ Attendance ปุ่มเริ่มงานบนแท็บ Technician จะแสดงคำว่า "CHECK IN & START"',
      'เมื่อกดเริ่มงานและถ่ายรูป ระบบจะบันทึกทั้งการลงเวลาเข้างานเช้าและการเริ่มใบงานให้พร้อมกันในกดเดียว',
      'เมื่อเริ่มงานแรกแล้ว งานถัดไปในวันเดียวกันจะแสดงเป็นปุ่ม "START JOB" ไม่ต้องสแกนเข้าซ้ำ',
    ],
    bulletsEn: [
      'If you have not clocked in on the Attendance tab yet, the button displays "CHECK IN & START".',
      'Tapping it records both your morning attendance and your job start together in one action.',
      'Subsequent jobs on the same day show "START JOB" without clocking in again.',
    ],
  ),
  TechnicianManualSpecialCase(
    badgeTh: 'พักเที่ยง',
    badgeEn: 'LUNCH BREAK',
    titleTh: 'พักเที่ยงและเข้างานบ่ายระหว่างกำลังทำงานค้างอยู่',
    titleEn: 'Taking Lunch Out / Afternoon In while on a job',
    summaryTh: 'สลับไปสแกนที่แท็บ Attendance โดยไม่ต้องกด END JOB',
    summaryEn: 'Scan on the Attendance tab without ending your job.',
    bulletsTh: [
      'เปิดใบงานค้างไว้ในแท็บ Technician ตามปกติ ไม่ต้องกด END JOB',
      'สลับไปที่แท็บ Attendance แล้วสแกนช่วง Lunch Out (พักเที่ยง) และ Afternoon In (เข้างานบ่าย)',
      'กลับมาทำงานต่อได้ทันที และตอนส่งรายงานระบบจะดึงรูป Lunch Out และ Afternoon In ของวันนั้นไปแนบให้อัตโนมัติ',
    ],
    bulletsEn: [
      'Keep your active job open on the Technician tab — do NOT tap END JOB.',
      'Switch to the Attendance tab and scan Lunch Out and Afternoon In as usual.',
      'Continue working right away; both scan photos are auto-attached when you submit your Work Report.',
    ],
  ),
  TechnicianManualSpecialCase(
    badgeTh: 'หลายงานพร้อมกัน',
    badgeEn: 'MULTI-JOB',
    titleTh: 'รับหลายงานพร้อมกันและจบงานทั้งหมด (End All Jobs)',
    titleEn: 'Working multiple jobs & End All Jobs',
    summaryTh: 'รองรับการเปิดงานพร้อมกันหลายใบในเวลาเดียวกัน',
    summaryEn: 'Supports multiple concurrent active sessions.',
    bulletsTh: [
      'ขณะกำลังทำอยู่ 1 งาน สามารถกดปุ่ม "Start Another Job" ด้านล่างเพื่อเลือกและเริ่มงานที่ 2 หรือ 3 เพิ่มได้',
      'เมื่อมีงานเปิดพร้อมกันตั้งแต่ 2 ใบขึ้นไป สามารถกดจบทีละใบ หรือกดปุ่ม "End All Jobs" เพื่อจบงานทั้งหมดพร้อมกัน',
      'กรณี End All Jobs ระบบจะให้เลือกสถานะและถ่ายรูปยืนยันจบงานแยกทีละใบก่อนเริ่มปิดงาน จากนั้นจะขึ้นหน้าต่างแจ้งว่ากำลังเขียนรายงานงานไหนทีละใบจนครบ',
    ],
    bulletsEn: [
      'While working on one job, tap "Start Another Job" below to start a 2nd or 3rd job.',
      'With 2+ active jobs, end them individually or tap "End All Jobs" to close them together.',
      'End All Jobs captures a separate checkout photo per job before closing, then guides you through each Work Report in order.',
    ],
  ),
  TechnicianManualSpecialCase(
    badgeTh: 'งานล่วงหน้า',
    badgeEn: 'UPCOMING',
    titleTh: 'งานที่ยังไม่ถึงวันหรือเวลาเริ่มกะ',
    titleEn: 'Upcoming jobs before scheduled start time',
    summaryTh: 'ดูรายละเอียดได้ แต่ยังกดเริ่มงานไม่ได้จนกว่าจะถึงเวลา',
    summaryEn: 'Viewable in read-only mode until the scheduled start.',
    bulletsTh: [
      'งานที่ยังไม่ถึงวันหรือเวลาเริ่ม (เช็กตามเวลาไทย UTC+7) จะแสดงอยู่ในหมวด "UPCOMING · NOT YET OPEN"',
      'แตะดูรายละเอียดงานและรายชื่อทีมช่างได้ตามปกติ แต่ปุ่มรับงานจะล็อกไว้จนกว่าจะถึงเวลากำหนดหรือเลยไปแล้ว',
      'ระบบยังคงแจ้งเตือนงานใหม่ทันทีที่หัวหน้างานมอบหมาย แม้จะยังไม่ถึงเวลาเริ่มงานก็ตาม',
    ],
    bulletsEn: [
      'Jobs before their scheduled start date/time (Bangkok UTC+7) appear under "UPCOMING · NOT YET OPEN".',
      'You can view details and crew, while check-in stays locked until the start time arrives or passes.',
      'New job notifications still fire immediately upon assignment even if the shift starts later.',
    ],
  ),
  TechnicianManualSpecialCase(
    badgeTh: 'รายงานถูกตีกลับ',
    badgeEn: 'NEEDS REVISION',
    isWarning: true,
    titleTh: 'กรณีรายงานถูกผู้ตรวจตีกลับให้แก้ไข (Returned Reports)',
    titleEn: 'When a submitted report is returned for revision',
    summaryTh: 'ไม่ต้องกด Check-in งานใหม่ ให้แก้ไขและส่งใหม่ได้เลย',
    summaryEn: 'Do NOT check in again — edit and resubmit the report.',
    bulletsTh: [
      'เมื่อมีรายงานถูกตีกลับ ระบบจะส่งแจ้งเตือนแม้ไม่ได้เปิดแอป และขึ้นการ์ดสีส้ม/แดงบนหน้า Technician (หากมีหลายใบจะกด "View All Returned Reports" ได้)',
      'แตะเปิดแก้ไขรายงาน อ่านเหตุผลจากผู้ตรวจ ปรับข้อความหรือเพิ่มรูปภาพที่ขาดให้ครบแล้วกดส่งใหม่',
      'รูปลงเวลาเดิม (Check-in / Check-out / รูปสแกน 4 เวลา) จะถูกล็อกด้วยไอคอนแม่กุญแจเพื่อป้องกันการเผลอลบหลักฐาน',
    ],
    bulletsEn: [
      'Returned reports trigger a heads-up notification (even outside the app) and an alert card on the Technician tab.',
      'Open the editor, read the reviewer note, update text or attach missing photos, and resubmit.',
      'Original attendance photos (Check-in / Check-out / 4 scan windows) are locked to prevent accidental deletion.',
    ],
  ),
];
