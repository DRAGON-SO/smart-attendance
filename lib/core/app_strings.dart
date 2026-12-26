import 'package:flutter/material.dart';

class AppStrings {
  final bool isAr;
  const AppStrings(this.isAr);

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings(code == 'ar');
  }

  // App identity
  String get appName => isAr ? 'حضور ذكي' : 'Smart Attendance';
  String get appTagline => isAr
      ? 'رصد الحضور والغياب بالتعرف على الوجه'
      : 'AI Face-Recognition Attendance Tracker';

  // Navigation
  String get navHome => isAr ? 'الرئيسية' : 'Home';
  String get navScan => isAr ? 'الرصد' : 'Scan';
  String get navStudents => isAr ? 'الطلاب' : 'Students';
  String get navRecords => isAr ? 'السجل' : 'Records';
  String get settings => isAr ? 'الإعدادات' : 'Settings';

  // Home
  String get welcomeBack => isAr ? 'مرحباً بك' : 'Welcome back';
  String get todaySummary => isAr ? 'ملخص حضور اليوم' : "Today's Summary";
  String get quickActions => isAr ? 'إجراءات سريعة' : 'Quick Actions';
  String get startLiveCamera => isAr ? 'الكاميرا المباشرة' : 'Live Camera';
  String get startLiveCameraDesc => isAr
      ? 'رصد وجوه الطلاب تلقائياً لحظياً'
      : 'Auto-detect & mark faces in real time';
  String get scanVideo => isAr ? 'تحليل فيديو' : 'Scan Video';
  String get scanVideoDesc => isAr
      ? 'تصوير أو اختيار فيديو لرصد الحضور'
      : 'Record or pick a classroom video';
  String get exportPdf => isAr ? 'تصدير PDF' : 'Export PDF';
  String get exportPdfDesc => isAr
      ? 'سجل جاهز للطباعة والمشاركة'
      : 'Print-ready & shareable report';
  String get addStudents => isAr ? 'إضافة طلاب' : 'Add Students';
  String get addStudentsDesc => isAr
      ? 'بالكاميرا أو المعرض أو ملف PDF'
      : 'Camera, gallery or PDF roster';
  String get recentActivity => isAr ? 'أحدث حركات الرصد' : 'Recent Activity';
  String get noActivityYet => isAr
      ? 'لم يتم رصد أي طالب اليوم بعد. ابدأ بالكاميرا أو الفيديو.'
      : 'No students scanned today yet. Start with live camera or video.';
  String get viewAll => isAr ? 'عرض الكل' : 'View all';
  String get attendanceRate => isAr ? 'نسبة الحضور' : 'Attendance Rate';

  // Status labels
  String get totalStudents => isAr ? 'إجمالي الطلاب' : 'Total';
  String get present => isAr ? 'حاضر' : 'Present';
  String get late => isAr ? 'متأخر' : 'Late';
  String get absent => isAr ? 'غائب' : 'Absent';
  String get checkedOut => isAr ? 'منصرف' : 'Checked out';
  String get all => isAr ? 'الكل' : 'All';

  // Scan screen
  String get liveCameraMode => isAr ? 'كاميرا مباشرة' : 'Live Camera';
  String get videoScanMode => isAr ? 'فحص فيديو' : 'Video Scan';
  String get checkInMode => isAr ? 'تسجيل حضور' : 'Check-in';
  String get checkOutMode => isAr ? 'تسجيل انصراف' : 'Check-out';
  String get startScanning => isAr ? 'بدء الرصد' : 'Start Scan';
  String get pauseScanning => isAr ? 'إيقاف مؤقت' : 'Pause';
  String get switchCamera => isAr ? 'تبديل الكاميرا' : 'Switch Camera';
  String get recordVideo => isAr ? 'تصوير فيديو جديد' : 'Record Video';
  String get pickVideo => isAr ? 'اختيار فيديو من الهاتف' : 'Pick Video File';
  String get analyzingVideo => isAr ? 'جاري تحليل إطارات الفيديو...' : 'Analyzing video frames...';
  String get videoComplete => isAr ? 'اكتمل تحليل الفيديو' : 'Video analysis complete';
  String get noFacesRegistered => isAr
      ? 'لا توجد صور وجوه مسجلة للطلاب بعد. أضف صور الطلاب من تبويب (الطلاب) أولاً.'
      : 'No student face photos registered yet. Add student photos in the Students tab first.';
  String get cameraPermissionDenied => isAr
      ? 'يرجى السماح بصلاحية الكاميرا لتشغيل رصد الوجوه.'
      : 'Please grant camera permission to run face recognition.';
  String get aiNotReady => isAr
      ? 'محرك التعرف على الوجه غير مهيأ بعد.'
      : 'Face recognition engine is initializing...';
  String get detectedInSession => isAr ? 'المرصودون الآن' : 'Detected';
  String get unknownFace => isAr ? 'غير مسجل' : 'Unknown';
  String get markedCheckIn => isAr ? 'تم تسجيل حضور' : 'Checked in';
  String get markedLate => isAr ? 'تم تسجيل حضور (متأخر)' : 'Checked in (Late)';
  String get markedCheckOut => isAr ? 'تم تسجيل انصراف' : 'Checked out';
  String get framesScanned => isAr ? 'الإطارات المفحوصة' : 'Frames scanned';
  String get facesFound => isAr ? 'الوجوه المكتشفة' : 'Faces found';
  String get studentsMatched => isAr ? 'الطلاب المتعرف عليهم' : 'Students matched';
  String get stopScan => isAr ? 'إيقاف' : 'Stop';

  // Students screen
  String get studentsTitle => isAr ? 'قائمة الطلاب' : 'Students';
  String get searchStudents => isAr ? 'ابحث بالاسم أو الرقم...' : 'Search by name or ID...';
  String get addStudent => isAr ? 'إضافة طالب' : 'Add Student';
  String get addFromCamera => isAr ? 'التقاط صورة بالكاميرا' : 'Capture with Camera';
  String get addFromGallery => isAr ? 'اختيار صورة من الهاتف' : 'Pick from Gallery';
  String get importFromPdf => isAr ? 'استيراد قائمة من PDF' : 'Import from PDF List';
  String get withFaceData => isAr ? 'مُعرّف بالوجه' : 'Face Ready';
  String get missingPhoto => isAr ? 'بدون صورة' : 'No Photo';
  String get studentName => isAr ? 'اسم الطالب' : 'Student Name';
  String get studentId => isAr ? 'الرقم الأكاديمي / الهوية (اختياري)' : 'Student ID (optional)';
  String get studentGroup => isAr ? 'الصف / الشعبة (اختياري)' : 'Class / Section (optional)';
  String get save => isAr ? 'حفظ' : 'Save';
  String get cancel => isAr ? 'إلغاء' : 'Cancel';
  String get delete => isAr ? 'حذف' : 'Delete';
  String get edit => isAr ? 'تعديل' : 'Edit';
  String get addMorePhoto => isAr ? 'إضافة صورة إضافية' : 'Add Photo';
  String get photosCount => isAr ? 'صور مرجعية' : 'reference photos';
  String get faceDetectedOk => isAr
      ? 'تم اكتشاف الوجه وحفظ بصمته بنجاح'
      : 'Face detected and embedding saved';
  String get noFaceInPhoto => isAr
      ? 'لم يتم العثور على وجه واضح في الصورة. حاول التقاط صورة أوضح ومواجهة للكاميرا.'
      : 'No clear face found in this photo. Please try a clearer, front-facing photo.';
  String get deleteStudentConfirm => isAr
      ? 'هل أنت متأكد من حذف هذا الطالب وجميع سجلاته وصوره؟'
      : 'Delete this student along with their photos and attendance records?';
  String get noStudentsYet => isAr
      ? 'لا يوجد طلاب مسجلون بعد'
      : 'No students enrolled yet';
  String get noStudentsHint => isAr
      ? 'اضغط زر (+) لإضافة طلاب بالكاميرا أو المعرض أو استيراد قائمة PDF'
      : 'Tap (+) to add students via Camera, Gallery, or PDF list import';
  String get editStudent => isAr ? 'بيانات الطالب' : 'Student Details';
  String get retakePhoto => isAr ? 'التقاط صورة' : 'Take Photo';
  String get pickPhoto => isAr ? 'من المعرض' : 'Gallery';
  String get nameRequired => isAr ? 'يرجى إدخال اسم الطالب' : 'Please enter student name';

  // PDF Import screen
  String get pdfImportTitle => isAr ? 'استيراد الطلاب من PDF' : 'Import Students from PDF';
  String get pdfParsing => isAr ? 'جاري قراءة واستخراج أسماء الطلاب...' : 'Reading & extracting student names...';
  String get pdfParsedCount => isAr ? 'طالب مستخرج' : 'students extracted';
  String get pdfEmpty => isAr
      ? 'لم يتم العثور على نصوص قابلة للاستخراج في ملف PDF. يمكنك إضافة الأسماء يدوياً أو التأكد أن الملف نصي.'
      : 'No extractable text found in this PDF. Ensure the PDF contains selectable text or add names manually.';
  String get pdfReviewHint => isAr
      ? 'راجع الأسماء، ويمكنك تعديل أي اسم أو إضافة صورة وجه لكل طالب مباشرة قبل الحفظ.'
      : 'Review names, edit as needed, and optionally attach face photos before saving.';
  String get saveAllStudents => isAr ? 'حفظ جميع الطلاب' : 'Save All Students';
  String get viewPdfPages => isAr ? 'معاينة صفحات PDF' : 'View PDF Pages';
  String get addRow => isAr ? 'إضافة صف' : 'Add Row';
  String get pickAnotherPdf => isAr ? 'اختيار PDF آخر' : 'Pick Another PDF';

  // Records screen
  String get recordsTitle => isAr ? 'سجل الحضور والغياب' : 'Attendance Log';
  String get checkInTime => isAr ? 'الحضور' : 'Check-in';
  String get checkOutTime => isAr ? 'الانصراف' : 'Check-out';
  String get status => isAr ? 'الحالة' : 'Status';
  String get method => isAr ? 'الطريقة' : 'Method';
  String get methodCamera => isAr ? 'كاميرا' : 'Camera';
  String get methodVideo => isAr ? 'فيديو' : 'Video';
  String get methodManual => isAr ? 'يدوي' : 'Manual';
  String get manualEdit => isAr ? 'تعديل سجل الطالب' : 'Edit Attendance';
  String get clearTime => isAr ? 'مسح الوقت' : 'Clear time';
  String get notes => isAr ? 'ملاحظات' : 'Notes';
  String get notRecorded => isAr ? '--:--' : '--:--';
  String get exportPdfReport => isAr ? 'تصدير سجل PDF' : 'Export PDF Report';
  String get selectDate => isAr ? 'اختر التاريخ' : 'Select Date';

  // PDF Preview / Export
  String get pdfReportTitle => isAr ? 'تقرير الحضور والغياب' : 'Attendance Report';
  String get printPdf => isAr ? 'طباعة' : 'Print';
  String get sharePdf => isAr ? 'مشاركة' : 'Share';
  String get downloadPdf => isAr ? 'تنزيل على الهاتف' : 'Save to Phone';
  String get pdfSavedTo => isAr ? 'تم حفظ الملف في:' : 'Saved to:';
  String get pdfSaveFailed => isAr ? 'تعذر حفظ الملف' : 'Failed to save file';
  String get reportLang => isAr ? 'لغة التقرير' : 'Report Language';

  // Settings
  String get settingsTitle => isAr ? 'الإعدادات' : 'Settings';
  String get appearanceAndLang => isAr ? 'اللغة والمظهر' : 'Language & Theme';
  String get language => isAr ? 'اللغة' : 'Language';
  String get arabic => isAr ? 'العربية' : 'Arabic';
  String get english => isAr ? 'English' : 'English';
  String get themeMode => isAr ? 'المظهر' : 'Theme';
  String get lightMode => isAr ? 'نهاري' : 'Light';
  String get darkMode => isAr ? 'ليلي' : 'Dark';
  String get systemMode => isAr ? 'تلقائي' : 'System';

  String get institutionInfo => isAr ? 'بيانات المستخدم والجهة' : 'Profile & Institution';
  String get institutionName => isAr ? 'اسم المدرسة / الجامعة / الجهة' : 'School / Institution Name';
  String get teacherName => isAr ? 'اسم المعلم / المشرف' : 'Teacher / Supervisor Name';
  String get className => isAr ? 'اسم الصف / المقرر / الشعبة' : 'Class / Course / Section';

  String get recognitionSettings => isAr ? 'إعدادات الرصد والذكاء الاصطناعي' : 'AI Recognition & Rules';
  String get lateCutoff => isAr ? 'وقت بداية التأخير' : 'Late Arrival Cutoff';
  String get matchThreshold => isAr ? 'دقة مطابقة الوجه' : 'Match Threshold';
  String get matchThresholdHint => isAr
      ? 'القيمة الأعلى أكثر صرامة وأقل عرضة للخطأ'
      : 'Higher values are stricter with fewer false matches';
  String get videoInterval => isAr ? 'فاصل فحص إطارات الفيديو' : 'Video Frame Interval';
  String get secondsUnit => isAr ? 'ثانية' : 's';
  String get aiEngineStatus => isAr ? 'حالة محرك الذكاء الاصطناعي' : 'AI Engine Status';
  String get offlineReady => isAr ? 'جاهز (يعمل دون إنترنت)' : 'Ready (100% Offline)';
  String get embeddingsStored => isAr ? 'البصمات المخزنة' : 'Stored face prints';

  String get dataManagement => isAr ? 'إدارة البيانات' : 'Data Management';
  String get clearTodayLogs => isAr ? 'مسح سجل اليوم' : "Clear Today's Log";
  String get clearAllData => isAr ? 'حذف جميع البيانات والطلاب' : 'Delete All Data';
  String get confirm => isAr ? 'تأكيد' : 'Confirm';
  String get confirmClearToday => isAr
      ? 'هل تريد مسح جميع تسجيلات الحضور والانصراف لهذا اليوم؟'
      : 'Clear all attendance records for today?';
  String get confirmClearAll => isAr
      ? 'سيتم حذف جميع الطلاب وصورهم وسجلات الحضور نهائياً. هل أنت متأكد؟'
      : 'This will permanently delete all students, photos, and attendance logs. Continue?';
  String get savedSuccess => isAr ? 'تم الحفظ بنجاح' : 'Saved successfully';
  String get done => isAr ? 'تم' : 'Done';
  String get processing => isAr ? 'جاري المعالجة...' : 'Processing...';
}
