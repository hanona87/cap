class AppStrings {
  const AppStrings(this.languageCode);

  final String languageCode;

  bool get isArabic => languageCode == 'ar';

  String get appTitle => isArabic ? 'مساعد الرؤية' : 'VisionAssist';
  String get assist => isArabic ? 'المساعدة المباشرة' : 'Live Assist';
  String get enroll => isArabic ? 'إضافة صورة' : 'Enroll';
  String get library => isArabic ? 'مكتبة التعرف' : 'Library';
  String get testLab => isArabic ? 'مختبر الاختبار' : 'Test Lab';
  String get language => isArabic ? 'English' : 'العربية';
  String get prototypeWarning => isArabic
      ? 'نموذج أولي غير معتمد للملاحة الآمنة.'
      : 'Prototype only; not a certified mobility aid.';
  String get modelMissing => isArabic
      ? 'ملف النموذج غير مثبت. أضف حزمة الذكاء الاصطناعي المعتمدة.'
      : 'Detector model is not installed. Add the verified AI artifact package.';
  String get cameraStart => isArabic ? 'تشغيل الكاميرا' : 'Start camera';
  String get stopCamera => isArabic ? 'إيقاف الكاميرا' : 'Stop camera';
  String get assistStart => isArabic ? 'بدء المساعدة' : 'Start assist';
  String get assistStop => isArabic ? 'إيقاف المساعدة' : 'Stop assist';
  String get pickPhoto => isArabic ? 'اختيار صورة' : 'Choose photo';
  String get takePhoto => isArabic ? 'التقاط صورة' : 'Take photo';
  String get name => isArabic ? 'الاسم' : 'Name';
  String get person => isArabic ? 'شخص' : 'Person';
  String get object => isArabic ? 'غرض' : 'Object';
  String get consent => isArabic
      ? 'أؤكد موافقة الشخص على تخزين صورته محليًا.'
      : 'I confirm the person consented to local photo storage.';
  String get save => isArabic ? 'حفظ محليًا' : 'Save locally';
  String get emptyLibrary =>
      isArabic ? 'لا توجد عناصر محفوظة.' : 'No enrolled items yet.';
  String get delete => isArabic ? 'حذف' : 'Delete';
  String get connectMock =>
      isArabic ? 'اتصال المحاكاة' : 'Connect mock device';
  String get nearSensor => isArabic ? 'محاكاة مسافة ٤٠ سم' : 'Simulate 40 cm';
  String get farSensor => isArabic ? 'محاكاة مسافة ٨٠ سم' : 'Simulate 80 cm';
  String get vibration => isArabic ? 'اختبار الاهتزاز' : 'Test vibration';
  String get speakArabic => isArabic ? 'نطق عربي' : 'Speak Arabic';
  String get speakEnglish => isArabic ? 'نطق إنجليزي' : 'Speak English';
  String get simulated => isArabic ? 'محاكاة فقط' : 'Simulation only';
  String get noDetection => isArabic ? 'لم يُرصد شيء' : 'No detections';
  String get analyzeFrame => isArabic ? 'تحليل الإطار' : 'Analyze frame';
  String get modelReady => isArabic ? 'النموذج جاهز' : 'Model ready';
  String get sessionSaved => isArabic ? 'تم حفظ الحدث' : 'Event saved';
}
