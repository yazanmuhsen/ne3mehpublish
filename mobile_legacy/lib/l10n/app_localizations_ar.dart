// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'نعمة';

  @override
  String get welcomeTitle => 'أهلاً بك في نعمة';

  @override
  String get welcomeSubtitle =>
      'فائض الطعام والسلع يصل إلى الجمعيات التي تحتاجه.';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get goToLogin => 'تسجيل الدخول';

  @override
  String get goToRegister => 'إنشاء حساب';

  @override
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get loginButton => 'دخول';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get noAccountRegister => 'جديد في نعمة؟ أنشئ حساباً';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب.';

  @override
  String get statusPendingTitle => 'تسجيلك قيد المراجعة';

  @override
  String get statusPendingBody =>
      'يقوم أحد المسؤولين بمراجعة تسجيلك. سيصلك إشعار عند اتخاذ القرار.';

  @override
  String get statusRejectedTitle => 'لم تتم الموافقة على التسجيل';

  @override
  String get statusRejectedBody =>
      'صحّح بياناتك أو المستند، ثم أعد الإرسال للمراجعة.';

  @override
  String statusSubmittedOn(String date) {
    return 'أُرسل في $date';
  }

  @override
  String get rejectionReasonLabel => 'السبب';

  @override
  String get editAndResubmit => 'تعديل وإعادة الإرسال';

  @override
  String get notApprovedBanner => 'هذا الإجراء متاح بعد الموافقة على تسجيلك.';

  @override
  String get checkAgain => 'تحديث';

  @override
  String get logout => 'تسجيل الخروج';

  @override
  String get logoutConfirm => 'تسجيل الخروج؟';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String get homeAdminTitle => 'المسؤول';

  @override
  String get homeDonatorTitle => 'المتبرع';

  @override
  String get homeReceiverTitle => 'الجمعية';

  @override
  String get homeVolunteerTitle => 'مقدّم التطوع';

  @override
  String homeGreeting(String name) {
    return 'مرحباً، $name';
  }

  @override
  String get homePlaceholder => 'ستظهر ميزاتك هنا عند إضافتها.';

  @override
  String todayIs(String date) {
    return 'اليوم $date';
  }

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get confirm => 'تأكيد';

  @override
  String get save => 'حفظ';

  @override
  String get back => 'رجوع';

  @override
  String get myProfile => 'ملفي';

  @override
  String get registerTitle => 'إنشاء حساب';

  @override
  String get registerButton => 'تسجيل';

  @override
  String get alreadyHaveAccount => 'لديك حساب؟ سجّل الدخول';

  @override
  String get logInInstead => 'سجّل الدخول بدلاً من ذلك';

  @override
  String get categoryLabel => 'الفئة';

  @override
  String get categoryBusiness => 'منشأة تجارية';

  @override
  String get categoryCharity => 'جمعية خيرية';

  @override
  String get categorySchool => 'مدرسة';

  @override
  String get categoryUniversity => 'جامعة';

  @override
  String get categoryIndependent => 'متطوع مستقل';

  @override
  String get nameLabelOrg => 'اسم الجهة';

  @override
  String get nameLabelIndependent => 'اسمك أو اسم مجموعتك';

  @override
  String get registrationNumberLabel => 'رقم التسجيل / الترخيص';

  @override
  String get addressLabel => 'العنوان';

  @override
  String get locationLabel => 'الموقع على الخريطة';

  @override
  String get locationOptionalLabel => 'الموقع على الخريطة (اختياري)';

  @override
  String get chooseOnMap => 'اختر على الخريطة';

  @override
  String get locationSelected => 'تم اختيار الموقع ✓';

  @override
  String get contactPersonLabel => 'اسم الشخص المسؤول عن التواصل';

  @override
  String get phoneLabel => 'الهاتف';

  @override
  String get documentLabel => 'المستند الداعم';

  @override
  String get attachDocument => 'إرفاق مستند';

  @override
  String get removeFile => 'إزالة';

  @override
  String get participantsLabel => 'عدد المشاركين';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get passwordHint => '8 أحرف على الأقل، تتضمن حرفاً ورقماً.';

  @override
  String get descriptionLabel => 'الوصف';

  @override
  String get mapTitle => 'اختر الموقع';

  @override
  String get mapHint => 'اضغط على الخريطة أو اسحب لتحريك الدبوس.';

  @override
  String get useMyLocation => 'استخدم موقعي';

  @override
  String get locationPermissionDenied =>
      'تم رفض إذن الموقع. حرّك الدبوس بنفسك.';

  @override
  String get resetRequestTitle => 'إعادة تعيين كلمة المرور';

  @override
  String get sendResetLink => 'أرسل رابط إعادة التعيين';

  @override
  String get resetSentMessage =>
      'إذا كان هذا البريد مسجلاً، فقد أرسلنا رابطاً صالحاً لمدة ساعة واحدة.';

  @override
  String get backToLogin => 'العودة لتسجيل الدخول';

  @override
  String get sendAgain => 'أرسل مجدداً';

  @override
  String get setNewPasswordTitle => 'تعيين كلمة مرور جديدة';

  @override
  String get resetCodeLabel => 'رمز إعادة التعيين';

  @override
  String get resetCodeHint =>
      'افتح الرابط من البريد، أو الصق الرمز الموجود فيه.';

  @override
  String get newPasswordLabel => 'كلمة المرور الجديدة';

  @override
  String get confirmNewPasswordLabel => 'تأكيد كلمة المرور الجديدة';

  @override
  String get setNewPasswordButton => 'تعيين كلمة المرور';

  @override
  String get passwordUpdated => 'تم تحديث كلمة المرور. يرجى تسجيل الدخول.';

  @override
  String get requestNewLink => 'اطلب رابطاً جديداً';

  @override
  String get statusLabel => 'الحالة';

  @override
  String get statusPending => 'قيد المراجعة';

  @override
  String get statusApproved => 'مقبول';

  @override
  String get statusRejected => 'مرفوض';

  @override
  String get statusSuspended => 'موقوف';

  @override
  String get statusDeactivated => 'معطّل';

  @override
  String get statusCancelled => 'ملغى';

  @override
  String get typeDonator => 'متبرع';

  @override
  String get typeReceiver => 'جهة مستفيدة';

  @override
  String get typeVolunteerProvider => 'مقدّم تطوع';

  @override
  String get kindInstitutional => 'مؤسسي';

  @override
  String get kindIndependent => 'مستقل';

  @override
  String get editProfile => 'تعديل الملف';

  @override
  String get viewOnMap => 'عرض على الخريطة';

  @override
  String get requestChange => 'طلب تغيير الاسم / رقم التسجيل';

  @override
  String get requestPendingHint => 'يوجد طلب قيد المراجعة بالفعل';

  @override
  String get changePendingTitle => 'طلب تغيير قيد المراجعة';

  @override
  String changeNameTo(String name) {
    return 'الاسم ← $name';
  }

  @override
  String changeNumberTo(String number) {
    return 'رقم التسجيل ← $number';
  }

  @override
  String get cancelRequest => 'إلغاء الطلب';

  @override
  String get cancelRequestConfirm => 'إلغاء طلب التغيير هذا؟';

  @override
  String get requestCancelled => 'تم إلغاء طلب التغيير';

  @override
  String get alreadyDecided => 'تم البت فيه بالفعل.';

  @override
  String get profileUpdated => 'تم تحديث الملف';

  @override
  String get changeLogo => 'تغيير الشعار';

  @override
  String get replaceDocument => 'استبدال المستند';

  @override
  String get resubmitForReview => 'إعادة الإرسال للمراجعة';

  @override
  String get resubmitted => 'تمت إعادة الإرسال للمراجعة';

  @override
  String get discardTitle => 'تجاهل التغييرات؟';

  @override
  String get keepEditing => 'متابعة التعديل';

  @override
  String get discard => 'تجاهل';

  @override
  String get uploading => 'جارٍ الرفع…';

  @override
  String get changeRequestTitle => 'طلب تغيير';

  @override
  String get currentNameLabel => 'الاسم الحالي';

  @override
  String get currentNumberLabel => 'رقم التسجيل الحالي';

  @override
  String get newNameLabel => 'الاسم الجديد (اختياري)';

  @override
  String get newNumberLabel => 'رقم التسجيل الجديد (اختياري)';

  @override
  String get changeInfo =>
      'تبقى بياناتك الحالية سارية حتى يوافق المسؤول على التغيير.';

  @override
  String get submitRequest => 'إرسال الطلب';

  @override
  String get submitRequestConfirm =>
      'إرسال طلب التغيير؟ ستبقى بياناتك الحالية مستخدمة حتى تتم الموافقة.';

  @override
  String get requestSubmitted => 'تم إرسال الطلب';

  @override
  String get orgNotAvailable => 'هذه الجهة غير متاحة.';

  @override
  String get noRatings => 'لا توجد تقييمات بعد';

  @override
  String ratingSummary(String average, int count) {
    return '$average · $count تقييمات';
  }

  @override
  String get tagsLabel => 'الشارات';

  @override
  String get noTags => 'لا توجد شارات بعد';

  @override
  String get adminQueueTitle => 'قائمة المراجعة';

  @override
  String get tabAccounts => 'الحسابات';

  @override
  String get tabProfileChanges => 'تغييرات الملفات';

  @override
  String get noPendingRegistrations => 'لا توجد تسجيلات قيد المراجعة.';

  @override
  String get noPendingChanges => 'لا توجد تغييرات قيد المراجعة.';

  @override
  String get noAccountsInStatus => 'لا توجد حسابات بهذه الحالة.';

  @override
  String get approve => 'موافقة';

  @override
  String get reject => 'رفض';

  @override
  String get suspend => 'إيقاف';

  @override
  String get deactivate => 'تعطيل';

  @override
  String get reactivate => 'إعادة تفعيل';

  @override
  String approveConfirm(String name) {
    return 'الموافقة على $name؟';
  }

  @override
  String reactivateConfirm(String name) {
    return 'إعادة تفعيل $name؟';
  }

  @override
  String get applyChangesConfirm => 'تطبيق هذه التغييرات؟';

  @override
  String get reasonLabel => 'السبب';

  @override
  String get reasonOptionalLabel => 'السبب (اختياري)';

  @override
  String get rejectRegistrationTitle => 'رفض التسجيل';

  @override
  String get suspendAccountTitle => 'إيقاف الحساب';

  @override
  String get deactivateAccountTitle => 'تعطيل الحساب';

  @override
  String get rejectChangeTitle => 'رفض التغيير';

  @override
  String get suspendWarning =>
      'سيتم تسجيل خروج الجهة وإخفاء عروضها وإلغاء مقترحاتها المعلّقة.';

  @override
  String get deactivateWarning => 'التعطيل نهائي.';

  @override
  String get actionDone => 'تم';

  @override
  String alreadyChangedBy(String status) {
    return 'تم تغيير حالة هذا الحساب إلى $status من قبل شخص آخر.';
  }

  @override
  String get crAlreadyDecided => 'تم البت في هذا الطلب أو إلغاؤه بالفعل.';

  @override
  String get viewDocument => 'عرض المستند';

  @override
  String get noDocument => 'لا يوجد مستند';

  @override
  String get sectionSummary => 'ملخص';

  @override
  String get sectionContact => 'التواصل';

  @override
  String get sectionAddress => 'العنوان';

  @override
  String get sectionRegistration => 'التسجيل';

  @override
  String get sectionParticipants => 'المشاركون';

  @override
  String get sectionHistory => 'سجل الحالة';

  @override
  String get pendingChangeBanner => 'طلب تغيير قيد المراجعة';

  @override
  String get currentLabel => 'الحالي';

  @override
  String get requestedLabel => 'المطلوب';

  @override
  String historyBy(String event, String actor) {
    return '$event · $actor';
  }

  @override
  String get actorSystem => 'النظام';

  @override
  String get eventREGISTERED => 'تسجيل';

  @override
  String get eventAPPROVED => 'موافقة';

  @override
  String get eventREJECTED => 'رفض';

  @override
  String get eventRESUBMITTED => 'إعادة إرسال';

  @override
  String get eventSUSPENDED => 'إيقاف';

  @override
  String get eventDEACTIVATED => 'تعطيل';

  @override
  String get eventREACTIVATED => 'إعادة تفعيل';

  @override
  String get documentTitle => 'المستند';

  @override
  String createdOn(String date) {
    return 'أُنشئ $date';
  }

  @override
  String get errorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get errorAccountLocked => 'محاولات فاشلة كثيرة. حاول لاحقاً.';

  @override
  String errorAccountLockedUntil(String time) {
    return 'محاولات فاشلة كثيرة. حاول مجدداً عند الساعة $time.';
  }

  @override
  String get errorAccountSuspended =>
      'هذا الحساب موقوف. راجع بريدك الإلكتروني للتفاصيل.';

  @override
  String get errorAccountDeactivated => 'تم تعطيل هذا الحساب.';

  @override
  String get errorSessionExpired => 'انتهت جلستك. يرجى تسجيل الدخول مجدداً.';

  @override
  String get errorUnauthenticated => 'يرجى تسجيل الدخول للمتابعة.';

  @override
  String get errorAccountNotApproved =>
      'هذا الإجراء متاح بعد الموافقة على تسجيلك.';

  @override
  String get errorForbidden => 'ليست لديك صلاحية لهذا الإجراء.';

  @override
  String get errorNotFound => 'هذا العنصر لم يعد متاحاً.';

  @override
  String get errorInvalidStatus => 'تم تحديث هذا بالفعل من قبل شخص آخر.';

  @override
  String get errorValidation =>
      'بعض الحقول تحتاج إلى مراجعة. تحقق من الحقول المحددة.';

  @override
  String get errorFileTooLarge => 'حجم الملف أكبر من 5 ميغابايت.';

  @override
  String errorFileTypeNotAllowed(String types) {
    return 'نوع الملف غير مسموح. المسموح: $types.';
  }

  @override
  String get errorServer => 'حدث خطأ ما. يرجى المحاولة مجدداً.';

  @override
  String get errorServiceUnavailable =>
      'الخدمة غير متاحة مؤقتاً ولم يتم تغيير أي شيء. حاول بعد قليل.';

  @override
  String get errorNetwork =>
      'تعذر الوصول إلى الخادم. تحقق من اتصالك وحاول مجدداً.';

  @override
  String get errorUnknown => 'حدث خطأ ما. يرجى المحاولة مجدداً.';

  @override
  String get errorEmailTaken =>
      'هذا البريد مسجّل بالفعل. سجّل الدخول بدلاً من ذلك.';

  @override
  String get errorInvalidOrExpiredToken =>
      'هذا الرابط غير صالح أو منتهي الصلاحية.';

  @override
  String get errorChangeRequestPending => 'يوجد طلب تغيير قيد المراجعة بالفعل.';

  @override
  String get errorUseChangeRequest => 'لتغيير هذا، أرسل طلب تغيير.';

  @override
  String get errorFieldNotEditable => 'لا يمكن تغيير هذا الحقل.';

  @override
  String get errorNotEditableInStatus => 'لا يمكن تعديل حسابك حالياً.';

  @override
  String get errorRateLimited => 'طلبات كثيرة. انتظر دقيقة وحاول مجدداً.';

  @override
  String fieldLengthInvalid(int min, int max) {
    return 'أدخل بين $min و $max حرفاً.';
  }

  @override
  String fieldMaxLength(int max) {
    return 'أدخل $max حرفاً كحد أقصى.';
  }

  @override
  String get fieldEmailInvalid => 'أدخل بريداً إلكترونياً صحيحاً.';

  @override
  String get fieldPhoneInvalid => 'أدخل من 8 إلى 15 رقماً، ويمكن أن يبدأ بـ +.';

  @override
  String get fieldPasswordWeak =>
      'استخدم 8 أحرف على الأقل، تتضمن حرفاً ورقماً.';

  @override
  String get fieldPasswordMismatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get fieldLocationRequired => 'اختر الموقع على الخريطة.';

  @override
  String get fieldLocationInvalid => 'الموقع المختار غير صالح.';

  @override
  String get fieldParticipantsInvalid => 'أدخل عدداً صحيحاً يساوي 1 أو أكثر.';

  @override
  String get fieldDocumentRequired => 'أرفق مستنداً داعماً.';

  @override
  String get fieldReasonRequired => 'أدخل سبباً.';

  @override
  String get fieldChangeNothingChanged =>
      'أدخل اسماً أو رقم تسجيل جديداً مختلفاً عن الحالي.';

  @override
  String get fieldCategoryInvalid => 'اختر فئة.';

  @override
  String get fieldInvalidFormat => 'تحقق من هذه القيمة.';

  @override
  String get fieldValueOutOfRange => 'هذه القيمة خارج النطاق المسموح.';

  @override
  String get notifAccountApproved => 'تمت الموافقة على حسابك';

  @override
  String get notifAccountRejected => 'لم تتم الموافقة على تسجيلك';

  @override
  String get notifAccountReactivated => 'تمت إعادة تفعيل حسابك';

  @override
  String get notifChangeRequestApproved => 'تمت الموافقة على تعديل ملفك';

  @override
  String get notifChangeRequestRejected => 'لم تتم الموافقة على تعديل ملفك';

  @override
  String get notifOfferExpired => 'انتهت صلاحية عرضك';

  @override
  String get notifProposalCancelled => 'أُلغي اقتراح مطابقة';

  @override
  String get notifMatchedOfferCancelled => 'أُلغي عرض تمت مطابقته';

  @override
  String get notifDraftsReady => 'مسودات تبرعك جاهزة للمراجعة';

  @override
  String get notifExtractionFailed => 'تعذّرت قراءة تفاصيل تبرعك';

  @override
  String get notifExtractionNoItems => 'لم يتم العثور على أصناف في وصفك';

  @override
  String get notifRequestExpired => 'انتهت صلاحية طلبك';

  @override
  String get notifRequestClosedDonationContinues => 'أُغلق الطلب، ويستمر تبرعك';

  @override
  String get notifMatchProposed => 'اقتراحات مطابقة جديدة';

  @override
  String get notifMatchAcceptedByOther => 'قبل الطرف الآخر المطابقة';

  @override
  String get notifMatchConfirmed => 'تم تأكيد التبرع';

  @override
  String get notifMatchRejected => 'رُفضت مطابقة';

  @override
  String get notifMatchExpired => 'انتهت مهلة اقتراح مطابقة';

  @override
  String get notifMatchCancelledCompeting =>
      'أُلغيت مطابقة بسبب تأكيد مطابقة أخرى';

  @override
  String get notifMatchCancelledWindowEnded =>
      'أُلغيت مطابقة لانتهاء فترة الاستلام';

  @override
  String get notifCounterpartyUnavailable => 'لم تعد الجهة الأخرى متاحة';

  @override
  String get notifNewMessage => 'رسالة جديدة';

  @override
  String get notifArrangementProposed => 'تم اقتراح ترتيبات التسليم';

  @override
  String get notifArrangementAgreed => 'تم الاتفاق على ترتيبات التسليم';

  @override
  String get notifArrangementRejected => 'رُفضت ترتيبات التسليم';

  @override
  String get notifArrangementChanged => 'تغيّرت ترتيبات التسليم';

  @override
  String get notifCollectionReminder => 'تذكير بموعد الاستلام';

  @override
  String get notifConfirmHandoff => 'يرجى تأكيد التسليم';

  @override
  String get notifConfirmationReminder => 'تذكير: أكّد التسليم';

  @override
  String get notifDonationUnderReview => 'تبرع قيد المراجعة';

  @override
  String get notifDonationCompleted => 'اكتمل التبرع';

  @override
  String get notifDonationExtended => 'تم تمديد وقت التبرع';

  @override
  String get notifDonationResolved => 'تمت تسوية مراجعة التبرع';

  @override
  String get notifReportReceived => 'استلمنا بلاغك';

  @override
  String get notifReportResolved => 'تمت معالجة بلاغ';

  @override
  String get notifReviewDecision => 'قرار بشأن تقييم';

  @override
  String get notifReviewRestored => 'تمت استعادة تقييم';

  @override
  String get notifTagAdded => 'وسم جديد على ملفك';

  @override
  String get notifTagRemoved => 'أُزيل وسم من ملفك';

  @override
  String get notifOpportunityPublished => 'فرصة تطوع جديدة';

  @override
  String get notifApplicationReceived => 'طلب تطوع جديد';

  @override
  String get notifApplicationWithdrawn => 'تم سحب طلب تطوع';

  @override
  String get notifApplicationAccepted => 'تم قبول طلب التطوع الخاص بك';

  @override
  String get notifApplicationRejected => 'لم يتم قبول طلب التطوع الخاص بك';

  @override
  String get notifOpportunityChanged => 'تغيّرت فرصة تطوع';

  @override
  String get notifOpportunityCancelled => 'أُلغيت فرصة تطوع';

  @override
  String get cancelReasonOfferEdited => 'تم تعديل العرض';

  @override
  String get cancelReasonOfferCancelled => 'أُلغي العرض';

  @override
  String get cancelReasonOfferExpired => 'انتهت صلاحية العرض';

  @override
  String get cancelReasonRequestEdited => 'تم تعديل الطلب';

  @override
  String get cancelReasonRequestClosed => 'أُغلق الطلب';

  @override
  String get cancelReasonRequestExpired => 'انتهت صلاحية الطلب';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get markAllRead => 'تحديد الكل كمقروء';

  @override
  String get noNotifications => 'لا توجد إشعارات بعد';

  @override
  String notificationsUnreadLabel(String count) {
    return 'الإشعارات، $count غير مقروءة';
  }

  @override
  String get unreadLabel => 'غير مقروء';

  @override
  String get notifGeneric => 'لديك إشعار جديد';

  @override
  String notifReasonLine(String reason) {
    return 'السبب: $reason';
  }

  @override
  String notifChangeLine(String field, String previous, String next) {
    return 'تغيّر $field من $previous إلى $next';
  }

  @override
  String get notifFieldName => 'الاسم';

  @override
  String get notifFieldRegistrationNumber => 'رقم التسجيل';

  @override
  String notifRequestedName(String name) {
    return 'الاسم المطلوب: $name';
  }

  @override
  String notifRequestedNumber(String number) {
    return 'رقم التسجيل المطلوب: $number';
  }

  @override
  String notifFrom(String name) {
    return 'من $name';
  }

  @override
  String get pushOpen => 'عرض';

  @override
  String get markedAllRead => 'تم تحديد كل الإشعارات كمقروءة';

  @override
  String get offersMyTitle => 'عروضي';

  @override
  String get offerNew => 'عرض جديد';

  @override
  String get offerEditTitle => 'تعديل العرض';

  @override
  String get offerDetailTitle => 'العرض';

  @override
  String get offerAdminTitle => 'العرض (عرض المسؤول)';

  @override
  String get offerItemName => 'اسم الصنف';

  @override
  String get offerCategory => 'الفئة';

  @override
  String get offerUnit => 'الوحدة';

  @override
  String get offerQuantity => 'الكمية';

  @override
  String get offerExpiry => 'تاريخ انتهاء الصلاحية';

  @override
  String get offerAvailabilityStart => 'متاح من';

  @override
  String get offerAvailabilityEnd => 'متاح حتى';

  @override
  String get offerNotes => 'ملاحظات (اختياري)';

  @override
  String get offerHandlingTitle => 'طريقة التعامل (اختياري)';

  @override
  String get handlingRefrigerated => 'يحتاج إلى تبريد';

  @override
  String get handlingSealed => 'تغليف محكم';

  @override
  String get handlingFitsCar => 'يتسع في سيارة ركاب';

  @override
  String get answerYes => 'نعم';

  @override
  String get answerNo => 'لا';

  @override
  String get answerUnset => 'بلا إجابة';

  @override
  String get offerPickup => 'موقع الاستلام';

  @override
  String get offerPickupAddress => 'عنوان الاستلام';

  @override
  String get offerPickupHint => 'مأخوذ من ملفك. أي تغيير يخص هذا العرض فقط.';

  @override
  String get offerWindows => 'أوقات الاستلام';

  @override
  String get offerWindowsHint => 'من 1 إلى 10 أوقات، كل منها ضمن فترة التوفر.';

  @override
  String get offerWindowAdd => 'إضافة وقت';

  @override
  String get offerWindowRemove => 'حذف الوقت';

  @override
  String get offerWindowDate => 'التاريخ';

  @override
  String get offerWindowStart => 'من';

  @override
  String get offerWindowEnd => 'إلى';

  @override
  String offerWindowLabel(String number) {
    return 'الوقت $number';
  }

  @override
  String get offerChooseDate => 'اختر تاريخاً';

  @override
  String get offerPublish => 'نشر العرض';

  @override
  String get offerSave => 'حفظ التغييرات';

  @override
  String get offerCreated => 'تم نشر عرضك.';

  @override
  String get offerSaved => 'تم حفظ التغييرات.';

  @override
  String offerSavedProposalsCancelled(String count) {
    return 'تم حفظ التغييرات. أُلغي $count من اقتراحات المطابقة المفتوحة.';
  }

  @override
  String get offerNoChanges => 'لم يتغير شيء.';

  @override
  String get offerEditWarning =>
      'يؤدي الحفظ إلى إلغاء أي اقتراحات مطابقة مفتوحة لهذا العرض.';

  @override
  String get errorOfferChanged =>
      'تم تعديل هذا العرض من مكان آخر. أعد تحميله وحاول مرة أخرى.';

  @override
  String get errorPhotoLimit => 'يمكنك إضافة 5 صور كحد أقصى.';

  @override
  String get offerReload => 'إعادة التحميل';

  @override
  String get offerCancelAction => 'إلغاء العرض';

  @override
  String get offerCancelTitle => 'إلغاء هذا العرض؟';

  @override
  String get offerCancelWarning =>
      'تُلغى أي اقتراحات مطابقة مفتوحة. لا يمكن التراجع عن ذلك.';

  @override
  String get offerCancelMatchedWarning =>
      'هذا العرض مطابق. سيتم إبلاغ الجمعية بإلغائه مع السبب الذي تكتبه.';

  @override
  String get offerCancelled => 'تم إلغاء العرض.';

  @override
  String get offerKeep => 'الإبقاء على العرض';

  @override
  String get offerEditAction => 'تعديل';

  @override
  String get offerAddPhoto => 'إضافة صورة';

  @override
  String get offerRemovePhoto => 'حذف الصورة';

  @override
  String get offerPhotoRemoveConfirm => 'حذف هذه الصورة؟';

  @override
  String offerPhotos(String count) {
    return 'الصور ($count/5)';
  }

  @override
  String get offerPhotoAdded => 'تمت إضافة الصورة.';

  @override
  String get offerHistory => 'السجل';

  @override
  String get offerStatusHistory => 'تغييرات الحالة';

  @override
  String get offerEditHistory => 'التعديلات';

  @override
  String get offerNoEdits => 'لا توجد تعديلات بعد.';

  @override
  String historyChange(String field, String old, String next) {
    return '$field: من $old إلى $next';
  }

  @override
  String get historyPhotoAdded => 'أُضيفت صورة';

  @override
  String get historyPhotoRemoved => 'حُذفت صورة';

  @override
  String get historyEmptyValue => '(فارغ)';

  @override
  String offerOpenProposals(String count) {
    return 'اقتراحات المطابقة المفتوحة: $count';
  }

  @override
  String offerUntil(String date) {
    return 'حتى $date';
  }

  @override
  String get offersEmpty => 'لا توجد لديك عروض بعد. انشر عرضك الأول.';

  @override
  String get offersEmptyFilter => 'لا توجد عروض بهذه الحالة.';

  @override
  String get filterAll => 'الكل';

  @override
  String get offerExpiredNote =>
      'انتهى تاريخ نهاية التوفر، لذا انتهت صلاحية هذا العرض.';

  @override
  String get homeMyOffers => 'عروضي';

  @override
  String get homeNewOffer => 'عرض جديد';

  @override
  String get offerStatusDraft => 'مسودة';

  @override
  String get offerStatusAvailable => 'متاح';

  @override
  String get offerStatusMatched => 'مطابق';

  @override
  String get offerStatusCollected => 'تم الاستلام';

  @override
  String get offerStatusUnderReview => 'قيد المراجعة';

  @override
  String get offerStatusCompleted => 'مكتمل';

  @override
  String get offerStatusCancelled => 'ملغى';

  @override
  String get offerStatusExpired => 'منتهي الصلاحية';

  @override
  String get catCookedFood => 'طعام مطبوخ';

  @override
  String get catPackagedFood => 'طعام معلّب';

  @override
  String get catFreshProduce => 'خضار وفواكه طازجة';

  @override
  String get catClothing => 'ملابس';

  @override
  String get catCleaningSupplies => 'مواد تنظيف';

  @override
  String get catFurniture => 'أثاث';

  @override
  String get catSchoolSupplies => 'لوازم مدرسية';

  @override
  String get catHygieneProducts => 'منتجات نظافة شخصية';

  @override
  String get catOther => 'أخرى';

  @override
  String get unitKg => 'كغ';

  @override
  String get unitPieces => 'قطعة';

  @override
  String get unitBoxes => 'صندوق';

  @override
  String get unitLitres => 'لتر';

  @override
  String get fieldInPast => 'هذا التاريخ أو الوقت قد مضى.';

  @override
  String get fieldWindowEnded => 'انتهى هذا الوقت بالفعل.';

  @override
  String get fieldWindowOverlap => 'هذا الوقت يتداخل مع وقت آخر.';

  @override
  String get fieldWindowOutside => 'اختر تاريخاً ضمن فترة التوفر.';

  @override
  String get fieldEndAfterStart => 'يجب أن يكون بعد البداية.';

  @override
  String get fieldEndNotBeforeStart => 'يجب أن يكون في تاريخ البداية أو بعده.';

  @override
  String get fieldEndAfterExpiry =>
      'يجب أن يكون في تاريخ انتهاء الصلاحية أو قبله.';

  @override
  String get fieldQuantityRange => 'أدخل كمية أكبر من 0 وحتى 100000.';

  @override
  String get fieldQuantityWhole => 'القطع والصناديق تحتاج إلى عدد صحيح.';

  @override
  String get fieldQuantityFormat => 'أدخل رقماً بخانتين عشريتين كحد أقصى.';

  @override
  String get fieldWindowsCount => 'أضف من 1 إلى 10 أوقات استلام.';

  @override
  String get fieldPickupRequired => 'اختر موقع الاستلام على الخريطة.';

  @override
  String get requestsMyTitle => 'طلباتي';

  @override
  String get requestNew => 'طلب جديد';

  @override
  String get requestEditTitle => 'تعديل الطلب';

  @override
  String get requestDetailTitle => 'الطلب';

  @override
  String get requestAdminTitle => 'الطلب (عرض المسؤول)';

  @override
  String get requestItemNameOptional => 'اسم الصنف (اختياري)';

  @override
  String get requestUrgency => 'الأولوية';

  @override
  String get urgencyLow => 'منخفضة';

  @override
  String get urgencyMedium => 'متوسطة';

  @override
  String get urgencyHigh => 'عالية';

  @override
  String get requestNeededBy => 'مطلوب قبل';

  @override
  String get requestNeededByHint => 'مطلوب عند الأولوية العالية.';

  @override
  String get requestOpenUntil => 'مفتوح حتى';

  @override
  String get requestRequiredTitle => 'شروط التعامل المطلوبة';

  @override
  String get requestRequiredHint =>
      'يستوفي العرض الشرط فقط إذا كانت إجابته نعم.';

  @override
  String get requestLocation => 'موقع التسليم / الاستلام';

  @override
  String get requestAddress => 'العنوان';

  @override
  String get requestPublish => 'نشر الطلب';

  @override
  String get requestCreated => 'تم نشر طلبك.';

  @override
  String get requestEditWarning =>
      'يؤدي الحفظ إلى إلغاء أي اقتراحات مطابقة مفتوحة لهذا الطلب.';

  @override
  String get errorRequestChanged =>
      'تم تعديل هذا الطلب من مكان آخر. أعد تحميله وحاول مرة أخرى.';

  @override
  String get errorRequestUnavailable => 'لم يعد هذا الطلب مفتوحاً.';

  @override
  String get requestCloseAction => 'إغلاق الطلب';

  @override
  String get requestCloseTitle => 'إغلاق هذا الطلب؟';

  @override
  String get requestCloseWarning =>
      'تُلغى الاقتراحات المفتوحة. تستمر التبرعات المؤكدة ويُبلَّغ أصحابها. لا يمكن إعادة فتح طلب مغلق.';

  @override
  String get requestClosed => 'تم إغلاق الطلب.';

  @override
  String get requestRequested => 'المطلوب';

  @override
  String get requestMatched => 'تمت مطابقته';

  @override
  String get requestRemaining => 'المتبقي';

  @override
  String requestRemainingOf(String remaining, String total, String unit) {
    return 'المتبقي $remaining من $total $unit';
  }

  @override
  String get requestConfirmedMatches => 'المطابقات المؤكدة';

  @override
  String get requestNoMatches => 'لا توجد مطابقات مؤكدة بعد.';

  @override
  String ledgerCounted(String offered, String counted) {
    return 'العرض $offered · المحتسب $counted';
  }

  @override
  String get ledgerConfirmed => 'مؤكدة';

  @override
  String get ledgerCompleted => 'مكتملة';

  @override
  String get ledgerReleased => 'مُحرَّرة';

  @override
  String get requestStatusOpen => 'مفتوح';

  @override
  String get requestStatusMatched => 'مطابق';

  @override
  String get requestStatusFulfilled => 'تمت تلبيته';

  @override
  String get requestStatusClosed => 'مغلق';

  @override
  String get requestStatusExpired => 'منتهي الصلاحية';

  @override
  String get requestsEmpty => 'لا توجد لديك طلبات بعد. انشر طلبك الأول.';

  @override
  String get requestsEmptyFilter => 'لا توجد طلبات بهذه الحالة.';

  @override
  String get homeMyRequests => 'طلباتي';

  @override
  String get homeNewRequest => 'طلب جديد';

  @override
  String get fieldLocked => 'لا يمكن تغييره ما دامت هناك مطابقة مؤكدة.';

  @override
  String fieldQuantityBelowMatched(String matched) {
    return 'لا يمكن أن تقل عن الكمية المطابقة ($matched).';
  }

  @override
  String get fieldOpenUntilAfterNeededBy =>
      'يجب أن يكون في تاريخ «مطلوب قبل» أو قبله.';

  @override
  String get fieldWindowAfterNeededBy =>
      'اختر تاريخاً في تاريخ «مطلوب قبل» أو قبله.';

  @override
  String get requestExpiredNote =>
      'انتهى تاريخ «مفتوح حتى»، لذا انتهت صلاحية هذا الطلب.';

  @override
  String get requestLockedNote =>
      'توجد مطابقة مؤكدة: لا يمكن تغيير الصنف والفئة والوحدة.';

  @override
  String requestUnnamed(String category) {
    return '$category (بلا اسم)';
  }

  @override
  String get homeDescribe => 'صِف تبرعك';

  @override
  String get homeDrafts => 'مسوداتي';

  @override
  String get homeAttention => 'بحاجة إلى انتباهك';

  @override
  String get describeTitle => 'صِف تبرعك';

  @override
  String get describeLabel => 'الوصف';

  @override
  String get describeHint =>
      'اكتب ما تود التبرع به بالعربية أو الإنجليزية. مثال: 20 كيلو أرز و 3 علب حليب تنتهي في 2026-12-01.';

  @override
  String get describePrivacy =>
      'تُحذف عناوين البريد وأرقام الهواتف قبل القراءة الآلية للنص. وتراجع كل مسودة قبل نشر أي شيء.';

  @override
  String get describeSend => 'اقرأ وصفي';

  @override
  String get describeManual => 'استخدم النموذج اليدوي بدلاً من ذلك';

  @override
  String get fieldDescriptionRequired => 'اكتب وصفاً.';

  @override
  String get fieldDescriptionTooLong => '1000 حرف كحد أقصى.';

  @override
  String get extractionTitle => 'وصفك';

  @override
  String get extractionProcessing => 'جارٍ قراءة وصفك…';

  @override
  String get extractionProcessingNote =>
      'يمكنك إغلاق التطبيق؛ سنُعلمك عند الانتهاء.';

  @override
  String extractionDraftsFound(String count) {
    return 'المسودات التي وُجدت: $count';
  }

  @override
  String get extractionNoItems => 'لم يتم العثور على أصناف في وصفك.';

  @override
  String get extractionFailed => 'تعذّرت قراءة وصفك.';

  @override
  String get failureAiUnavailable => 'خدمة القراءة غير متاحة حالياً.';

  @override
  String get failureAiTimeout => 'استغرقت القراءة وقتاً طويلاً.';

  @override
  String get failureAiResponseInvalid => 'أعطت خدمة القراءة إجابة غير صالحة.';

  @override
  String get failureSaveFailed => 'تعذّر حفظ المسودات.';

  @override
  String get failureInterrupted => 'توقفت القراءة قبل اكتمالها.';

  @override
  String get extractionTryAgain => 'حاول مرة أخرى';

  @override
  String get extractionDiscard => 'تجاهل';

  @override
  String get extractionDiscardConfirm => 'تجاهل هذا الوصف؟ سيتم حذفه.';

  @override
  String get extractionDiscarded => 'تم تجاهل الوصف.';

  @override
  String extractionAttempt(String count) {
    return 'المحاولة $count';
  }

  @override
  String get moreItemsFound =>
      'احتوى وصفك على أكثر من 10 أصناف؛ أصبحت أول 10 منها فقط مسودات. أضف الباقي بالنموذج اليدوي أو بوصف جديد.';

  @override
  String get extractionOffers => 'العروض المنشورة';

  @override
  String get extractionDrafts => 'المسودات';

  @override
  String get attentionTitle => 'بحاجة إلى انتباهك';

  @override
  String get attentionEmpty => 'لا شيء يحتاج إلى انتباهك.';

  @override
  String get extractionStatusProcessing => 'قيد المعالجة';

  @override
  String get extractionStatusFailed => 'فشلت';

  @override
  String get extractionStatusNoItems => 'لم يُعثر على أصناف';

  @override
  String get extractionStatusCompleted => 'مكتملة';

  @override
  String get draftsTitle => 'مسوداتي';

  @override
  String get draftsEmpty => 'لا توجد مسودات بعد. صِف تبرعاً للحصول عليها.';

  @override
  String get draftUntitled => 'صنف بلا اسم';

  @override
  String get draftIncomplete => 'تحتاج إلى تفاصيل';

  @override
  String get draftReviewTitle => 'مراجعة المسودة';

  @override
  String get draftOriginal => 'وصفك';

  @override
  String get suggestedByAi => 'مقترح من الذكاء الاصطناعي';

  @override
  String hintNotStated(String field) {
    return 'لم يذكر الوصف $field. ما هو؟';
  }

  @override
  String hintAmbiguous(String field) {
    return '$field غير واضح في الوصف. ما هو بالتحديد؟';
  }

  @override
  String get draftSave => 'حفظ المسودة';

  @override
  String get draftSaved => 'تم حفظ المسودة.';

  @override
  String get draftConfirm => 'تأكيد ونشر';

  @override
  String get draftConfirmMessage =>
      'نشر هذه المسودة كعرض متاح؟ يمكن بعدها مطابقتها مع الجمعيات.';

  @override
  String get draftConfirmed => 'تم نشر العرض.';

  @override
  String get draftDelete => 'حذف المسودة';

  @override
  String get draftDeleteConfirm => 'حذف هذه المسودة؟';

  @override
  String get draftDeleted => 'تم حذف المسودة.';

  @override
  String get homeMatches => 'اقتراحات المطابقة';

  @override
  String get homeBrowse => 'تصفّح العروض المتاحة';

  @override
  String get adminMatchingSettings => 'إعدادات المطابقة';

  @override
  String get adminMatches => 'كل الاقتراحات والمطابقات';

  @override
  String get matchesTitle => 'اقتراحات المطابقة';

  @override
  String get inboxNeedsResponse => 'بانتظار ردي';

  @override
  String get inboxWaiting => 'بانتظار الطرف الآخر';

  @override
  String get inboxConfirmed => 'مؤكدة';

  @override
  String get inboxClosed => 'مغلقة';

  @override
  String get inboxEmptyNeeds => 'لا شيء بانتظار ردك.';

  @override
  String get inboxEmpty => 'لا توجد اقتراحات هنا.';

  @override
  String get matchStatusPending => 'مقترحة';

  @override
  String get matchStatusDonorAccepted => 'قبلها المتبرع';

  @override
  String get matchStatusReceiverAccepted => 'قبلتها الجمعية';

  @override
  String get matchStatusConfirmed => 'مؤكدة';

  @override
  String get matchStatusCompleted => 'مكتملة';

  @override
  String get matchStatusRejected => 'مرفوضة';

  @override
  String get matchStatusExpired => 'منتهية المهلة';

  @override
  String get matchStatusCancelled => 'ملغاة';

  @override
  String get fitPartial => 'تغطي جزءاً من الحاجة';

  @override
  String get fitFull => 'تغطي الحاجة كاملة';

  @override
  String get fitOversized => 'أكثر من المطلوب';

  @override
  String get fitDifferentUnit => 'وحدة مختلفة — لا تُحتسب';

  @override
  String get sourceAi => 'تم التحقق من نوع الصنف آلياً';

  @override
  String get sourceCategoryOnly => 'الفئة نفسها (لا يوجد اسم صنف للمقارنة)';

  @override
  String get sourceFallback => 'الفئة نفسها؛ لم يُتحقق من نوع الصنف';

  @override
  String get cancelOfferEdited => 'تم تعديل العرض';

  @override
  String get cancelOfferCancelled => 'تم إلغاء العرض';

  @override
  String get cancelOfferExpired => 'انتهت صلاحية العرض';

  @override
  String get cancelRequestEdited => 'تم تعديل الطلب';

  @override
  String get cancelRequestClosed => 'تم إغلاق الطلب';

  @override
  String get cancelRequestExpired => 'انتهت صلاحية الطلب';

  @override
  String get cancelAccountRestricted => 'لم تعد إحدى الجهتين متاحة';

  @override
  String get cancelCompetingOfferMatched => 'تمت مطابقة العرض مع طلب آخر';

  @override
  String get cancelRequestFullyCovered => 'تمت تغطية الطلب بالكامل';

  @override
  String get cancelCollectionWindowEnded => 'انتهت أوقات الاستلام';

  @override
  String get cancelByDonor => 'ألغاه المتبرع';

  @override
  String get cancelByAdmin => 'ألغاه مسؤول';

  @override
  String timeLeftHours(String hours, String minutes) {
    return 'متبقٍ $hours س $minutes د';
  }

  @override
  String timeLeftMinutes(String minutes) {
    return 'متبقٍ $minutes د';
  }

  @override
  String get timeLeftUnderMinute => 'أقل من دقيقة متبقية';

  @override
  String get closesByWindows => 'تُغلق بانتهاء أوقات الاستلام';

  @override
  String get closesByExpiry => 'تُغلق بانتهاء مهلة الرد';

  @override
  String distanceKm(String km) {
    return 'نحو $km كم';
  }

  @override
  String get distanceUnder1 => 'أقل من 1 كم';

  @override
  String matchScore(String score) {
    return 'النتيجة $score';
  }

  @override
  String get scoreTitle => 'كيف حُسبت النتيجة';

  @override
  String get compSuitability => 'نوع الصنف';

  @override
  String get compQuantity => 'الكمية';

  @override
  String get compLocation => 'المسافة';

  @override
  String get compAvailability => 'أوقات الاستلام';

  @override
  String get compUrgency => 'الأولوية';

  @override
  String get colValue => 'القيمة';

  @override
  String get colWeight => 'الوزن';

  @override
  String get colPoints => 'النقاط';

  @override
  String get scoreTotal => 'المجموع';

  @override
  String get explanationTitle => 'لماذا هذه المطابقة';

  @override
  String explainTemplate(String score, String fit, String best, String worst) {
    return '$score من 100. $fit. أقوى عامل: $best. أضعف عامل: $worst.';
  }

  @override
  String get currentFitTitle => 'الآن';

  @override
  String currentFitText(String remaining, String count, String unit) {
    return 'ما زال مطلوباً: $remaining $unit · سيُحتسب: $count $unit';
  }

  @override
  String get matchOfferSection => 'العرض';

  @override
  String get matchRequestSection => 'الطلب';

  @override
  String get matchCounterparty => 'الجهة';

  @override
  String get matchLocationSection => 'العنوان والموقع';

  @override
  String get matchHistory => 'السجل';

  @override
  String get matchPrivacyNote =>
      'يظهر العنوان والموقع وبيانات التواصل بعد قبول الجهتين.';

  @override
  String get matchAccept => 'قبول';

  @override
  String get matchReject => 'رفض';

  @override
  String get acceptConfirmMessage => 'قبول هذه المطابقة؟ لا يمكن سحب القبول.';

  @override
  String get acceptedWaiting => 'تم القبول. بانتظار الجهة الأخرى.';

  @override
  String get matchConfirmedToast => 'تم تأكيد المطابقة.';

  @override
  String get rejectMessage => 'رفض هذه المطابقة؟ لن تُقترح مرة أخرى.';

  @override
  String get rejectReasonLabel => 'السبب (اختياري)';

  @override
  String get rejectedToast => 'تم رفض المطابقة.';

  @override
  String reasonShown(String reason) {
    return 'السبب: $reason';
  }

  @override
  String countedLabel(String qty, String unit) {
    return 'المحتسب: $qty $unit';
  }

  @override
  String get waitingOther => 'بانتظار الجهة الأخرى';

  @override
  String get rankedTitleOffer => 'اقتراحات هذا العرض';

  @override
  String get rankedTitleRequest => 'اقتراحات هذا الطلب';

  @override
  String get rankedEmpty => 'لا توجد اقتراحات بعد.';

  @override
  String get seeProposals => 'عرض الاقتراحات';

  @override
  String get browseTitle => 'العروض المتاحة';

  @override
  String get browseEmpty => 'لا توجد عروض متاحة حالياً.';

  @override
  String get browseHasProposal => 'لديك اقتراح لهذا العرض';

  @override
  String get browseOpenProposal => 'افتح اقتراحي';

  @override
  String get noRatingsYet => 'لا توجد تقييمات بعد';

  @override
  String get browseInfo =>
      'لا يمكن طلب العروض مباشرة: يقترح النظام مطابقات مع طلباتك.';

  @override
  String get browseFeatured => 'مميّز';

  @override
  String get tagVerified => 'موثّقة';

  @override
  String get settingsWeights => 'الأوزان (المجموع 100)';

  @override
  String settingsWeightsTotal(String total) {
    return 'المجموع: $total';
  }

  @override
  String get settingsNear => 'المسافة القريبة (كم)';

  @override
  String get settingsMax => 'أقصى مسافة (كم)';

  @override
  String get settingsOverlap => 'أقل تداخل للتسليم (دقائق)';

  @override
  String get settingsMinScore => 'أدنى نتيجة للمطابقة';

  @override
  String get settingsResponse => 'مهلة الرد (ساعات)';

  @override
  String get settingsSave => 'حفظ الإعدادات';

  @override
  String get settingsSaved => 'تم حفظ الإعدادات.';

  @override
  String get settingsHistory => 'سجل التغييرات';

  @override
  String get settingsHistoryEmpty => 'لا توجد تغييرات بعد.';

  @override
  String get settingsNote =>
      'تنطبق التغييرات على عمليات المطابقة اللاحقة والاقتراحات الجديدة فقط.';

  @override
  String settingsVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String settingChangeLine(String field, String from, String to) {
    return '$field: $from ← $to';
  }

  @override
  String get fieldWeightsTotal => 'يجب أن يكون مجموع الأوزان 100.';

  @override
  String get fieldDistanceOrder => 'يجب أن تكون المسافة القريبة أقل من القصوى.';

  @override
  String get fieldWholeNumber => 'أدخل عدداً صحيحاً.';

  @override
  String get adminMatchesTitle => 'كل الاقتراحات والمطابقات';

  @override
  String get adminMatchesEmpty => 'لا توجد اقتراحات أو مطابقات.';

  @override
  String get adminAiReason => 'سبب الذكاء الاصطناعي';

  @override
  String get adminSource => 'التحقق من نوع الصنف';

  @override
  String get adminExplanationAi => 'الشرح مكتوب آلياً';

  @override
  String get adminExplanationTemplate => 'الشرح من القالب';

  @override
  String adminMinScore(String score) {
    return 'أدنى نتيجة مستخدمة: $score';
  }

  @override
  String adminDistance(String km) {
    return 'المسافة: $km كم';
  }

  @override
  String adminBestOverlap(String value) {
    return 'أفضل تداخل: $value';
  }

  @override
  String get adminDonor => 'المتبرع';

  @override
  String get adminReceiver => 'الجمعية';

  @override
  String get adminPickup => 'عنوان الاستلام';

  @override
  String get adminRequestAddress => 'عنوان الجمعية';

  @override
  String get adminReadOnly =>
      'يمكن للمسؤولين الاطلاع على الاقتراحات دون قبولها أو رفضها أو إلغائها.';

  @override
  String get errorAlreadyResponded => 'لقد رددت على هذا مسبقاً.';

  @override
  String get errorCounterpartyUnavailable => 'لم تعد الجهة الأخرى متاحة.';

  @override
  String get errorOfferUnavailable => 'لم يعد العرض متاحاً.';

  @override
  String get errorSettingsChanged =>
      'غيّر شخص آخر الإعدادات. أعد التحميل وحاول مرة أخرى.';

  @override
  String get homeDonations => 'تبرعاتي النشطة';

  @override
  String get donationsTitle => 'تبرعاتي';

  @override
  String get donationViewActive => 'نشطة';

  @override
  String get donationViewCompleted => 'مكتملة';

  @override
  String get donationViewCancelled => 'ملغاة';

  @override
  String get donationsEmpty => 'لا توجد تبرعات هنا.';

  @override
  String get donationTitle => 'التبرع';

  @override
  String get openDonation => 'افتح صفحة التبرع';

  @override
  String donationWith(String name) {
    return 'مع $name';
  }

  @override
  String get donationLocations => 'العناوين';

  @override
  String get pickupLocation => 'الاستلام';

  @override
  String get charityLocation => 'الجمعية';

  @override
  String get arrangementTitle => 'ترتيبات الاستلام';

  @override
  String get arrangementNone => 'لا توجد ترتيبات بعد. يمكن لأي طرف أن يقترح.';

  @override
  String get arrangementProposedByMe => 'اقترحتَ — بانتظار الطرف الآخر.';

  @override
  String get arrangementProposedByOther => 'اقترح الطرف الآخر:';

  @override
  String get arrangementAgreed => 'متفق عليه';

  @override
  String get arrangementRejected => 'رُفض آخر اقتراح.';

  @override
  String get arrangementLastAgreed => 'آخر اتفاق (ساري حتى الاتفاق على جديد):';

  @override
  String get methodDonorDelivers => 'المتبرع يوصل';

  @override
  String get methodCharityCollects => 'الجمعية تستلم';

  @override
  String get methodOther => 'أخرى';

  @override
  String get arrangementMethod => 'طريقة النقل';

  @override
  String get arrangementDate => 'التاريخ';

  @override
  String get arrangementTime => 'وقت البدء';

  @override
  String get arrangementLocation => 'المكان';

  @override
  String get arrangementNotes => 'ملاحظات (المركبة، الوصول)';

  @override
  String get arrangementPropose => 'اقترح';

  @override
  String get arrangementCounter => 'اقترح بديلاً';

  @override
  String get arrangementChange => 'غيّر الترتيبات';

  @override
  String get arrangementAccept => 'قبول';

  @override
  String get arrangementReject => 'رفض';

  @override
  String get arrangementSent => 'تم إرسال الاقتراح.';

  @override
  String get arrangementAcceptedToast => 'تم الاتفاق على الترتيبات.';

  @override
  String get arrangementRejectedToast => 'تم رفض الاقتراح.';

  @override
  String get arrangementRejectReason => 'السبب (اختياري)';

  @override
  String get arrangementChangeNote => 'تغييرها يعيدها ليقبلها الطرف الآخر.';

  @override
  String get fieldExpiredFood =>
      'لا يمكن أن يكون التاريخ بعد تاريخ انتهاء الطعام.';

  @override
  String get contactsTitle => 'جهات التسليم';

  @override
  String get myContact => 'جهتي';

  @override
  String get otherContact => 'جهتهم';

  @override
  String get contactNone => 'غير محددة';

  @override
  String get contactName => 'الاسم';

  @override
  String get contactPhone => 'الهاتف';

  @override
  String get contactEdit => 'عدّل جهتي';

  @override
  String get contactSave => 'احفظ الجهة';

  @override
  String get contactSaved => 'تم حفظ الجهة.';

  @override
  String get contactHint => 'من سيسلّم أو يستلم — يمكن إدخال السائق هنا.';

  @override
  String get reportProblem => 'أبلغ عن مشكلة';

  @override
  String get reportType => 'المشكلة';

  @override
  String get problemNoShow => 'عدم الحضور';

  @override
  String get problemItemMismatch => 'اختلاف الصنف';

  @override
  String get problemQuality => 'مشكلة في الجودة';

  @override
  String get problemConduct => 'السلوك';

  @override
  String get problemOther => 'أخرى';

  @override
  String get reportDescription => 'ماذا حدث؟ (10–1000 حرف)';

  @override
  String get reportSend => 'أرسل البلاغ';

  @override
  String get reportReceived => 'تم استلام البلاغ. سيطّلع عليه أحد المسؤولين.';

  @override
  String get reportOpen => 'بلاغك مفتوح.';

  @override
  String get conversationTitle => 'المحادثة';

  @override
  String get conversationEmpty => 'لا توجد رسائل بعد.';

  @override
  String get conversationClosed => 'هذه المحادثة للقراءة فقط الآن.';

  @override
  String get conversationNoAccess =>
      'يطّلع المسؤولون على هذه المحادثة فقط عند وجود بلاغ مفتوح أو أثناء المراجعة.';

  @override
  String get messageHint => 'اكتب رسالة';

  @override
  String get messageSend => 'إرسال';

  @override
  String get administrator => 'المسؤول';

  @override
  String get donationTimeline => 'السجل';

  @override
  String get errorArrangementChanged =>
      'تغيّرت الترتيبات في الأثناء. أعد التحميل وحاول مجدداً.';

  @override
  String get errorHandoffContactRequired =>
      'أضف جهة التسليم الخاصة بك قبل القبول.';

  @override
  String get errorAlreadyExists => 'لديك بلاغ مفتوح هنا بالفعل.';

  @override
  String get handoffTitle => 'تأكيد التسليم';

  @override
  String get handoffWaitAgreed => 'يمكنك التأكيد بعد الاتفاق على الترتيبات.';

  @override
  String get handoffHandedOver => 'تم التسليم';

  @override
  String get handoffReceived => 'تم الاستلام';

  @override
  String get handoffDidNotHappen => 'لم يحدث';

  @override
  String handoffMine(String answer) {
    return 'إجابتي: $answer';
  }

  @override
  String handoffTheirs(String answer) {
    return 'إجابتهم: $answer';
  }

  @override
  String get handoffTheirsNone => 'لم يؤكدوا بعد.';

  @override
  String handoffReceivedQty(String qty, String unit) {
    return 'تم استلام $qty $unit';
  }

  @override
  String handoffReceivedLabel(String unit) {
    return 'الكمية المستلمة ($unit)';
  }

  @override
  String get handoffNoteLabel => 'ملاحظة (مطلوبة إذا اختلفت الكمية)';

  @override
  String get handoffReasonLabel => 'ماذا حدث؟ (مطلوب)';

  @override
  String get handoffConfirmHandedOver =>
      'تأكيد أنك سلّمت التبرع؟ لا يمكن تغيير ذلك.';

  @override
  String get handoffDone => 'شكراً — حُفظت إجابتك.';

  @override
  String get fieldNoteRequiredDiffers => 'أضف ملاحظة: الكمية تختلف عن العرض.';

  @override
  String get fieldReceivedRange => 'أكثر من 0 وبحد أقصى الكمية المعروضة.';

  @override
  String get outcomeCompleted => 'مكتمل';

  @override
  String get outcomeFailed => 'تعذّر الاستلام';

  @override
  String get outcomeCancelled => 'ملغى';

  @override
  String outcomeLine(String outcome) {
    return 'النتيجة: $outcome';
  }

  @override
  String get underReviewBanner => 'قيد المراجعة من قبل مسؤول';

  @override
  String underReviewSince(String date, String hours) {
    return 'منذ $date · $hours س';
  }

  @override
  String underReviewDeadline(String date) {
    return 'موعد المراجعة: $date';
  }

  @override
  String get routeConfirmationTimeout => 'ينقص أحد التأكيدات';

  @override
  String get routeDidNotHappen => 'أُبلغ أنه لم يحدث';

  @override
  String get routeConflict => 'الإجابات متعارضة';

  @override
  String get routeNoConfirmation => 'لا تأكيد بعد الوقت المتفق عليه';

  @override
  String get routeNoArrangement => 'لم يُتفق على ترتيبات';

  @override
  String get routeAdminReport => 'فُتح من بلاغ مشكلة';

  @override
  String get underReviewNote => 'المتاح الآن فقط الرسائل والتأكيد الناقص.';

  @override
  String get adminActions => 'إجراءات المسؤول';

  @override
  String get adminMoveUnderReview => 'انقل إلى المراجعة';

  @override
  String get adminExtend => 'مدّد 48 ساعة';

  @override
  String get adminComplete => 'اعتبره مكتملاً';

  @override
  String get adminCancel => 'اعتبره ملغى (تعذّر الاستلام)';

  @override
  String get adminReasonLabel => 'السبب (مطلوب)';

  @override
  String get adminActionDone => 'تم.';

  @override
  String get underReviewListTitle => 'قيد المراجعة';

  @override
  String get underReviewEmpty => 'لا شيء قيد المراجعة.';

  @override
  String underReviewAge(String hours) {
    return '$hours س قيد المراجعة';
  }

  @override
  String get errorNoOpenReport => 'لا يوجد بلاغ مشكلة مفتوح على هذا التبرع.';

  @override
  String get historyTitle => 'سجل التبرعات';

  @override
  String get historyAllCategories => 'كل الفئات';

  @override
  String historyFrom(String date) {
    return 'من $date';
  }

  @override
  String historyTo(String date) {
    return 'إلى $date';
  }

  @override
  String get historyAnyFrom => 'من تاريخ';

  @override
  String get historyAnyTo => 'إلى تاريخ';

  @override
  String get historyClearDates => 'امسح التواريخ';

  @override
  String get historyNewest => 'الأحدث أولاً';

  @override
  String get historyOldest => 'الأقدم أولاً';

  @override
  String get historyEmptyFiltered => 'لا توجد تبرعات تطابق هذه المرشحات.';

  @override
  String historyConfirmedOn(String date) {
    return 'تأكّد في $date';
  }

  @override
  String get timelineTitle => 'الخط الزمني';

  @override
  String get timelineOpen => 'افتح الخط الزمني';

  @override
  String get timelineEmpty => 'لا شيء مسجل بعد.';

  @override
  String get timelineSourceMatch => 'المطابقة';

  @override
  String get timelineSourceOffer => 'العرض';

  @override
  String get timelineSourceArrangement => 'الترتيبات';

  @override
  String get timelineSourceConfirmation => 'التأكيد';

  @override
  String get timelineSourceOutcome => 'النتيجة';

  @override
  String get homeImpact => 'أثري';

  @override
  String get impactTitle => 'أثري';

  @override
  String get overviewTitle => 'نظرة عامة على المنصة';

  @override
  String get factorsTitle => 'معاملات الأثر';

  @override
  String impactPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String get impactLastMonth => 'الشهر الماضي';

  @override
  String get impactThisMonth => 'هذا الشهر';

  @override
  String get impactPickPeriod => 'اختر التواريخ';

  @override
  String get impactConfirmed => 'مؤكدة';

  @override
  String get impactCompleted => 'مكتملة';

  @override
  String get impactCancelled => 'ملغاة';

  @override
  String get impactVerified => 'المجاميع المؤكدة';

  @override
  String get impactVerifiedNote =>
      'من التبرعات المكتملة: الكمية التي استلمتها الجمعية.';

  @override
  String get impactEstimated => 'التقديرات';

  @override
  String get impactNoEstimates => 'لا تقديرات: المعاملات اللازمة غير محددة.';

  @override
  String get impactNothing => 'لا توجد تبرعات مكتملة في هذه الفترة.';

  @override
  String get labelVerified => 'مؤكد';

  @override
  String get labelEstimated => 'تقديري';

  @override
  String get metricMeals => 'وجبات';

  @override
  String get metricWaste => 'هدر الطعام المتجنَّب';

  @override
  String get metricCo2 => 'ثاني أكسيد الكربون المتجنَّب';

  @override
  String get metricEstimatedKg => 'الوزن التقديري';

  @override
  String impactFormula(String formula) {
    return 'المعادلة: $formula';
  }

  @override
  String impactFactorLine(
    String kind,
    String value,
    String unit,
    String source,
    String date,
  ) {
    return '$kind = $value $unit · $source · من $date';
  }

  @override
  String get formulaMeals => 'كغ الطعام ÷ كغ لكل وجبة';

  @override
  String get formulaWaste => 'كغ الطعام × معامل الهدر للفئة';

  @override
  String get formulaCo2 => 'كغ الطعام × معامل ثاني أكسيد الكربون للفئة';

  @override
  String get formulaEstimatedKg => 'القطع أو العلب × متوسط الوزن للفئة';

  @override
  String get exportPdf => 'تصدير PDF';

  @override
  String get exportCsv => 'تصدير CSV';

  @override
  String get exportPreparing => 'جارٍ إعداد التقرير…';

  @override
  String get exportFailed => 'تعذّر إنشاء التقرير. حاول مرة أخرى.';

  @override
  String get reportsTitle => 'تقاريري';

  @override
  String get reportsEmpty => 'لا توجد تقارير بعد.';

  @override
  String get reportShare => 'مشاركة';

  @override
  String get overviewAccounts => 'الحسابات حسب النوع والحالة';

  @override
  String get overviewAvailableOffers => 'العروض المتاحة';

  @override
  String get overviewActiveRequests => 'الطلبات النشطة';

  @override
  String get overviewCompletionRate => 'نسبة الإكمال';

  @override
  String get overviewNoRate => 'لا تبرعات مؤكدة في هذه الفترة';

  @override
  String get factorAdd => 'أضف نسخة معامل';

  @override
  String get factorKind => 'النوع';

  @override
  String get factorName => 'الاسم';

  @override
  String get factorValue => 'القيمة (> 0)';

  @override
  String get factorUnit => 'الوحدة';

  @override
  String get factorSource => 'المصدر';

  @override
  String factorEffective(String date) {
    return 'ساري من $date';
  }

  @override
  String get factorSaved => 'تم حفظ المعامل.';

  @override
  String get factorsEmpty => 'لا توجد معاملات.';

  @override
  String get factorKindMeal => 'كغ لكل وجبة';

  @override
  String get factorKindWaste => 'الهدر المتجنَّب لكل كغ';

  @override
  String get factorKindCo2 => 'ثاني أكسيد الكربون المتجنَّب لكل كغ';

  @override
  String get factorKindPiece => 'متوسط الكغ لكل قطعة';

  @override
  String get factorKindBox => 'متوسط الكغ لكل علبة';

  @override
  String get reviewAction => 'تقييم';

  @override
  String get reviewTitle => 'تقييم التبرع';

  @override
  String reviewOf(String name) {
    return 'تقييمك لـ $name';
  }

  @override
  String get reviewFinal => 'لا يمكن تعديل التقييم أو حذفه بعد إرساله.';

  @override
  String get ratingOverall => 'التقييم العام';

  @override
  String get ratingQuality => 'الجودة';

  @override
  String get ratingCondition => 'الحالة';

  @override
  String get ratingFreshness => 'الطزاجة';

  @override
  String get ratingCommunication => 'التواصل';

  @override
  String get ratingCoordination => 'التنسيق';

  @override
  String get ratingPunctuality => 'الالتزام بالموعد';

  @override
  String ratingValue(String value) {
    return '$value من 5';
  }

  @override
  String get ratingRequired => 'اختر تقييماً من 1 إلى 5.';

  @override
  String get quantityMatchedQuestion =>
      'هل طابقت الكمية المستلمة الكمية المتفق عليها؟';

  @override
  String quantityMatchedPrefill(String received, String offered) {
    return 'مُعبّأ من الكمية التي أكدتها: $received من $offered.';
  }

  @override
  String get quantityMatchedYes => 'الكمية مطابقة';

  @override
  String get quantityMatchedNo => 'الكمية غير مطابقة';

  @override
  String get reviewComment => 'تعليق (اختياري)';

  @override
  String get reviewSubmit => 'إرسال التقييم';

  @override
  String get reviewSent => 'شكراً لك. تم نشر تقييمك.';

  @override
  String get reviewsTitle => 'التقييمات';

  @override
  String get noReviews => 'لا توجد تقييمات بعد.';

  @override
  String get reviewReport => 'إبلاغ';

  @override
  String get reviewReportReason => 'لماذا تبلّغ عن هذا التقييم؟';

  @override
  String get reviewReported => 'شكراً لك. سيراجع المشرف البلاغ.';

  @override
  String get reviewRemovedLabel => 'أزاله المشرف';

  @override
  String get reviewReportsTitle => 'التقييمات المُبلَّغ عنها';

  @override
  String get noReviewReports => 'لا توجد تقييمات مُبلَّغ عنها.';

  @override
  String get reportStatusOpen => 'مفتوح';

  @override
  String get reportStatusInvestigation => 'قيد التحقيق';

  @override
  String get reportStatusResolved => 'تمت المعالجة';

  @override
  String reportedBy(String name) {
    return 'المُبلِّغ: $name';
  }

  @override
  String get reviewReportDetail => 'تقييم مُبلَّغ عنه';

  @override
  String reviewFromTo(String reviewer, String reviewee) {
    return '$reviewer ← $reviewee';
  }

  @override
  String get reviewKeep => 'إبقاء';

  @override
  String get reviewRemove => 'إزالة';

  @override
  String get moderationReason => 'سبب القرار';

  @override
  String get reviewKept => 'تم إبقاء التقييم.';

  @override
  String get reviewRemovedToast => 'تمت إزالة التقييم.';

  @override
  String resolutionLabel(String text) {
    return 'القرار: $text';
  }

  @override
  String get viewProfile => 'عرض الملف';

  @override
  String get loadMore => 'عرض المزيد';

  @override
  String get topDonorsTitle => 'أبرز المتبرعين';

  @override
  String get periodMonth => 'شهر';

  @override
  String get periodQuarter => 'ربع سنة';

  @override
  String get periodYear => 'سنة';

  @override
  String get periodCustom => 'مخصص';

  @override
  String rankingScore(String score) {
    return 'النقاط $score';
  }

  @override
  String rankingCompleted(String count) {
    return '$count تبرعات مكتملة';
  }

  @override
  String rankingKg(String kg) {
    return 'نحو $kg كغ (تقديري)';
  }

  @override
  String rankingConsistency(String percent) {
    return 'تبرّع في $percent% من الأسابيع';
  }

  @override
  String rankingCharities(String count) {
    return '$count جمعيات استفادت';
  }

  @override
  String rankingRating(String value) {
    return 'التقييم $value من 5';
  }

  @override
  String get rankingHow =>
      'تجمع النقاط بين التبرعات المكتملة والكيلوغرامات التقديرية والانتظام الأسبوعي والتقييم. المساحات المموَّلة لا تُحتسب أبداً.';

  @override
  String get rankingEmpty => 'لا توجد تبرعات مكتملة في هذه الفترة.';

  @override
  String get placementFeatured => 'مميّزة';

  @override
  String get placementSponsored => 'مموَّلة';

  @override
  String get placementsTitle => 'المساحات المميّزة';

  @override
  String get placementsHome => 'منظمات مميّزة';

  @override
  String get placementNew => 'مساحة جديدة';

  @override
  String get placementEdit => 'تعديل المساحة';

  @override
  String get placementOrg => 'المنظمة';

  @override
  String get placementChooseOrg => 'اختر منظمة';

  @override
  String get placementLabelField => 'التصنيف';

  @override
  String get placementStart => 'تاريخ البدء';

  @override
  String get placementEnd => 'تاريخ الانتهاء';

  @override
  String get placementSaved => 'تم حفظ المساحة.';

  @override
  String get placementRemove => 'إزالة المساحة';

  @override
  String get placementRemoveConfirm =>
      'إزالة هذه المساحة؟ ستتوقف عن الظهور فوراً.';

  @override
  String get placementRemoved => 'تمت إزالة المساحة.';

  @override
  String get placementShowingNow => 'معروضة الآن';

  @override
  String get placementScheduled => 'مجدولة';

  @override
  String get placementEnded => 'انتهت';

  @override
  String get placementIncludeEnded => 'إظهار المنتهية';

  @override
  String get placementsEmpty => 'لا توجد مساحات.';

  @override
  String get placementNote =>
      'يمكن عرض عدد محدود فقط من المساحات في الوقت نفسه. لا يوجد أي دفع.';

  @override
  String get placementFeaturedDonorsOnly =>
      'التمييز للمتبرعين فقط؛ استخدم «مموَّلة» للمنظمات الأخرى.';

  @override
  String get suggestionsTitle => 'مقترحات: أبرز متبرعي الشهر الماضي';

  @override
  String get suggestionFeature => 'تمييز';

  @override
  String get noSuggestions =>
      'لا مقترحات: لا توجد تبرعات مكتملة في الشهر الماضي.';

  @override
  String get errorLimitReached =>
      'تم بلوغ الحد الأقصى للمساحات في بعض هذه الأيام.';

  @override
  String get errorPlacementChanged =>
      'عدّل شخص آخر هذه المساحة. راجعها وحاول مرة أخرى.';

  @override
  String get fieldDateNotPast => 'اختر تاريخ اليوم أو تاريخاً لاحقاً.';

  @override
  String get tagsTitle => 'الوسوم';

  @override
  String get tagRecommendationsTitle => 'توصيات الوسوم';

  @override
  String get noTagRecommendations => 'لا توجد توصيات بانتظار القرار.';

  @override
  String tagRecAdd(String tag) {
    return 'توصية: إضافة $tag';
  }

  @override
  String tagRecRemove(String tag) {
    return 'توصية: إزالة $tag';
  }

  @override
  String get tagApprove => 'موافقة';

  @override
  String get tagDismiss => 'تجاهل';

  @override
  String get tagApproved => 'تمت الموافقة على التوصية.';

  @override
  String get tagDismissed => 'تم تجاهل التوصية.';

  @override
  String get tagModeAutomatic => 'تلقائي';

  @override
  String get tagModeRecommended => 'توصية للمشرفين';

  @override
  String get tagModeDerived => 'مشتق من الاعتماد';

  @override
  String get tagGroupQuality => 'الجودة';

  @override
  String get tagGroupContribution => 'المساهمة';

  @override
  String get tagEdit => 'تعديل الوسم';

  @override
  String get criterionMinAverage => 'أدنى متوسط تقييم';

  @override
  String get criterionMinReviews => 'أدنى عدد تقييمات ظاهرة';

  @override
  String get criterionMinCompleted => 'أدنى عدد تبرعات مكتملة';

  @override
  String get criterionTopN => 'أعلى N في آخر ربع سنة مكتمل';

  @override
  String get tagNextReassessment =>
      'تُطبَّق التغييرات في إعادة التقييم القادمة.';

  @override
  String get tagSaved => 'تم حفظ الوسم.';

  @override
  String get tagRevoke => 'سحب';

  @override
  String get tagRevokeReason => 'سبب السحب';

  @override
  String get tagRevoked => 'تم سحب الوسم. لن يُمنح تلقائياً حتى تُعيد تفعيله.';

  @override
  String get tagReEnable => 'إعادة التفعيل';

  @override
  String get tagReEnabled => 'أُعيد تفعيل المنح التلقائي.';

  @override
  String get tagNotShown => 'غير ظاهر';

  @override
  String get tagShown => 'ظاهر';

  @override
  String get errorTagChanged => 'عدّل شخص آخر هذا الوسم. راجعه وحاول مرة أخرى.';

  @override
  String get homeOpportunities => 'فرص التطوع';

  @override
  String get homeFindOpportunities => 'ابحث عن فرص تطوع';

  @override
  String get homeMyApplications => 'طلباتي';

  @override
  String get oppNew => 'فرصة جديدة';

  @override
  String get oppEdit => 'تعديل الفرصة';

  @override
  String get oppTitleField => 'العنوان';

  @override
  String get oppActivity => 'وصف النشاط';

  @override
  String get oppResponsibilities => 'المهام';

  @override
  String get oppNeeded => 'عدد المتطوعين المطلوب';

  @override
  String get oppAddress => 'الموقع';

  @override
  String get oppPickOnMap => 'اختر على الخريطة';

  @override
  String get oppDate => 'التاريخ';

  @override
  String get oppStart => 'وقت البدء';

  @override
  String get oppEnd => 'وقت الانتهاء';

  @override
  String get oppSkills => 'المهارات المطلوبة (اختياري)';

  @override
  String get oppMinAge => 'الحد الأدنى للعمر (اختياري)';

  @override
  String get oppPublish => 'نشر';

  @override
  String get oppSaved => 'تم حفظ الفرصة.';

  @override
  String get oppStatusOpen => 'مفتوحة';

  @override
  String get oppStatusFilled => 'مكتملة العدد';

  @override
  String get oppStatusCompleted => 'منتهية';

  @override
  String get oppStatusCancelled => 'ملغاة';

  @override
  String oppWhen(String date, String start, String end) {
    return '$date · $start–$end';
  }

  @override
  String oppSpots(String accepted, String needed) {
    return '$accepted من $needed متطوعين';
  }

  @override
  String oppMinAgeLine(String age) {
    return 'الحد الأدنى للعمر $age';
  }

  @override
  String oppSkillsLine(String skills) {
    return 'المهارات: $skills';
  }

  @override
  String get oppEmpty => 'لا توجد فرص.';

  @override
  String get oppBrowseEmpty => 'لا توجد فرص مفتوحة مطابقة.';

  @override
  String get oppSearch => 'بحث';

  @override
  String oppWithinKm(String km) {
    return 'ضمن $km كم';
  }

  @override
  String get oppAnyDistance => 'أي مسافة';

  @override
  String get oppCancel => 'إلغاء الفرصة';

  @override
  String get oppCancelReason => 'سبب الإلغاء';

  @override
  String get oppCancelled => 'تم إلغاء الفرصة.';

  @override
  String get oppComplete => 'تسجيل الحضور وإنهاء الفرصة';

  @override
  String oppAttended(String max) {
    return 'الحضور ($max معروض)';
  }

  @override
  String get oppCompleted => 'تم إنهاء الفرصة.';

  @override
  String get oppApplications => 'الطلبات';

  @override
  String get oppNoApplications => 'لا توجد طلبات بعد.';

  @override
  String get appAccept => 'قبول';

  @override
  String get appReject => 'رفض';

  @override
  String get appRejectReason => 'السبب (اختياري)';

  @override
  String get appOverCapacity =>
      'قبول هذا الطلب يتجاوز العدد المطلوب. هل تريد القبول على أي حال؟';

  @override
  String get appAccepted => 'تم قبول الطلب.';

  @override
  String get appRejected => 'تم رفض الطلب.';

  @override
  String get appStatusPending => 'قيد الانتظار';

  @override
  String get appStatusAccepted => 'مقبول';

  @override
  String get appStatusRejected => 'مرفوض';

  @override
  String get appStatusWithdrawn => 'مسحوب';

  @override
  String get appStatusCancelled => 'ملغى';

  @override
  String get appStatusClosed => 'مغلق';

  @override
  String appParticipants(String count) {
    return '$count مشاركين';
  }

  @override
  String get appApply => 'تقديم طلب';

  @override
  String get appCount => 'عدد المشاركين';

  @override
  String get appNote => 'ملاحظة (اختياري)';

  @override
  String get appContactName => 'اسم جهة الاتصال';

  @override
  String get appContactPhone => 'هاتف جهة الاتصال';

  @override
  String get appDeclaration =>
      'أؤكد أن المشاركين يستوفون المهارات والحد الأدنى للعمر المطلوبين، وأننا نحمل أي موافقات لازمة.';

  @override
  String get appSent => 'تم إرسال الطلب.';

  @override
  String get appWithdraw => 'سحب الطلب';

  @override
  String get appWithdrawConfirm => 'هل تريد سحب هذا الطلب؟';

  @override
  String get appWithdrawn => 'تم سحب الطلب.';

  @override
  String appContact(String name, String phone) {
    return 'جهة الاتصال: $name · $phone';
  }

  @override
  String appAttendedLine(String count) {
    return 'الحضور: $count';
  }

  @override
  String appMine(String status) {
    return 'طلبك: $status';
  }

  @override
  String get appNone => 'لا توجد طلبات.';

  @override
  String get errorParticipantsBelowMinimum =>
      'يحتاج المتطوعون المستقلون إلى 5 مشاركين على الأقل.';

  @override
  String get errorConfirmationRequired => 'يُرجى التأكيد للمتابعة.';

  @override
  String get errorOpportunityChanged =>
      'تغيّرت هذه الفرصة. راجعها وحاول مرة أخرى.';

  @override
  String get amHomeTitle => 'لوحة المشرف';

  @override
  String get amPendingRegistrations => 'تسجيلات بانتظار المراجعة';

  @override
  String get amPendingChanges => 'طلبات تعديل الملف';

  @override
  String get amUnresolvedReports => 'بلاغات غير محلولة';

  @override
  String get amActiveDonations => 'تبرعات نشطة';

  @override
  String get amPendingTagRecs => 'توصيات وسوم بانتظار القرار';

  @override
  String get amRecentActions => 'آخر إجراءات المشرفين';

  @override
  String get amSearchOrgs => 'البحث عن المنظمات';

  @override
  String get amSearchHint => 'الاسم (بالعربية أو الإنجليزية)';

  @override
  String get amNoResults => 'لم يتم العثور على منظمات.';

  @override
  String get amReportsTitle => 'البلاغات';

  @override
  String get amReportTypeDonation => 'تبرع';

  @override
  String get amReportTypeReview => 'تقييم';

  @override
  String get amReportDetail => 'بلاغ';

  @override
  String get amNotes => 'ملاحظات داخلية';

  @override
  String get amAddNote => 'إضافة ملاحظة';

  @override
  String get amNoteAdded => 'تمت إضافة الملاحظة.';

  @override
  String get amInvestigate => 'بدء التحقيق';

  @override
  String get amInvestigating => 'البلاغ قيد التحقيق.';

  @override
  String get amResolve => 'حلّ البلاغ';

  @override
  String get amResolutionText => 'نص الحل (يُرسل للطرفين)';

  @override
  String get amResolved => 'تم حل البلاغ.';

  @override
  String get amOpenDonation => 'فتح التبرع';

  @override
  String get amModerateReview => 'إبقاء التقييم أو إزالته';

  @override
  String get amParties => 'الأطراف';

  @override
  String get amActionLogTitle => 'سجل إجراءات المشرفين';

  @override
  String get amActionFilter => 'الإجراء';

  @override
  String get amNoActions => 'لا توجد إجراءات.';

  @override
  String get amMonitoringTitle => 'المتابعة';

  @override
  String get amAccountsActive => 'الحسابات النشطة (سجلت الدخول مرة على الأقل)';

  @override
  String get amNewRegistrations => 'تسجيلات جديدة';

  @override
  String get amOffersCreated => 'عروض أُنشئت';

  @override
  String get amRequestsCreated => 'طلبات أُنشئت';

  @override
  String get amDonationsConfirmed => 'تبرعات مؤكدة';

  @override
  String get amDonationsCompleted => 'تبرعات مكتملة';

  @override
  String get amCompletionRate => 'نسبة الإكمال';

  @override
  String get amSettingsTitle => 'الإعدادات';

  @override
  String get amSettingsSaved => 'تم حفظ الإعدادات.';

  @override
  String get amSettingsHistory => 'سجل التغييرات';

  @override
  String get amFixedValues =>
      'ثابت: 5 محاولات دخول فاشلة تقفل الحساب؛ تنتهي الجلسة بعد 30 دقيقة خمول؛ يحتاج المتطوعون المستقلون إلى 5 مشاركين.';

  @override
  String get amAppliesNew => 'تُطبَّق التغييرات على السجلات التي تُنشأ بعدها.';

  @override
  String get amWeightsTotal => 'يجب أن يكون مجموع الأوزان الأربعة 100.';

  @override
  String amChangeLine(String field, String old, String value) {
    return '$field: $old ← $value';
  }

  @override
  String get setLockout => 'مدة القفل (دقائق)';

  @override
  String get setResetLink => 'صلاحية رابط إعادة التعيين (دقائق)';

  @override
  String get setReminderFirst => 'تذكير الاستلام الأول (ساعات قبل)';

  @override
  String get setReminderSecond => 'تذكير الاستلام الثاني (ساعات قبل)';

  @override
  String get setConfirmationReminder => 'تذكير التأكيد الثاني (ساعات)';

  @override
  String get setUnderReviewLimit => 'حد قيد المراجعة (ساعات)';

  @override
  String get setNoConfirmation =>
      'حد عدم التأكيد بعد الموعد المتفق عليه (ساعات)';

  @override
  String get setNoArrangement => 'حد عدم الاتفاق بعد التأكيد (ساعات)';

  @override
  String get setHighlight => 'تمييز قيد المراجعة بعد (أيام)';

  @override
  String get setTopN => 'عدد أبرز المساهمين';

  @override
  String get setWeightCompleted => 'وزن الترتيب: التبرعات المكتملة';

  @override
  String get setWeightKg => 'وزن الترتيب: الكيلوغرامات التقديرية';

  @override
  String get setWeightConsistency => 'وزن الترتيب: الانتظام';

  @override
  String get setWeightRating => 'وزن الترتيب: التقييم';

  @override
  String get setMaxPlacements => 'الحد الأقصى للمساحات النشطة';

  @override
  String get setSchedule => 'إعادة تقييم الوسوم';

  @override
  String get scheduleDaily => 'يومياً';

  @override
  String get scheduleWeekly => 'أسبوعياً';

  @override
  String get scheduleMonthly => 'شهرياً';

  @override
  String get demoAccountsTitle => 'حسابات تجريبية';

  @override
  String get demoAccountsHint =>
      'بيانات تجريبية فقط. اختر حساباً للدخول به، وأعد تحميل الصفحة للبدء من جديد.';

  @override
  String get demoAccountVolunteerGroup => 'مجموعة متطوعين';
}
