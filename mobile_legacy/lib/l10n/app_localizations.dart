import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Ne3meh'**
  String get appTitle;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Ne3meh'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Surplus food and goods reach the charities that need them.'**
  String get welcomeSubtitle;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @goToLogin.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get goToLogin;

  /// No description provided for @goToRegister.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get goToRegister;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginTitle;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginButton;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccountRegister.
  ///
  /// In en, this message translates to:
  /// **'New to Ne3meh? Register'**
  String get noAccountRegister;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get fieldRequired;

  /// No description provided for @statusPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Your registration is under review'**
  String get statusPendingTitle;

  /// No description provided for @statusPendingBody.
  ///
  /// In en, this message translates to:
  /// **'An administrator is reviewing your registration. You will be notified when a decision is made.'**
  String get statusPendingBody;

  /// No description provided for @statusRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Registration not approved'**
  String get statusRejectedTitle;

  /// No description provided for @statusRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'Correct your details or document, then resubmit for review.'**
  String get statusRejectedBody;

  /// No description provided for @statusSubmittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted on {date}'**
  String statusSubmittedOn(String date);

  /// No description provided for @rejectionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get rejectionReasonLabel;

  /// No description provided for @editAndResubmit.
  ///
  /// In en, this message translates to:
  /// **'Edit and resubmit'**
  String get editAndResubmit;

  /// No description provided for @notApprovedBanner.
  ///
  /// In en, this message translates to:
  /// **'This action is available after your registration is approved.'**
  String get notApprovedBanner;

  /// No description provided for @checkAgain.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get checkAgain;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @logoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logoutConfirm;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @homeAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get homeAdminTitle;

  /// No description provided for @homeDonatorTitle.
  ///
  /// In en, this message translates to:
  /// **'Donator'**
  String get homeDonatorTitle;

  /// No description provided for @homeReceiverTitle.
  ///
  /// In en, this message translates to:
  /// **'Charity'**
  String get homeReceiverTitle;

  /// No description provided for @homeVolunteerTitle.
  ///
  /// In en, this message translates to:
  /// **'Volunteer provider'**
  String get homeVolunteerTitle;

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Your features will appear here as they are added.'**
  String get homePlaceholder;

  /// No description provided for @todayIs.
  ///
  /// In en, this message translates to:
  /// **'Today is {date}'**
  String todayIs(String date);

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get myProfile;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get registerTitle;

  /// No description provided for @registerButton.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get registerButton;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Log in'**
  String get alreadyHaveAccount;

  /// No description provided for @logInInstead.
  ///
  /// In en, this message translates to:
  /// **'Log in instead'**
  String get logInInstead;

  /// No description provided for @categoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryLabel;

  /// No description provided for @categoryBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get categoryBusiness;

  /// No description provided for @categoryCharity.
  ///
  /// In en, this message translates to:
  /// **'Charity'**
  String get categoryCharity;

  /// No description provided for @categorySchool.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get categorySchool;

  /// No description provided for @categoryUniversity.
  ///
  /// In en, this message translates to:
  /// **'University'**
  String get categoryUniversity;

  /// No description provided for @categoryIndependent.
  ///
  /// In en, this message translates to:
  /// **'Independent volunteer'**
  String get categoryIndependent;

  /// No description provided for @nameLabelOrg.
  ///
  /// In en, this message translates to:
  /// **'Organization name'**
  String get nameLabelOrg;

  /// No description provided for @nameLabelIndependent.
  ///
  /// In en, this message translates to:
  /// **'Your name or group name'**
  String get nameLabelIndependent;

  /// No description provided for @registrationNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Registration / licence number'**
  String get registrationNumberLabel;

  /// No description provided for @addressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressLabel;

  /// No description provided for @locationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location on map'**
  String get locationLabel;

  /// No description provided for @locationOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Location on map (optional)'**
  String get locationOptionalLabel;

  /// No description provided for @chooseOnMap.
  ///
  /// In en, this message translates to:
  /// **'Choose on map'**
  String get chooseOnMap;

  /// No description provided for @locationSelected.
  ///
  /// In en, this message translates to:
  /// **'Location selected ✓'**
  String get locationSelected;

  /// No description provided for @contactPersonLabel.
  ///
  /// In en, this message translates to:
  /// **'Contact person name'**
  String get contactPersonLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phoneLabel;

  /// No description provided for @documentLabel.
  ///
  /// In en, this message translates to:
  /// **'Supporting document'**
  String get documentLabel;

  /// No description provided for @attachDocument.
  ///
  /// In en, this message translates to:
  /// **'Attach document'**
  String get attachDocument;

  /// No description provided for @removeFile.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFile;

  /// No description provided for @participantsLabel.
  ///
  /// In en, this message translates to:
  /// **'Number of participants'**
  String get participantsLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters, including a letter and a number.'**
  String get passwordHint;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @mapTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose location'**
  String get mapTitle;

  /// No description provided for @mapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the map or drag to move the pin.'**
  String get mapHint;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @locationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied. Move the pin yourself.'**
  String get locationPermissionDenied;

  /// No description provided for @resetRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetRequestTitle;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get sendResetLink;

  /// No description provided for @resetSentMessage.
  ///
  /// In en, this message translates to:
  /// **'If this email is registered, we sent a link. It is valid for 1 hour.'**
  String get resetSentMessage;

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to log in'**
  String get backToLogin;

  /// No description provided for @sendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get sendAgain;

  /// No description provided for @setNewPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Set new password'**
  String get setNewPasswordTitle;

  /// No description provided for @resetCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset code'**
  String get resetCodeLabel;

  /// No description provided for @resetCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Open the link from the email, or paste the code from it.'**
  String get resetCodeHint;

  /// No description provided for @newPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPasswordLabel;

  /// No description provided for @confirmNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get confirmNewPasswordLabel;

  /// No description provided for @setNewPasswordButton.
  ///
  /// In en, this message translates to:
  /// **'Set new password'**
  String get setNewPasswordButton;

  /// No description provided for @passwordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated. Please log in.'**
  String get passwordUpdated;

  /// No description provided for @requestNewLink.
  ///
  /// In en, this message translates to:
  /// **'Request a new link'**
  String get requestNewLink;

  /// No description provided for @statusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get statusLabel;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @statusSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get statusSuspended;

  /// No description provided for @statusDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get statusDeactivated;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @typeDonator.
  ///
  /// In en, this message translates to:
  /// **'Donator'**
  String get typeDonator;

  /// No description provided for @typeReceiver.
  ///
  /// In en, this message translates to:
  /// **'Receiver'**
  String get typeReceiver;

  /// No description provided for @typeVolunteerProvider.
  ///
  /// In en, this message translates to:
  /// **'Volunteer provider'**
  String get typeVolunteerProvider;

  /// No description provided for @kindInstitutional.
  ///
  /// In en, this message translates to:
  /// **'Institutional'**
  String get kindInstitutional;

  /// No description provided for @kindIndependent.
  ///
  /// In en, this message translates to:
  /// **'Independent'**
  String get kindIndependent;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @viewOnMap.
  ///
  /// In en, this message translates to:
  /// **'View on map'**
  String get viewOnMap;

  /// No description provided for @requestChange.
  ///
  /// In en, this message translates to:
  /// **'Request name / registration number change'**
  String get requestChange;

  /// No description provided for @requestPendingHint.
  ///
  /// In en, this message translates to:
  /// **'A request is already under review'**
  String get requestPendingHint;

  /// No description provided for @changePendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Change request under review'**
  String get changePendingTitle;

  /// No description provided for @changeNameTo.
  ///
  /// In en, this message translates to:
  /// **'Name → {name}'**
  String changeNameTo(String name);

  /// No description provided for @changeNumberTo.
  ///
  /// In en, this message translates to:
  /// **'Registration number → {number}'**
  String changeNumberTo(String number);

  /// No description provided for @cancelRequest.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get cancelRequest;

  /// No description provided for @cancelRequestConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel this change request?'**
  String get cancelRequestConfirm;

  /// No description provided for @requestCancelled.
  ///
  /// In en, this message translates to:
  /// **'Change request cancelled'**
  String get requestCancelled;

  /// No description provided for @alreadyDecided.
  ///
  /// In en, this message translates to:
  /// **'It was already decided.'**
  String get alreadyDecided;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get profileUpdated;

  /// No description provided for @changeLogo.
  ///
  /// In en, this message translates to:
  /// **'Change logo'**
  String get changeLogo;

  /// No description provided for @replaceDocument.
  ///
  /// In en, this message translates to:
  /// **'Replace document'**
  String get replaceDocument;

  /// No description provided for @resubmitForReview.
  ///
  /// In en, this message translates to:
  /// **'Resubmit for review'**
  String get resubmitForReview;

  /// No description provided for @resubmitted.
  ///
  /// In en, this message translates to:
  /// **'Resubmitted for review'**
  String get resubmitted;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardTitle;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get uploading;

  /// No description provided for @changeRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Change request'**
  String get changeRequestTitle;

  /// No description provided for @currentNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Current name'**
  String get currentNameLabel;

  /// No description provided for @currentNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Current registration number'**
  String get currentNumberLabel;

  /// No description provided for @newNameLabel.
  ///
  /// In en, this message translates to:
  /// **'New name (optional)'**
  String get newNameLabel;

  /// No description provided for @newNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'New registration number (optional)'**
  String get newNumberLabel;

  /// No description provided for @changeInfo.
  ///
  /// In en, this message translates to:
  /// **'Your current details stay active until an administrator approves the change.'**
  String get changeInfo;

  /// No description provided for @submitRequest.
  ///
  /// In en, this message translates to:
  /// **'Submit request'**
  String get submitRequest;

  /// No description provided for @submitRequestConfirm.
  ///
  /// In en, this message translates to:
  /// **'Submit change request? Your current details stay in use until it is approved.'**
  String get submitRequestConfirm;

  /// No description provided for @requestSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Request submitted'**
  String get requestSubmitted;

  /// No description provided for @orgNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This organization is not available.'**
  String get orgNotAvailable;

  /// No description provided for @noRatings.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet'**
  String get noRatings;

  /// No description provided for @ratingSummary.
  ///
  /// In en, this message translates to:
  /// **'{average} · {count} reviews'**
  String ratingSummary(String average, int count);

  /// No description provided for @tagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsLabel;

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get noTags;

  /// No description provided for @adminQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Review queue'**
  String get adminQueueTitle;

  /// No description provided for @tabAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get tabAccounts;

  /// No description provided for @tabProfileChanges.
  ///
  /// In en, this message translates to:
  /// **'Profile changes'**
  String get tabProfileChanges;

  /// No description provided for @noPendingRegistrations.
  ///
  /// In en, this message translates to:
  /// **'No pending registrations.'**
  String get noPendingRegistrations;

  /// No description provided for @noPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'No pending changes.'**
  String get noPendingChanges;

  /// No description provided for @noAccountsInStatus.
  ///
  /// In en, this message translates to:
  /// **'No accounts with this status.'**
  String get noAccountsInStatus;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @suspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get suspend;

  /// No description provided for @deactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get deactivate;

  /// No description provided for @reactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get reactivate;

  /// No description provided for @approveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Approve {name}?'**
  String approveConfirm(String name);

  /// No description provided for @reactivateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reactivate {name}?'**
  String reactivateConfirm(String name);

  /// No description provided for @applyChangesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Apply these changes?'**
  String get applyChangesConfirm;

  /// No description provided for @reasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reasonLabel;

  /// No description provided for @reasonOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reasonOptionalLabel;

  /// No description provided for @rejectRegistrationTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject registration'**
  String get rejectRegistrationTitle;

  /// No description provided for @suspendAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Suspend account'**
  String get suspendAccountTitle;

  /// No description provided for @deactivateAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Deactivate account'**
  String get deactivateAccountTitle;

  /// No description provided for @rejectChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject change'**
  String get rejectChangeTitle;

  /// No description provided for @suspendWarning.
  ///
  /// In en, this message translates to:
  /// **'The organization will be logged out, its offers hidden, and its pending proposals cancelled.'**
  String get suspendWarning;

  /// No description provided for @deactivateWarning.
  ///
  /// In en, this message translates to:
  /// **'Deactivation is permanent.'**
  String get deactivateWarning;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @alreadyChangedBy.
  ///
  /// In en, this message translates to:
  /// **'This account was already {status} by someone else.'**
  String alreadyChangedBy(String status);

  /// No description provided for @crAlreadyDecided.
  ///
  /// In en, this message translates to:
  /// **'This request was already decided or cancelled.'**
  String get crAlreadyDecided;

  /// No description provided for @viewDocument.
  ///
  /// In en, this message translates to:
  /// **'View document'**
  String get viewDocument;

  /// No description provided for @noDocument.
  ///
  /// In en, this message translates to:
  /// **'No document'**
  String get noDocument;

  /// No description provided for @sectionSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get sectionSummary;

  /// No description provided for @sectionContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get sectionContact;

  /// No description provided for @sectionAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get sectionAddress;

  /// No description provided for @sectionRegistration.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get sectionRegistration;

  /// No description provided for @sectionParticipants.
  ///
  /// In en, this message translates to:
  /// **'Participants'**
  String get sectionParticipants;

  /// No description provided for @sectionHistory.
  ///
  /// In en, this message translates to:
  /// **'Status history'**
  String get sectionHistory;

  /// No description provided for @pendingChangeBanner.
  ///
  /// In en, this message translates to:
  /// **'Pending change request'**
  String get pendingChangeBanner;

  /// No description provided for @currentLabel.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get currentLabel;

  /// No description provided for @requestedLabel.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get requestedLabel;

  /// No description provided for @historyBy.
  ///
  /// In en, this message translates to:
  /// **'{event} · {actor}'**
  String historyBy(String event, String actor);

  /// No description provided for @actorSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get actorSystem;

  /// No description provided for @eventREGISTERED.
  ///
  /// In en, this message translates to:
  /// **'Registered'**
  String get eventREGISTERED;

  /// No description provided for @eventAPPROVED.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get eventAPPROVED;

  /// No description provided for @eventREJECTED.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get eventREJECTED;

  /// No description provided for @eventRESUBMITTED.
  ///
  /// In en, this message translates to:
  /// **'Resubmitted'**
  String get eventRESUBMITTED;

  /// No description provided for @eventSUSPENDED.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get eventSUSPENDED;

  /// No description provided for @eventDEACTIVATED.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get eventDEACTIVATED;

  /// No description provided for @eventREACTIVATED.
  ///
  /// In en, this message translates to:
  /// **'Reactivated'**
  String get eventREACTIVATED;

  /// No description provided for @documentTitle.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get documentTitle;

  /// No description provided for @createdOn.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String createdOn(String date);

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Email or password is incorrect.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorAccountLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts. Try again later.'**
  String get errorAccountLocked;

  /// No description provided for @errorAccountLockedUntil.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts. Try again at {time}.'**
  String errorAccountLockedUntil(String time);

  /// No description provided for @errorAccountSuspended.
  ///
  /// In en, this message translates to:
  /// **'This account is suspended. Check your email for details.'**
  String get errorAccountSuspended;

  /// No description provided for @errorAccountDeactivated.
  ///
  /// In en, this message translates to:
  /// **'This account has been deactivated.'**
  String get errorAccountDeactivated;

  /// No description provided for @errorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please log in again.'**
  String get errorSessionExpired;

  /// No description provided for @errorUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Please log in to continue.'**
  String get errorUnauthenticated;

  /// No description provided for @errorAccountNotApproved.
  ///
  /// In en, this message translates to:
  /// **'This action is available after your registration is approved.'**
  String get errorAccountNotApproved;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission for this action.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer available.'**
  String get errorNotFound;

  /// No description provided for @errorInvalidStatus.
  ///
  /// In en, this message translates to:
  /// **'This was already updated by someone else.'**
  String get errorInvalidStatus;

  /// No description provided for @errorValidation.
  ///
  /// In en, this message translates to:
  /// **'Some fields need attention. Check the highlighted fields.'**
  String get errorValidation;

  /// No description provided for @errorFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is larger than 5 MB.'**
  String get errorFileTooLarge;

  /// No description provided for @errorFileTypeNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This file type is not allowed. Allowed: {types}.'**
  String errorFileTypeNotAllowed(String types);

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorServer;

  /// No description provided for @errorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The service is temporarily unavailable. Nothing was changed; try again shortly.'**
  String get errorServiceUnavailable;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server. Check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorUnknown;

  /// No description provided for @errorEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered. Log in instead.'**
  String get errorEmailTaken;

  /// No description provided for @errorInvalidOrExpiredToken.
  ///
  /// In en, this message translates to:
  /// **'This link is invalid or has expired.'**
  String get errorInvalidOrExpiredToken;

  /// No description provided for @errorChangeRequestPending.
  ///
  /// In en, this message translates to:
  /// **'A change request is already under review.'**
  String get errorChangeRequestPending;

  /// No description provided for @errorUseChangeRequest.
  ///
  /// In en, this message translates to:
  /// **'To change this, submit a change request.'**
  String get errorUseChangeRequest;

  /// No description provided for @errorFieldNotEditable.
  ///
  /// In en, this message translates to:
  /// **'This field cannot be changed.'**
  String get errorFieldNotEditable;

  /// No description provided for @errorNotEditableInStatus.
  ///
  /// In en, this message translates to:
  /// **'Your account cannot be edited right now.'**
  String get errorNotEditableInStatus;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Wait a minute and try again.'**
  String get errorRateLimited;

  /// No description provided for @fieldLengthInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter between {min} and {max} characters.'**
  String fieldLengthInvalid(int min, int max);

  /// No description provided for @fieldMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Enter at most {max} characters.'**
  String fieldMaxLength(int max);

  /// No description provided for @fieldEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get fieldEmailInvalid;

  /// No description provided for @fieldPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter 8 to 15 digits, optionally starting with +.'**
  String get fieldPhoneInvalid;

  /// No description provided for @fieldPasswordWeak.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters, including a letter and a number.'**
  String get fieldPasswordWeak;

  /// No description provided for @fieldPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get fieldPasswordMismatch;

  /// No description provided for @fieldLocationRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the location on the map.'**
  String get fieldLocationRequired;

  /// No description provided for @fieldLocationInvalid.
  ///
  /// In en, this message translates to:
  /// **'The chosen location is not valid.'**
  String get fieldLocationInvalid;

  /// No description provided for @fieldParticipantsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number of 1 or more.'**
  String get fieldParticipantsInvalid;

  /// No description provided for @fieldDocumentRequired.
  ///
  /// In en, this message translates to:
  /// **'Attach a supporting document.'**
  String get fieldDocumentRequired;

  /// No description provided for @fieldReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a reason.'**
  String get fieldReasonRequired;

  /// No description provided for @fieldChangeNothingChanged.
  ///
  /// In en, this message translates to:
  /// **'Enter a new name or registration number that is different from the current one.'**
  String get fieldChangeNothingChanged;

  /// No description provided for @fieldCategoryInvalid.
  ///
  /// In en, this message translates to:
  /// **'Choose a category.'**
  String get fieldCategoryInvalid;

  /// No description provided for @fieldInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'Check this value.'**
  String get fieldInvalidFormat;

  /// No description provided for @fieldValueOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'This value is out of range.'**
  String get fieldValueOutOfRange;

  /// No description provided for @notifAccountApproved.
  ///
  /// In en, this message translates to:
  /// **'Your account was approved'**
  String get notifAccountApproved;

  /// No description provided for @notifAccountRejected.
  ///
  /// In en, this message translates to:
  /// **'Your registration was not approved'**
  String get notifAccountRejected;

  /// No description provided for @notifAccountReactivated.
  ///
  /// In en, this message translates to:
  /// **'Your account was reactivated'**
  String get notifAccountReactivated;

  /// No description provided for @notifChangeRequestApproved.
  ///
  /// In en, this message translates to:
  /// **'Your profile change was approved'**
  String get notifChangeRequestApproved;

  /// No description provided for @notifChangeRequestRejected.
  ///
  /// In en, this message translates to:
  /// **'Your profile change was not approved'**
  String get notifChangeRequestRejected;

  /// No description provided for @notifOfferExpired.
  ///
  /// In en, this message translates to:
  /// **'Your offer has expired'**
  String get notifOfferExpired;

  /// No description provided for @notifProposalCancelled.
  ///
  /// In en, this message translates to:
  /// **'A proposed match was cancelled'**
  String get notifProposalCancelled;

  /// No description provided for @notifMatchedOfferCancelled.
  ///
  /// In en, this message translates to:
  /// **'A matched offer was cancelled'**
  String get notifMatchedOfferCancelled;

  /// No description provided for @notifDraftsReady.
  ///
  /// In en, this message translates to:
  /// **'Your donation drafts are ready to review'**
  String get notifDraftsReady;

  /// No description provided for @notifExtractionFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t read your donation details'**
  String get notifExtractionFailed;

  /// No description provided for @notifExtractionNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items were found in your description'**
  String get notifExtractionNoItems;

  /// No description provided for @notifRequestExpired.
  ///
  /// In en, this message translates to:
  /// **'Your request has expired'**
  String get notifRequestExpired;

  /// No description provided for @notifRequestClosedDonationContinues.
  ///
  /// In en, this message translates to:
  /// **'The request was closed; your donation continues'**
  String get notifRequestClosedDonationContinues;

  /// No description provided for @notifMatchProposed.
  ///
  /// In en, this message translates to:
  /// **'New match suggestions'**
  String get notifMatchProposed;

  /// No description provided for @notifMatchAcceptedByOther.
  ///
  /// In en, this message translates to:
  /// **'The other party accepted a match'**
  String get notifMatchAcceptedByOther;

  /// No description provided for @notifMatchConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Donation confirmed'**
  String get notifMatchConfirmed;

  /// No description provided for @notifMatchRejected.
  ///
  /// In en, this message translates to:
  /// **'A match was declined'**
  String get notifMatchRejected;

  /// No description provided for @notifMatchExpired.
  ///
  /// In en, this message translates to:
  /// **'A match proposal expired'**
  String get notifMatchExpired;

  /// No description provided for @notifMatchCancelledCompeting.
  ///
  /// In en, this message translates to:
  /// **'A match was cancelled because another was confirmed'**
  String get notifMatchCancelledCompeting;

  /// No description provided for @notifMatchCancelledWindowEnded.
  ///
  /// In en, this message translates to:
  /// **'A match was cancelled: the collection window ended'**
  String get notifMatchCancelledWindowEnded;

  /// No description provided for @notifCounterpartyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The other organization is no longer available'**
  String get notifCounterpartyUnavailable;

  /// No description provided for @notifNewMessage.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get notifNewMessage;

  /// No description provided for @notifArrangementProposed.
  ///
  /// In en, this message translates to:
  /// **'Handoff arrangement proposed'**
  String get notifArrangementProposed;

  /// No description provided for @notifArrangementAgreed.
  ///
  /// In en, this message translates to:
  /// **'Handoff arrangement agreed'**
  String get notifArrangementAgreed;

  /// No description provided for @notifArrangementRejected.
  ///
  /// In en, this message translates to:
  /// **'Handoff arrangement declined'**
  String get notifArrangementRejected;

  /// No description provided for @notifArrangementChanged.
  ///
  /// In en, this message translates to:
  /// **'Handoff arrangement changed'**
  String get notifArrangementChanged;

  /// No description provided for @notifCollectionReminder.
  ///
  /// In en, this message translates to:
  /// **'Collection reminder'**
  String get notifCollectionReminder;

  /// No description provided for @notifConfirmHandoff.
  ///
  /// In en, this message translates to:
  /// **'Please confirm the handoff'**
  String get notifConfirmHandoff;

  /// No description provided for @notifConfirmationReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder: confirm the handoff'**
  String get notifConfirmationReminder;

  /// No description provided for @notifDonationUnderReview.
  ///
  /// In en, this message translates to:
  /// **'A donation is under review'**
  String get notifDonationUnderReview;

  /// No description provided for @notifDonationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Donation completed'**
  String get notifDonationCompleted;

  /// No description provided for @notifDonationExtended.
  ///
  /// In en, this message translates to:
  /// **'Donation time extended'**
  String get notifDonationExtended;

  /// No description provided for @notifDonationResolved.
  ///
  /// In en, this message translates to:
  /// **'Donation review resolved'**
  String get notifDonationResolved;

  /// No description provided for @notifReportReceived.
  ///
  /// In en, this message translates to:
  /// **'We received your report'**
  String get notifReportReceived;

  /// No description provided for @notifReportResolved.
  ///
  /// In en, this message translates to:
  /// **'A report was resolved'**
  String get notifReportResolved;

  /// No description provided for @notifReviewDecision.
  ///
  /// In en, this message translates to:
  /// **'Decision on a review'**
  String get notifReviewDecision;

  /// No description provided for @notifReviewRestored.
  ///
  /// In en, this message translates to:
  /// **'A review was restored'**
  String get notifReviewRestored;

  /// No description provided for @notifTagAdded.
  ///
  /// In en, this message translates to:
  /// **'New tag on your profile'**
  String get notifTagAdded;

  /// No description provided for @notifTagRemoved.
  ///
  /// In en, this message translates to:
  /// **'A tag was removed from your profile'**
  String get notifTagRemoved;

  /// No description provided for @notifOpportunityPublished.
  ///
  /// In en, this message translates to:
  /// **'New volunteer opportunity'**
  String get notifOpportunityPublished;

  /// No description provided for @notifApplicationReceived.
  ///
  /// In en, this message translates to:
  /// **'New volunteer application'**
  String get notifApplicationReceived;

  /// No description provided for @notifApplicationWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'A volunteer application was withdrawn'**
  String get notifApplicationWithdrawn;

  /// No description provided for @notifApplicationAccepted.
  ///
  /// In en, this message translates to:
  /// **'Your volunteer application was accepted'**
  String get notifApplicationAccepted;

  /// No description provided for @notifApplicationRejected.
  ///
  /// In en, this message translates to:
  /// **'Your volunteer application was not accepted'**
  String get notifApplicationRejected;

  /// No description provided for @notifOpportunityChanged.
  ///
  /// In en, this message translates to:
  /// **'A volunteer opportunity changed'**
  String get notifOpportunityChanged;

  /// No description provided for @notifOpportunityCancelled.
  ///
  /// In en, this message translates to:
  /// **'A volunteer opportunity was cancelled'**
  String get notifOpportunityCancelled;

  /// No description provided for @cancelReasonOfferEdited.
  ///
  /// In en, this message translates to:
  /// **'The offer was edited'**
  String get cancelReasonOfferEdited;

  /// No description provided for @cancelReasonOfferCancelled.
  ///
  /// In en, this message translates to:
  /// **'The offer was cancelled'**
  String get cancelReasonOfferCancelled;

  /// No description provided for @cancelReasonOfferExpired.
  ///
  /// In en, this message translates to:
  /// **'The offer expired'**
  String get cancelReasonOfferExpired;

  /// No description provided for @cancelReasonRequestEdited.
  ///
  /// In en, this message translates to:
  /// **'The request was edited'**
  String get cancelReasonRequestEdited;

  /// No description provided for @cancelReasonRequestClosed.
  ///
  /// In en, this message translates to:
  /// **'The request was closed'**
  String get cancelReasonRequestClosed;

  /// No description provided for @cancelReasonRequestExpired.
  ///
  /// In en, this message translates to:
  /// **'The request expired'**
  String get cancelReasonRequestExpired;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get noNotifications;

  /// No description provided for @notificationsUnreadLabel.
  ///
  /// In en, this message translates to:
  /// **'Notifications, {count} unread'**
  String notificationsUnreadLabel(String count);

  /// No description provided for @unreadLabel.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get unreadLabel;

  /// No description provided for @notifGeneric.
  ///
  /// In en, this message translates to:
  /// **'You have a new notification'**
  String get notifGeneric;

  /// No description provided for @notifReasonLine.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String notifReasonLine(String reason);

  /// No description provided for @notifChangeLine.
  ///
  /// In en, this message translates to:
  /// **'{field} changed from {previous} to {next}'**
  String notifChangeLine(String field, String previous, String next);

  /// No description provided for @notifFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get notifFieldName;

  /// No description provided for @notifFieldRegistrationNumber.
  ///
  /// In en, this message translates to:
  /// **'Registration number'**
  String get notifFieldRegistrationNumber;

  /// No description provided for @notifRequestedName.
  ///
  /// In en, this message translates to:
  /// **'Requested name: {name}'**
  String notifRequestedName(String name);

  /// No description provided for @notifRequestedNumber.
  ///
  /// In en, this message translates to:
  /// **'Requested registration number: {number}'**
  String notifRequestedNumber(String number);

  /// No description provided for @notifFrom.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String notifFrom(String name);

  /// No description provided for @pushOpen.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get pushOpen;

  /// No description provided for @markedAllRead.
  ///
  /// In en, this message translates to:
  /// **'All notifications marked read'**
  String get markedAllRead;

  /// No description provided for @offersMyTitle.
  ///
  /// In en, this message translates to:
  /// **'My offers'**
  String get offersMyTitle;

  /// No description provided for @offerNew.
  ///
  /// In en, this message translates to:
  /// **'New offer'**
  String get offerNew;

  /// No description provided for @offerEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit offer'**
  String get offerEditTitle;

  /// No description provided for @offerDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get offerDetailTitle;

  /// No description provided for @offerAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Offer (administrator view)'**
  String get offerAdminTitle;

  /// No description provided for @offerItemName.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get offerItemName;

  /// No description provided for @offerCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get offerCategory;

  /// No description provided for @offerUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get offerUnit;

  /// No description provided for @offerQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get offerQuantity;

  /// No description provided for @offerExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get offerExpiry;

  /// No description provided for @offerAvailabilityStart.
  ///
  /// In en, this message translates to:
  /// **'Available from'**
  String get offerAvailabilityStart;

  /// No description provided for @offerAvailabilityEnd.
  ///
  /// In en, this message translates to:
  /// **'Available until'**
  String get offerAvailabilityEnd;

  /// No description provided for @offerNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get offerNotes;

  /// No description provided for @offerHandlingTitle.
  ///
  /// In en, this message translates to:
  /// **'Handling (optional)'**
  String get offerHandlingTitle;

  /// No description provided for @handlingRefrigerated.
  ///
  /// In en, this message translates to:
  /// **'Needs refrigeration'**
  String get handlingRefrigerated;

  /// No description provided for @handlingSealed.
  ///
  /// In en, this message translates to:
  /// **'Sealed packaging'**
  String get handlingSealed;

  /// No description provided for @handlingFitsCar.
  ///
  /// In en, this message translates to:
  /// **'Fits in a passenger car'**
  String get handlingFitsCar;

  /// No description provided for @answerYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get answerYes;

  /// No description provided for @answerNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get answerNo;

  /// No description provided for @answerUnset.
  ///
  /// In en, this message translates to:
  /// **'Not answered'**
  String get answerUnset;

  /// No description provided for @offerPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup location'**
  String get offerPickup;

  /// No description provided for @offerPickupAddress.
  ///
  /// In en, this message translates to:
  /// **'Pickup address'**
  String get offerPickupAddress;

  /// No description provided for @offerPickupHint.
  ///
  /// In en, this message translates to:
  /// **'Prefilled from your profile. A change applies to this offer only.'**
  String get offerPickupHint;

  /// No description provided for @offerWindows.
  ///
  /// In en, this message translates to:
  /// **'Collection windows'**
  String get offerWindows;

  /// No description provided for @offerWindowsHint.
  ///
  /// In en, this message translates to:
  /// **'1 to 10 windows, each inside the availability dates.'**
  String get offerWindowsHint;

  /// No description provided for @offerWindowAdd.
  ///
  /// In en, this message translates to:
  /// **'Add window'**
  String get offerWindowAdd;

  /// No description provided for @offerWindowRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove window'**
  String get offerWindowRemove;

  /// No description provided for @offerWindowDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get offerWindowDate;

  /// No description provided for @offerWindowStart.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get offerWindowStart;

  /// No description provided for @offerWindowEnd.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get offerWindowEnd;

  /// No description provided for @offerWindowLabel.
  ///
  /// In en, this message translates to:
  /// **'Window {number}'**
  String offerWindowLabel(String number);

  /// No description provided for @offerChooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get offerChooseDate;

  /// No description provided for @offerPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish offer'**
  String get offerPublish;

  /// No description provided for @offerSave.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get offerSave;

  /// No description provided for @offerCreated.
  ///
  /// In en, this message translates to:
  /// **'Your offer is published.'**
  String get offerCreated;

  /// No description provided for @offerSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved.'**
  String get offerSaved;

  /// No description provided for @offerSavedProposalsCancelled.
  ///
  /// In en, this message translates to:
  /// **'Changes saved. {count} open match proposals were cancelled.'**
  String offerSavedProposalsCancelled(String count);

  /// No description provided for @offerNoChanges.
  ///
  /// In en, this message translates to:
  /// **'Nothing changed.'**
  String get offerNoChanges;

  /// No description provided for @offerEditWarning.
  ///
  /// In en, this message translates to:
  /// **'Saving cancels any open match proposals for this offer.'**
  String get offerEditWarning;

  /// No description provided for @errorOfferChanged.
  ///
  /// In en, this message translates to:
  /// **'This offer was changed elsewhere. Reload it and try again.'**
  String get errorOfferChanged;

  /// No description provided for @errorPhotoLimit.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 5 photos.'**
  String get errorPhotoLimit;

  /// No description provided for @offerReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get offerReload;

  /// No description provided for @offerCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel offer'**
  String get offerCancelAction;

  /// No description provided for @offerCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this offer?'**
  String get offerCancelTitle;

  /// No description provided for @offerCancelWarning.
  ///
  /// In en, this message translates to:
  /// **'Any open match proposals are cancelled. This cannot be undone.'**
  String get offerCancelWarning;

  /// No description provided for @offerCancelMatchedWarning.
  ///
  /// In en, this message translates to:
  /// **'This offer is matched. The charity is told it was cancelled, with your reason.'**
  String get offerCancelMatchedWarning;

  /// No description provided for @offerCancelled.
  ///
  /// In en, this message translates to:
  /// **'The offer is cancelled.'**
  String get offerCancelled;

  /// No description provided for @offerKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep offer'**
  String get offerKeep;

  /// No description provided for @offerEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get offerEditAction;

  /// No description provided for @offerAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get offerAddPhoto;

  /// No description provided for @offerRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get offerRemovePhoto;

  /// No description provided for @offerPhotoRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this photo?'**
  String get offerPhotoRemoveConfirm;

  /// No description provided for @offerPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos ({count}/5)'**
  String offerPhotos(String count);

  /// No description provided for @offerPhotoAdded.
  ///
  /// In en, this message translates to:
  /// **'Photo added.'**
  String get offerPhotoAdded;

  /// No description provided for @offerHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get offerHistory;

  /// No description provided for @offerStatusHistory.
  ///
  /// In en, this message translates to:
  /// **'Status changes'**
  String get offerStatusHistory;

  /// No description provided for @offerEditHistory.
  ///
  /// In en, this message translates to:
  /// **'Edits'**
  String get offerEditHistory;

  /// No description provided for @offerNoEdits.
  ///
  /// In en, this message translates to:
  /// **'No edits yet.'**
  String get offerNoEdits;

  /// No description provided for @historyChange.
  ///
  /// In en, this message translates to:
  /// **'{field}: from {old} to {next}'**
  String historyChange(String field, String old, String next);

  /// No description provided for @historyPhotoAdded.
  ///
  /// In en, this message translates to:
  /// **'Photo added'**
  String get historyPhotoAdded;

  /// No description provided for @historyPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Photo removed'**
  String get historyPhotoRemoved;

  /// No description provided for @historyEmptyValue.
  ///
  /// In en, this message translates to:
  /// **'(empty)'**
  String get historyEmptyValue;

  /// No description provided for @offerOpenProposals.
  ///
  /// In en, this message translates to:
  /// **'Open match proposals: {count}'**
  String offerOpenProposals(String count);

  /// No description provided for @offerUntil.
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String offerUntil(String date);

  /// No description provided for @offersEmpty.
  ///
  /// In en, this message translates to:
  /// **'You have no offers yet. Publish your first one.'**
  String get offersEmpty;

  /// No description provided for @offersEmptyFilter.
  ///
  /// In en, this message translates to:
  /// **'No offers with this status.'**
  String get offersEmptyFilter;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @offerExpiredNote.
  ///
  /// In en, this message translates to:
  /// **'The availability end date has passed, so this offer is expired.'**
  String get offerExpiredNote;

  /// No description provided for @homeMyOffers.
  ///
  /// In en, this message translates to:
  /// **'My offers'**
  String get homeMyOffers;

  /// No description provided for @homeNewOffer.
  ///
  /// In en, this message translates to:
  /// **'New offer'**
  String get homeNewOffer;

  /// No description provided for @offerStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get offerStatusDraft;

  /// No description provided for @offerStatusAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get offerStatusAvailable;

  /// No description provided for @offerStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get offerStatusMatched;

  /// No description provided for @offerStatusCollected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get offerStatusCollected;

  /// No description provided for @offerStatusUnderReview.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get offerStatusUnderReview;

  /// No description provided for @offerStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get offerStatusCompleted;

  /// No description provided for @offerStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get offerStatusCancelled;

  /// No description provided for @offerStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get offerStatusExpired;

  /// No description provided for @catCookedFood.
  ///
  /// In en, this message translates to:
  /// **'Cooked food'**
  String get catCookedFood;

  /// No description provided for @catPackagedFood.
  ///
  /// In en, this message translates to:
  /// **'Packaged food'**
  String get catPackagedFood;

  /// No description provided for @catFreshProduce.
  ///
  /// In en, this message translates to:
  /// **'Fresh produce'**
  String get catFreshProduce;

  /// No description provided for @catClothing.
  ///
  /// In en, this message translates to:
  /// **'Clothing'**
  String get catClothing;

  /// No description provided for @catCleaningSupplies.
  ///
  /// In en, this message translates to:
  /// **'Cleaning supplies'**
  String get catCleaningSupplies;

  /// No description provided for @catFurniture.
  ///
  /// In en, this message translates to:
  /// **'Furniture'**
  String get catFurniture;

  /// No description provided for @catSchoolSupplies.
  ///
  /// In en, this message translates to:
  /// **'School supplies'**
  String get catSchoolSupplies;

  /// No description provided for @catHygieneProducts.
  ///
  /// In en, this message translates to:
  /// **'Hygiene products'**
  String get catHygieneProducts;

  /// No description provided for @catOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get catOther;

  /// No description provided for @unitKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitKg;

  /// No description provided for @unitPieces.
  ///
  /// In en, this message translates to:
  /// **'pieces'**
  String get unitPieces;

  /// No description provided for @unitBoxes.
  ///
  /// In en, this message translates to:
  /// **'boxes'**
  String get unitBoxes;

  /// No description provided for @unitLitres.
  ///
  /// In en, this message translates to:
  /// **'litres'**
  String get unitLitres;

  /// No description provided for @fieldInPast.
  ///
  /// In en, this message translates to:
  /// **'This date or time has already passed.'**
  String get fieldInPast;

  /// No description provided for @fieldWindowEnded.
  ///
  /// In en, this message translates to:
  /// **'This window has already ended.'**
  String get fieldWindowEnded;

  /// No description provided for @fieldWindowOverlap.
  ///
  /// In en, this message translates to:
  /// **'This window overlaps another one.'**
  String get fieldWindowOverlap;

  /// No description provided for @fieldWindowOutside.
  ///
  /// In en, this message translates to:
  /// **'Choose a date inside the availability dates.'**
  String get fieldWindowOutside;

  /// No description provided for @fieldEndAfterStart.
  ///
  /// In en, this message translates to:
  /// **'Must be after the start.'**
  String get fieldEndAfterStart;

  /// No description provided for @fieldEndNotBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'Must be on or after the start date.'**
  String get fieldEndNotBeforeStart;

  /// No description provided for @fieldEndAfterExpiry.
  ///
  /// In en, this message translates to:
  /// **'Must be on or before the expiry date.'**
  String get fieldEndAfterExpiry;

  /// No description provided for @fieldQuantityRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a quantity above 0 and up to 100000.'**
  String get fieldQuantityRange;

  /// No description provided for @fieldQuantityWhole.
  ///
  /// In en, this message translates to:
  /// **'Pieces and boxes need a whole number.'**
  String get fieldQuantityWhole;

  /// No description provided for @fieldQuantityFormat.
  ///
  /// In en, this message translates to:
  /// **'Enter a number with at most 2 decimals.'**
  String get fieldQuantityFormat;

  /// No description provided for @fieldWindowsCount.
  ///
  /// In en, this message translates to:
  /// **'Add 1 to 10 collection windows.'**
  String get fieldWindowsCount;

  /// No description provided for @fieldPickupRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the pickup location on the map.'**
  String get fieldPickupRequired;

  /// No description provided for @requestsMyTitle.
  ///
  /// In en, this message translates to:
  /// **'My requests'**
  String get requestsMyTitle;

  /// No description provided for @requestNew.
  ///
  /// In en, this message translates to:
  /// **'New request'**
  String get requestNew;

  /// No description provided for @requestEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit request'**
  String get requestEditTitle;

  /// No description provided for @requestDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get requestDetailTitle;

  /// No description provided for @requestAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Request (administrator view)'**
  String get requestAdminTitle;

  /// No description provided for @requestItemNameOptional.
  ///
  /// In en, this message translates to:
  /// **'Item name (optional)'**
  String get requestItemNameOptional;

  /// No description provided for @requestUrgency.
  ///
  /// In en, this message translates to:
  /// **'Urgency'**
  String get requestUrgency;

  /// No description provided for @urgencyLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get urgencyLow;

  /// No description provided for @urgencyMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get urgencyMedium;

  /// No description provided for @urgencyHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get urgencyHigh;

  /// No description provided for @requestNeededBy.
  ///
  /// In en, this message translates to:
  /// **'Needed by'**
  String get requestNeededBy;

  /// No description provided for @requestNeededByHint.
  ///
  /// In en, this message translates to:
  /// **'Required for high urgency.'**
  String get requestNeededByHint;

  /// No description provided for @requestOpenUntil.
  ///
  /// In en, this message translates to:
  /// **'Open until'**
  String get requestOpenUntil;

  /// No description provided for @requestRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Required handling'**
  String get requestRequiredTitle;

  /// No description provided for @requestRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'An offer meets a condition only when it answered Yes.'**
  String get requestRequiredHint;

  /// No description provided for @requestLocation.
  ///
  /// In en, this message translates to:
  /// **'Delivery / collection location'**
  String get requestLocation;

  /// No description provided for @requestAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get requestAddress;

  /// No description provided for @requestPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish request'**
  String get requestPublish;

  /// No description provided for @requestCreated.
  ///
  /// In en, this message translates to:
  /// **'Your request is published.'**
  String get requestCreated;

  /// No description provided for @requestEditWarning.
  ///
  /// In en, this message translates to:
  /// **'Saving cancels any open match proposals for this request.'**
  String get requestEditWarning;

  /// No description provided for @errorRequestChanged.
  ///
  /// In en, this message translates to:
  /// **'This request was changed elsewhere. Reload it and try again.'**
  String get errorRequestChanged;

  /// No description provided for @errorRequestUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This request is no longer open.'**
  String get errorRequestUnavailable;

  /// No description provided for @requestCloseAction.
  ///
  /// In en, this message translates to:
  /// **'Close request'**
  String get requestCloseAction;

  /// No description provided for @requestCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Close this request?'**
  String get requestCloseTitle;

  /// No description provided for @requestCloseWarning.
  ///
  /// In en, this message translates to:
  /// **'Open proposals are cancelled. Confirmed donations continue, and their donors are told. A closed request cannot be reopened.'**
  String get requestCloseWarning;

  /// No description provided for @requestClosed.
  ///
  /// In en, this message translates to:
  /// **'The request is closed.'**
  String get requestClosed;

  /// No description provided for @requestRequested.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get requestRequested;

  /// No description provided for @requestMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get requestMatched;

  /// No description provided for @requestRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get requestRemaining;

  /// No description provided for @requestRemainingOf.
  ///
  /// In en, this message translates to:
  /// **'{remaining} of {total} {unit} remaining'**
  String requestRemainingOf(String remaining, String total, String unit);

  /// No description provided for @requestConfirmedMatches.
  ///
  /// In en, this message translates to:
  /// **'Confirmed matches'**
  String get requestConfirmedMatches;

  /// No description provided for @requestNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No confirmed matches yet.'**
  String get requestNoMatches;

  /// No description provided for @ledgerCounted.
  ///
  /// In en, this message translates to:
  /// **'Offer {offered} · counted {counted}'**
  String ledgerCounted(String offered, String counted);

  /// No description provided for @ledgerConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get ledgerConfirmed;

  /// No description provided for @ledgerCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get ledgerCompleted;

  /// No description provided for @ledgerReleased.
  ///
  /// In en, this message translates to:
  /// **'Released'**
  String get ledgerReleased;

  /// No description provided for @requestStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get requestStatusOpen;

  /// No description provided for @requestStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get requestStatusMatched;

  /// No description provided for @requestStatusFulfilled.
  ///
  /// In en, this message translates to:
  /// **'Fulfilled'**
  String get requestStatusFulfilled;

  /// No description provided for @requestStatusClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get requestStatusClosed;

  /// No description provided for @requestStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get requestStatusExpired;

  /// No description provided for @requestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'You have no requests yet. Publish your first one.'**
  String get requestsEmpty;

  /// No description provided for @requestsEmptyFilter.
  ///
  /// In en, this message translates to:
  /// **'No requests with this status.'**
  String get requestsEmptyFilter;

  /// No description provided for @homeMyRequests.
  ///
  /// In en, this message translates to:
  /// **'My requests'**
  String get homeMyRequests;

  /// No description provided for @homeNewRequest.
  ///
  /// In en, this message translates to:
  /// **'New request'**
  String get homeNewRequest;

  /// No description provided for @fieldLocked.
  ///
  /// In en, this message translates to:
  /// **'This can\'t change while a confirmed match exists.'**
  String get fieldLocked;

  /// No description provided for @fieldQuantityBelowMatched.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be less than the matched quantity ({matched}).'**
  String fieldQuantityBelowMatched(String matched);

  /// No description provided for @fieldOpenUntilAfterNeededBy.
  ///
  /// In en, this message translates to:
  /// **'Must be on or before the needed-by date.'**
  String get fieldOpenUntilAfterNeededBy;

  /// No description provided for @fieldWindowAfterNeededBy.
  ///
  /// In en, this message translates to:
  /// **'Choose a date on or before the needed-by date.'**
  String get fieldWindowAfterNeededBy;

  /// No description provided for @requestExpiredNote.
  ///
  /// In en, this message translates to:
  /// **'The open-until date has passed, so this request is expired.'**
  String get requestExpiredNote;

  /// No description provided for @requestLockedNote.
  ///
  /// In en, this message translates to:
  /// **'A confirmed match exists: item, category and unit can\'t change.'**
  String get requestLockedNote;

  /// No description provided for @requestUnnamed.
  ///
  /// In en, this message translates to:
  /// **'{category} (no name)'**
  String requestUnnamed(String category);

  /// No description provided for @homeDescribe.
  ///
  /// In en, this message translates to:
  /// **'Describe your donation'**
  String get homeDescribe;

  /// No description provided for @homeDrafts.
  ///
  /// In en, this message translates to:
  /// **'My drafts'**
  String get homeDrafts;

  /// No description provided for @homeAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get homeAttention;

  /// No description provided for @describeTitle.
  ///
  /// In en, this message translates to:
  /// **'Describe your donation'**
  String get describeTitle;

  /// No description provided for @describeLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get describeLabel;

  /// No description provided for @describeHint.
  ///
  /// In en, this message translates to:
  /// **'Write what you\'d like to donate, in Arabic or English. For example: 20 kg rice and 3 boxes of milk expiring 2026-12-01.'**
  String get describeHint;

  /// No description provided for @describePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Emails and phone numbers are removed before the text is read automatically. You check every draft before anything is published.'**
  String get describePrivacy;

  /// No description provided for @describeSend.
  ///
  /// In en, this message translates to:
  /// **'Read my description'**
  String get describeSend;

  /// No description provided for @describeManual.
  ///
  /// In en, this message translates to:
  /// **'Use the manual form instead'**
  String get describeManual;

  /// No description provided for @fieldDescriptionRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a description.'**
  String get fieldDescriptionRequired;

  /// No description provided for @fieldDescriptionTooLong.
  ///
  /// In en, this message translates to:
  /// **'At most 1000 characters.'**
  String get fieldDescriptionTooLong;

  /// No description provided for @extractionTitle.
  ///
  /// In en, this message translates to:
  /// **'Your description'**
  String get extractionTitle;

  /// No description provided for @extractionProcessing.
  ///
  /// In en, this message translates to:
  /// **'Reading your description…'**
  String get extractionProcessing;

  /// No description provided for @extractionProcessingNote.
  ///
  /// In en, this message translates to:
  /// **'You can close the app; we\'ll notify you when it\'s done.'**
  String get extractionProcessingNote;

  /// No description provided for @extractionDraftsFound.
  ///
  /// In en, this message translates to:
  /// **'Drafts found: {count}'**
  String extractionDraftsFound(String count);

  /// No description provided for @extractionNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items were found in your description.'**
  String get extractionNoItems;

  /// No description provided for @extractionFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t read your description.'**
  String get extractionFailed;

  /// No description provided for @failureAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The reading service is unavailable right now.'**
  String get failureAiUnavailable;

  /// No description provided for @failureAiTimeout.
  ///
  /// In en, this message translates to:
  /// **'Reading took too long.'**
  String get failureAiTimeout;

  /// No description provided for @failureAiResponseInvalid.
  ///
  /// In en, this message translates to:
  /// **'The reading service gave an unusable answer.'**
  String get failureAiResponseInvalid;

  /// No description provided for @failureSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The drafts couldn\'t be saved.'**
  String get failureSaveFailed;

  /// No description provided for @failureInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Reading was interrupted.'**
  String get failureInterrupted;

  /// No description provided for @extractionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get extractionTryAgain;

  /// No description provided for @extractionDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get extractionDiscard;

  /// No description provided for @extractionDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard this description? It will be deleted.'**
  String get extractionDiscardConfirm;

  /// No description provided for @extractionDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Description discarded.'**
  String get extractionDiscarded;

  /// No description provided for @extractionAttempt.
  ///
  /// In en, this message translates to:
  /// **'Attempt {count}'**
  String extractionAttempt(String count);

  /// No description provided for @moreItemsFound.
  ///
  /// In en, this message translates to:
  /// **'Your description had more than 10 items; only the first 10 became drafts. Add the rest with the manual form or a new description.'**
  String get moreItemsFound;

  /// No description provided for @extractionOffers.
  ///
  /// In en, this message translates to:
  /// **'Published offers'**
  String get extractionOffers;

  /// No description provided for @extractionDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get extractionDrafts;

  /// No description provided for @attentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get attentionTitle;

  /// No description provided for @attentionEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention.'**
  String get attentionEmpty;

  /// No description provided for @extractionStatusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get extractionStatusProcessing;

  /// No description provided for @extractionStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get extractionStatusFailed;

  /// No description provided for @extractionStatusNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items found'**
  String get extractionStatusNoItems;

  /// No description provided for @extractionStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get extractionStatusCompleted;

  /// No description provided for @draftsTitle.
  ///
  /// In en, this message translates to:
  /// **'My drafts'**
  String get draftsTitle;

  /// No description provided for @draftsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No drafts yet. Describe a donation to get some.'**
  String get draftsEmpty;

  /// No description provided for @draftUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled item'**
  String get draftUntitled;

  /// No description provided for @draftIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Needs details'**
  String get draftIncomplete;

  /// No description provided for @draftReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review draft'**
  String get draftReviewTitle;

  /// No description provided for @draftOriginal.
  ///
  /// In en, this message translates to:
  /// **'Your description'**
  String get draftOriginal;

  /// No description provided for @suggestedByAi.
  ///
  /// In en, this message translates to:
  /// **'Suggested by AI'**
  String get suggestedByAi;

  /// No description provided for @hintNotStated.
  ///
  /// In en, this message translates to:
  /// **'The description doesn\'t say the {field}. What is it?'**
  String hintNotStated(String field);

  /// No description provided for @hintAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'The {field} in the description isn\'t clear. What is it exactly?'**
  String hintAmbiguous(String field);

  /// No description provided for @draftSave.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get draftSave;

  /// No description provided for @draftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved.'**
  String get draftSaved;

  /// No description provided for @draftConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm and publish'**
  String get draftConfirm;

  /// No description provided for @draftConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Publish this draft as an available offer? Charities can then be matched with it.'**
  String get draftConfirmMessage;

  /// No description provided for @draftConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Offer published.'**
  String get draftConfirmed;

  /// No description provided for @draftDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete draft'**
  String get draftDelete;

  /// No description provided for @draftDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this draft?'**
  String get draftDeleteConfirm;

  /// No description provided for @draftDeleted.
  ///
  /// In en, this message translates to:
  /// **'Draft deleted.'**
  String get draftDeleted;

  /// No description provided for @homeMatches.
  ///
  /// In en, this message translates to:
  /// **'Match proposals'**
  String get homeMatches;

  /// No description provided for @homeBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse available offers'**
  String get homeBrowse;

  /// No description provided for @adminMatchingSettings.
  ///
  /// In en, this message translates to:
  /// **'Matching settings'**
  String get adminMatchingSettings;

  /// No description provided for @adminMatches.
  ///
  /// In en, this message translates to:
  /// **'All proposals and matches'**
  String get adminMatches;

  /// No description provided for @matchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Match proposals'**
  String get matchesTitle;

  /// No description provided for @inboxNeedsResponse.
  ///
  /// In en, this message translates to:
  /// **'Needs my response'**
  String get inboxNeedsResponse;

  /// No description provided for @inboxWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get inboxWaiting;

  /// No description provided for @inboxConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get inboxConfirmed;

  /// No description provided for @inboxClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get inboxClosed;

  /// No description provided for @inboxEmptyNeeds.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your response.'**
  String get inboxEmptyNeeds;

  /// No description provided for @inboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'No proposals here.'**
  String get inboxEmpty;

  /// No description provided for @matchStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Proposed'**
  String get matchStatusPending;

  /// No description provided for @matchStatusDonorAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the donor'**
  String get matchStatusDonorAccepted;

  /// No description provided for @matchStatusReceiverAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the charity'**
  String get matchStatusReceiverAccepted;

  /// No description provided for @matchStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get matchStatusConfirmed;

  /// No description provided for @matchStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get matchStatusCompleted;

  /// No description provided for @matchStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get matchStatusRejected;

  /// No description provided for @matchStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get matchStatusExpired;

  /// No description provided for @matchStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get matchStatusCancelled;

  /// No description provided for @fitPartial.
  ///
  /// In en, this message translates to:
  /// **'Covers part of the need'**
  String get fitPartial;

  /// No description provided for @fitFull.
  ///
  /// In en, this message translates to:
  /// **'Covers the whole need'**
  String get fitFull;

  /// No description provided for @fitOversized.
  ///
  /// In en, this message translates to:
  /// **'More than needed'**
  String get fitOversized;

  /// No description provided for @fitDifferentUnit.
  ///
  /// In en, this message translates to:
  /// **'Different unit — not counted'**
  String get fitDifferentUnit;

  /// No description provided for @sourceAi.
  ///
  /// In en, this message translates to:
  /// **'Item type checked automatically'**
  String get sourceAi;

  /// No description provided for @sourceCategoryOnly.
  ///
  /// In en, this message translates to:
  /// **'Same category (no item name to compare)'**
  String get sourceCategoryOnly;

  /// No description provided for @sourceFallback.
  ///
  /// In en, this message translates to:
  /// **'Same category; item type not checked'**
  String get sourceFallback;

  /// No description provided for @cancelOfferEdited.
  ///
  /// In en, this message translates to:
  /// **'The offer was edited'**
  String get cancelOfferEdited;

  /// No description provided for @cancelOfferCancelled.
  ///
  /// In en, this message translates to:
  /// **'The offer was cancelled'**
  String get cancelOfferCancelled;

  /// No description provided for @cancelOfferExpired.
  ///
  /// In en, this message translates to:
  /// **'The offer expired'**
  String get cancelOfferExpired;

  /// No description provided for @cancelRequestEdited.
  ///
  /// In en, this message translates to:
  /// **'The request was edited'**
  String get cancelRequestEdited;

  /// No description provided for @cancelRequestClosed.
  ///
  /// In en, this message translates to:
  /// **'The request was closed'**
  String get cancelRequestClosed;

  /// No description provided for @cancelRequestExpired.
  ///
  /// In en, this message translates to:
  /// **'The request expired'**
  String get cancelRequestExpired;

  /// No description provided for @cancelAccountRestricted.
  ///
  /// In en, this message translates to:
  /// **'An organization is no longer available'**
  String get cancelAccountRestricted;

  /// No description provided for @cancelCompetingOfferMatched.
  ///
  /// In en, this message translates to:
  /// **'The offer was matched with another request'**
  String get cancelCompetingOfferMatched;

  /// No description provided for @cancelRequestFullyCovered.
  ///
  /// In en, this message translates to:
  /// **'The request is fully covered'**
  String get cancelRequestFullyCovered;

  /// No description provided for @cancelCollectionWindowEnded.
  ///
  /// In en, this message translates to:
  /// **'The collection times ended'**
  String get cancelCollectionWindowEnded;

  /// No description provided for @cancelByDonor.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by the donor'**
  String get cancelByDonor;

  /// No description provided for @cancelByAdmin.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by an administrator'**
  String get cancelByAdmin;

  /// No description provided for @timeLeftHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min left'**
  String timeLeftHours(String hours, String minutes);

  /// No description provided for @timeLeftMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String timeLeftMinutes(String minutes);

  /// No description provided for @timeLeftUnderMinute.
  ///
  /// In en, this message translates to:
  /// **'Less than a minute left'**
  String get timeLeftUnderMinute;

  /// No description provided for @closesByWindows.
  ///
  /// In en, this message translates to:
  /// **'Closes when the collection times end'**
  String get closesByWindows;

  /// No description provided for @closesByExpiry.
  ///
  /// In en, this message translates to:
  /// **'Closes when the response time ends'**
  String get closesByExpiry;

  /// No description provided for @distanceKm.
  ///
  /// In en, this message translates to:
  /// **'About {km} km'**
  String distanceKm(String km);

  /// No description provided for @distanceUnder1.
  ///
  /// In en, this message translates to:
  /// **'Less than 1 km'**
  String get distanceUnder1;

  /// No description provided for @matchScore.
  ///
  /// In en, this message translates to:
  /// **'Score {score}'**
  String matchScore(String score);

  /// No description provided for @scoreTitle.
  ///
  /// In en, this message translates to:
  /// **'How the score was calculated'**
  String get scoreTitle;

  /// No description provided for @compSuitability.
  ///
  /// In en, this message translates to:
  /// **'Item type'**
  String get compSuitability;

  /// No description provided for @compQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get compQuantity;

  /// No description provided for @compLocation.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get compLocation;

  /// No description provided for @compAvailability.
  ///
  /// In en, this message translates to:
  /// **'Collection times'**
  String get compAvailability;

  /// No description provided for @compUrgency.
  ///
  /// In en, this message translates to:
  /// **'Urgency'**
  String get compUrgency;

  /// No description provided for @colValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get colValue;

  /// No description provided for @colWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get colWeight;

  /// No description provided for @colPoints.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get colPoints;

  /// No description provided for @scoreTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get scoreTotal;

  /// No description provided for @explanationTitle.
  ///
  /// In en, this message translates to:
  /// **'Why this match'**
  String get explanationTitle;

  /// No description provided for @explainTemplate.
  ///
  /// In en, this message translates to:
  /// **'{score} out of 100. {fit}. Strongest factor: {best}. Weakest factor: {worst}.'**
  String explainTemplate(String score, String fit, String best, String worst);

  /// No description provided for @currentFitTitle.
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get currentFitTitle;

  /// No description provided for @currentFitText.
  ///
  /// In en, this message translates to:
  /// **'Still needed: {remaining} {unit} · would count: {count} {unit}'**
  String currentFitText(String remaining, String count, String unit);

  /// No description provided for @matchOfferSection.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get matchOfferSection;

  /// No description provided for @matchRequestSection.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get matchRequestSection;

  /// No description provided for @matchCounterparty.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get matchCounterparty;

  /// No description provided for @matchLocationSection.
  ///
  /// In en, this message translates to:
  /// **'Address and location'**
  String get matchLocationSection;

  /// No description provided for @matchHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get matchHistory;

  /// No description provided for @matchPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'The address, location and contacts are shown once both organizations accept.'**
  String get matchPrivacyNote;

  /// No description provided for @matchAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get matchAccept;

  /// No description provided for @matchReject.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get matchReject;

  /// No description provided for @acceptConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Accept this match? An acceptance can\'t be withdrawn.'**
  String get acceptConfirmMessage;

  /// No description provided for @acceptedWaiting.
  ///
  /// In en, this message translates to:
  /// **'Accepted. Waiting for the other organization.'**
  String get acceptedWaiting;

  /// No description provided for @matchConfirmedToast.
  ///
  /// In en, this message translates to:
  /// **'Match confirmed.'**
  String get matchConfirmedToast;

  /// No description provided for @rejectMessage.
  ///
  /// In en, this message translates to:
  /// **'Decline this match? It won\'t be proposed again.'**
  String get rejectMessage;

  /// No description provided for @rejectReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get rejectReasonLabel;

  /// No description provided for @rejectedToast.
  ///
  /// In en, this message translates to:
  /// **'Match declined.'**
  String get rejectedToast;

  /// No description provided for @reasonShown.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonShown(String reason);

  /// No description provided for @countedLabel.
  ///
  /// In en, this message translates to:
  /// **'Counted: {qty} {unit}'**
  String countedLabel(String qty, String unit);

  /// No description provided for @waitingOther.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other organization'**
  String get waitingOther;

  /// No description provided for @rankedTitleOffer.
  ///
  /// In en, this message translates to:
  /// **'Proposals for this offer'**
  String get rankedTitleOffer;

  /// No description provided for @rankedTitleRequest.
  ///
  /// In en, this message translates to:
  /// **'Proposals for this request'**
  String get rankedTitleRequest;

  /// No description provided for @rankedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No proposals yet.'**
  String get rankedEmpty;

  /// No description provided for @seeProposals.
  ///
  /// In en, this message translates to:
  /// **'See proposals'**
  String get seeProposals;

  /// No description provided for @browseTitle.
  ///
  /// In en, this message translates to:
  /// **'Available offers'**
  String get browseTitle;

  /// No description provided for @browseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No available offers right now.'**
  String get browseEmpty;

  /// No description provided for @browseHasProposal.
  ///
  /// In en, this message translates to:
  /// **'You have a proposal for this offer'**
  String get browseHasProposal;

  /// No description provided for @browseOpenProposal.
  ///
  /// In en, this message translates to:
  /// **'Open my proposal'**
  String get browseOpenProposal;

  /// No description provided for @noRatingsYet.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet'**
  String get noRatingsYet;

  /// No description provided for @browseInfo.
  ///
  /// In en, this message translates to:
  /// **'Offers can\'t be requested directly: the system proposes matches with your requests.'**
  String get browseInfo;

  /// No description provided for @browseFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get browseFeatured;

  /// No description provided for @tagVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get tagVerified;

  /// No description provided for @settingsWeights.
  ///
  /// In en, this message translates to:
  /// **'Weights (total 100)'**
  String get settingsWeights;

  /// No description provided for @settingsWeightsTotal.
  ///
  /// In en, this message translates to:
  /// **'Total: {total}'**
  String settingsWeightsTotal(String total);

  /// No description provided for @settingsNear.
  ///
  /// In en, this message translates to:
  /// **'Near distance (km)'**
  String get settingsNear;

  /// No description provided for @settingsMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum distance (km)'**
  String get settingsMax;

  /// No description provided for @settingsOverlap.
  ///
  /// In en, this message translates to:
  /// **'Minimum handoff overlap (minutes)'**
  String get settingsOverlap;

  /// No description provided for @settingsMinScore.
  ///
  /// In en, this message translates to:
  /// **'Minimum match score'**
  String get settingsMinScore;

  /// No description provided for @settingsResponse.
  ///
  /// In en, this message translates to:
  /// **'Response window (hours)'**
  String get settingsResponse;

  /// No description provided for @settingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get settingsSave;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved.'**
  String get settingsSaved;

  /// No description provided for @settingsHistory.
  ///
  /// In en, this message translates to:
  /// **'Change history'**
  String get settingsHistory;

  /// No description provided for @settingsHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No changes yet.'**
  String get settingsHistoryEmpty;

  /// No description provided for @settingsNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to matching runs that start afterwards and to new proposals only.'**
  String get settingsNote;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingChangeLine.
  ///
  /// In en, this message translates to:
  /// **'{field}: {from} → {to}'**
  String settingChangeLine(String field, String from, String to);

  /// No description provided for @fieldWeightsTotal.
  ///
  /// In en, this message translates to:
  /// **'The weights must total 100.'**
  String get fieldWeightsTotal;

  /// No description provided for @fieldDistanceOrder.
  ///
  /// In en, this message translates to:
  /// **'The near distance must be less than the maximum.'**
  String get fieldDistanceOrder;

  /// No description provided for @fieldWholeNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number.'**
  String get fieldWholeNumber;

  /// No description provided for @adminMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'All proposals and matches'**
  String get adminMatchesTitle;

  /// No description provided for @adminMatchesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No proposals or matches.'**
  String get adminMatchesEmpty;

  /// No description provided for @adminAiReason.
  ///
  /// In en, this message translates to:
  /// **'AI reason'**
  String get adminAiReason;

  /// No description provided for @adminSource.
  ///
  /// In en, this message translates to:
  /// **'Item-type check'**
  String get adminSource;

  /// No description provided for @adminExplanationAi.
  ///
  /// In en, this message translates to:
  /// **'Explanation written automatically'**
  String get adminExplanationAi;

  /// No description provided for @adminExplanationTemplate.
  ///
  /// In en, this message translates to:
  /// **'Explanation from the template'**
  String get adminExplanationTemplate;

  /// No description provided for @adminMinScore.
  ///
  /// In en, this message translates to:
  /// **'Minimum score used: {score}'**
  String adminMinScore(String score);

  /// No description provided for @adminDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance: {km} km'**
  String adminDistance(String km);

  /// No description provided for @adminBestOverlap.
  ///
  /// In en, this message translates to:
  /// **'Best overlap: {value}'**
  String adminBestOverlap(String value);

  /// No description provided for @adminDonor.
  ///
  /// In en, this message translates to:
  /// **'Donor'**
  String get adminDonor;

  /// No description provided for @adminReceiver.
  ///
  /// In en, this message translates to:
  /// **'Charity'**
  String get adminReceiver;

  /// No description provided for @adminPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup address'**
  String get adminPickup;

  /// No description provided for @adminRequestAddress.
  ///
  /// In en, this message translates to:
  /// **'Charity address'**
  String get adminRequestAddress;

  /// No description provided for @adminReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Administrators can read proposals but can\'t accept, decline or cancel them.'**
  String get adminReadOnly;

  /// No description provided for @errorAlreadyResponded.
  ///
  /// In en, this message translates to:
  /// **'You\'ve already responded to this.'**
  String get errorAlreadyResponded;

  /// No description provided for @errorCounterpartyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The other organization is no longer available.'**
  String get errorCounterpartyUnavailable;

  /// No description provided for @errorOfferUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The offer is no longer available.'**
  String get errorOfferUnavailable;

  /// No description provided for @errorSettingsChanged.
  ///
  /// In en, this message translates to:
  /// **'The settings were changed by someone else. Reload and try again.'**
  String get errorSettingsChanged;

  /// No description provided for @homeDonations.
  ///
  /// In en, this message translates to:
  /// **'My active donations'**
  String get homeDonations;

  /// No description provided for @donationsTitle.
  ///
  /// In en, this message translates to:
  /// **'My donations'**
  String get donationsTitle;

  /// No description provided for @donationViewActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get donationViewActive;

  /// No description provided for @donationViewCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get donationViewCompleted;

  /// No description provided for @donationViewCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get donationViewCancelled;

  /// No description provided for @donationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No donations here.'**
  String get donationsEmpty;

  /// No description provided for @donationTitle.
  ///
  /// In en, this message translates to:
  /// **'Donation'**
  String get donationTitle;

  /// No description provided for @openDonation.
  ///
  /// In en, this message translates to:
  /// **'Open the donation page'**
  String get openDonation;

  /// No description provided for @donationWith.
  ///
  /// In en, this message translates to:
  /// **'With {name}'**
  String donationWith(String name);

  /// No description provided for @donationLocations.
  ///
  /// In en, this message translates to:
  /// **'Addresses'**
  String get donationLocations;

  /// No description provided for @pickupLocation.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get pickupLocation;

  /// No description provided for @charityLocation.
  ///
  /// In en, this message translates to:
  /// **'Charity'**
  String get charityLocation;

  /// No description provided for @arrangementTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection arrangement'**
  String get arrangementTitle;

  /// No description provided for @arrangementNone.
  ///
  /// In en, this message translates to:
  /// **'No arrangement yet. Either side can propose one.'**
  String get arrangementNone;

  /// No description provided for @arrangementProposedByMe.
  ///
  /// In en, this message translates to:
  /// **'You proposed — waiting for the other side.'**
  String get arrangementProposedByMe;

  /// No description provided for @arrangementProposedByOther.
  ///
  /// In en, this message translates to:
  /// **'The other side proposed:'**
  String get arrangementProposedByOther;

  /// No description provided for @arrangementAgreed.
  ///
  /// In en, this message translates to:
  /// **'Agreed'**
  String get arrangementAgreed;

  /// No description provided for @arrangementRejected.
  ///
  /// In en, this message translates to:
  /// **'The last proposal was rejected.'**
  String get arrangementRejected;

  /// No description provided for @arrangementLastAgreed.
  ///
  /// In en, this message translates to:
  /// **'Last agreed (still in force until a new one is agreed):'**
  String get arrangementLastAgreed;

  /// No description provided for @methodDonorDelivers.
  ///
  /// In en, this message translates to:
  /// **'Donor delivers'**
  String get methodDonorDelivers;

  /// No description provided for @methodCharityCollects.
  ///
  /// In en, this message translates to:
  /// **'Charity collects'**
  String get methodCharityCollects;

  /// No description provided for @methodOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get methodOther;

  /// No description provided for @arrangementMethod.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get arrangementMethod;

  /// No description provided for @arrangementDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get arrangementDate;

  /// No description provided for @arrangementTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get arrangementTime;

  /// No description provided for @arrangementLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get arrangementLocation;

  /// No description provided for @arrangementNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (vehicle, access)'**
  String get arrangementNotes;

  /// No description provided for @arrangementPropose.
  ///
  /// In en, this message translates to:
  /// **'Propose'**
  String get arrangementPropose;

  /// No description provided for @arrangementCounter.
  ///
  /// In en, this message translates to:
  /// **'Propose something else'**
  String get arrangementCounter;

  /// No description provided for @arrangementChange.
  ///
  /// In en, this message translates to:
  /// **'Change the arrangement'**
  String get arrangementChange;

  /// No description provided for @arrangementAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get arrangementAccept;

  /// No description provided for @arrangementReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get arrangementReject;

  /// No description provided for @arrangementSent.
  ///
  /// In en, this message translates to:
  /// **'Proposal sent.'**
  String get arrangementSent;

  /// No description provided for @arrangementAcceptedToast.
  ///
  /// In en, this message translates to:
  /// **'Arrangement agreed.'**
  String get arrangementAcceptedToast;

  /// No description provided for @arrangementRejectedToast.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected.'**
  String get arrangementRejectedToast;

  /// No description provided for @arrangementRejectReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get arrangementRejectReason;

  /// No description provided for @arrangementChangeNote.
  ///
  /// In en, this message translates to:
  /// **'Changing it sends it back for the other side to accept.'**
  String get arrangementChangeNote;

  /// No description provided for @fieldExpiredFood.
  ///
  /// In en, this message translates to:
  /// **'For food, the date can\'t be after the expiry date.'**
  String get fieldExpiredFood;

  /// No description provided for @contactsTitle.
  ///
  /// In en, this message translates to:
  /// **'Handoff contacts'**
  String get contactsTitle;

  /// No description provided for @myContact.
  ///
  /// In en, this message translates to:
  /// **'My contact'**
  String get myContact;

  /// No description provided for @otherContact.
  ///
  /// In en, this message translates to:
  /// **'Their contact'**
  String get otherContact;

  /// No description provided for @contactNone.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get contactNone;

  /// No description provided for @contactName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get contactName;

  /// No description provided for @contactPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get contactPhone;

  /// No description provided for @contactEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit my contact'**
  String get contactEdit;

  /// No description provided for @contactSave.
  ///
  /// In en, this message translates to:
  /// **'Save contact'**
  String get contactSave;

  /// No description provided for @contactSaved.
  ///
  /// In en, this message translates to:
  /// **'Contact saved.'**
  String get contactSaved;

  /// No description provided for @contactHint.
  ///
  /// In en, this message translates to:
  /// **'Who will hand over or receive — a driver can be entered here.'**
  String get contactHint;

  /// No description provided for @reportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblem;

  /// No description provided for @reportType.
  ///
  /// In en, this message translates to:
  /// **'Problem'**
  String get reportType;

  /// No description provided for @problemNoShow.
  ///
  /// In en, this message translates to:
  /// **'No-show'**
  String get problemNoShow;

  /// No description provided for @problemItemMismatch.
  ///
  /// In en, this message translates to:
  /// **'Item mismatch'**
  String get problemItemMismatch;

  /// No description provided for @problemQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality issue'**
  String get problemQuality;

  /// No description provided for @problemConduct.
  ///
  /// In en, this message translates to:
  /// **'Conduct'**
  String get problemConduct;

  /// No description provided for @problemOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get problemOther;

  /// No description provided for @reportDescription.
  ///
  /// In en, this message translates to:
  /// **'What happened? (10–1000 characters)'**
  String get reportDescription;

  /// No description provided for @reportSend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get reportSend;

  /// No description provided for @reportReceived.
  ///
  /// In en, this message translates to:
  /// **'Report received. An administrator will look into it.'**
  String get reportReceived;

  /// No description provided for @reportOpen.
  ///
  /// In en, this message translates to:
  /// **'Your report is open.'**
  String get reportOpen;

  /// No description provided for @conversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get conversationTitle;

  /// No description provided for @conversationEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get conversationEmpty;

  /// No description provided for @conversationClosed.
  ///
  /// In en, this message translates to:
  /// **'This conversation is read-only now.'**
  String get conversationClosed;

  /// No description provided for @conversationNoAccess.
  ///
  /// In en, this message translates to:
  /// **'Administrators can read this conversation only with an open report or while Under Review.'**
  String get conversationNoAccess;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get messageHint;

  /// No description provided for @messageSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get messageSend;

  /// No description provided for @administrator.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get administrator;

  /// No description provided for @donationTimeline.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get donationTimeline;

  /// No description provided for @errorArrangementChanged.
  ///
  /// In en, this message translates to:
  /// **'The arrangement changed meanwhile. Reload and try again.'**
  String get errorArrangementChanged;

  /// No description provided for @errorHandoffContactRequired.
  ///
  /// In en, this message translates to:
  /// **'Add your handoff contact before accepting.'**
  String get errorHandoffContactRequired;

  /// No description provided for @errorAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'You already have an open report here.'**
  String get errorAlreadyExists;

  /// No description provided for @handoffTitle.
  ///
  /// In en, this message translates to:
  /// **'Handoff confirmation'**
  String get handoffTitle;

  /// No description provided for @handoffWaitAgreed.
  ///
  /// In en, this message translates to:
  /// **'You can confirm once the arrangement is agreed.'**
  String get handoffWaitAgreed;

  /// No description provided for @handoffHandedOver.
  ///
  /// In en, this message translates to:
  /// **'Handed over'**
  String get handoffHandedOver;

  /// No description provided for @handoffReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get handoffReceived;

  /// No description provided for @handoffDidNotHappen.
  ///
  /// In en, this message translates to:
  /// **'Did not happen'**
  String get handoffDidNotHappen;

  /// No description provided for @handoffMine.
  ///
  /// In en, this message translates to:
  /// **'My answer: {answer}'**
  String handoffMine(String answer);

  /// No description provided for @handoffTheirs.
  ///
  /// In en, this message translates to:
  /// **'Their answer: {answer}'**
  String handoffTheirs(String answer);

  /// No description provided for @handoffTheirsNone.
  ///
  /// In en, this message translates to:
  /// **'They haven\'t confirmed yet.'**
  String get handoffTheirsNone;

  /// No description provided for @handoffReceivedQty.
  ///
  /// In en, this message translates to:
  /// **'Received {qty} {unit}'**
  String handoffReceivedQty(String qty, String unit);

  /// No description provided for @handoffReceivedLabel.
  ///
  /// In en, this message translates to:
  /// **'Received quantity ({unit})'**
  String handoffReceivedLabel(String unit);

  /// No description provided for @handoffNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (required if the quantity differs)'**
  String get handoffNoteLabel;

  /// No description provided for @handoffReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'What happened? (required)'**
  String get handoffReasonLabel;

  /// No description provided for @handoffConfirmHandedOver.
  ///
  /// In en, this message translates to:
  /// **'Confirm that you handed over the donation? This can\'t be changed.'**
  String get handoffConfirmHandedOver;

  /// No description provided for @handoffDone.
  ///
  /// In en, this message translates to:
  /// **'Thank you — your answer is saved.'**
  String get handoffDone;

  /// No description provided for @fieldNoteRequiredDiffers.
  ///
  /// In en, this message translates to:
  /// **'Add a note: the quantity differs from the offer.'**
  String get fieldNoteRequiredDiffers;

  /// No description provided for @fieldReceivedRange.
  ///
  /// In en, this message translates to:
  /// **'More than 0 and at most the offered quantity.'**
  String get fieldReceivedRange;

  /// No description provided for @outcomeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get outcomeCompleted;

  /// No description provided for @outcomeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed collection'**
  String get outcomeFailed;

  /// No description provided for @outcomeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get outcomeCancelled;

  /// No description provided for @outcomeLine.
  ///
  /// In en, this message translates to:
  /// **'Outcome: {outcome}'**
  String outcomeLine(String outcome);

  /// No description provided for @underReviewBanner.
  ///
  /// In en, this message translates to:
  /// **'Under review by an administrator'**
  String get underReviewBanner;

  /// No description provided for @underReviewSince.
  ///
  /// In en, this message translates to:
  /// **'Since {date} · {hours} h'**
  String underReviewSince(String date, String hours);

  /// No description provided for @underReviewDeadline.
  ///
  /// In en, this message translates to:
  /// **'Review deadline: {date}'**
  String underReviewDeadline(String date);

  /// No description provided for @routeConfirmationTimeout.
  ///
  /// In en, this message translates to:
  /// **'A confirmation is missing'**
  String get routeConfirmationTimeout;

  /// No description provided for @routeDidNotHappen.
  ///
  /// In en, this message translates to:
  /// **'Reported as not happened'**
  String get routeDidNotHappen;

  /// No description provided for @routeConflict.
  ///
  /// In en, this message translates to:
  /// **'The answers conflict'**
  String get routeConflict;

  /// No description provided for @routeNoConfirmation.
  ///
  /// In en, this message translates to:
  /// **'No confirmation after the agreed time'**
  String get routeNoConfirmation;

  /// No description provided for @routeNoArrangement.
  ///
  /// In en, this message translates to:
  /// **'No arrangement was agreed'**
  String get routeNoArrangement;

  /// No description provided for @routeAdminReport.
  ///
  /// In en, this message translates to:
  /// **'Opened from a problem report'**
  String get routeAdminReport;

  /// No description provided for @underReviewNote.
  ///
  /// In en, this message translates to:
  /// **'Only messages and the missing confirmation are possible now.'**
  String get underReviewNote;

  /// No description provided for @adminActions.
  ///
  /// In en, this message translates to:
  /// **'Administrator actions'**
  String get adminActions;

  /// No description provided for @adminMoveUnderReview.
  ///
  /// In en, this message translates to:
  /// **'Move to Under Review'**
  String get adminMoveUnderReview;

  /// No description provided for @adminExtend.
  ///
  /// In en, this message translates to:
  /// **'Extend 48 h'**
  String get adminExtend;

  /// No description provided for @adminComplete.
  ///
  /// In en, this message translates to:
  /// **'Mark completed'**
  String get adminComplete;

  /// No description provided for @adminCancel.
  ///
  /// In en, this message translates to:
  /// **'Mark cancelled (failed collection)'**
  String get adminCancel;

  /// No description provided for @adminReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (required)'**
  String get adminReasonLabel;

  /// No description provided for @adminActionDone.
  ///
  /// In en, this message translates to:
  /// **'Done.'**
  String get adminActionDone;

  /// No description provided for @underReviewListTitle.
  ///
  /// In en, this message translates to:
  /// **'Under Review'**
  String get underReviewListTitle;

  /// No description provided for @underReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing is under review.'**
  String get underReviewEmpty;

  /// No description provided for @underReviewAge.
  ///
  /// In en, this message translates to:
  /// **'{hours} h under review'**
  String underReviewAge(String hours);

  /// No description provided for @errorNoOpenReport.
  ///
  /// In en, this message translates to:
  /// **'There is no open problem report on this donation.'**
  String get errorNoOpenReport;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Donation history'**
  String get historyTitle;

  /// No description provided for @historyAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get historyAllCategories;

  /// No description provided for @historyFrom.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String historyFrom(String date);

  /// No description provided for @historyTo.
  ///
  /// In en, this message translates to:
  /// **'To {date}'**
  String historyTo(String date);

  /// No description provided for @historyAnyFrom.
  ///
  /// In en, this message translates to:
  /// **'From date'**
  String get historyAnyFrom;

  /// No description provided for @historyAnyTo.
  ///
  /// In en, this message translates to:
  /// **'To date'**
  String get historyAnyTo;

  /// No description provided for @historyClearDates.
  ///
  /// In en, this message translates to:
  /// **'Clear dates'**
  String get historyClearDates;

  /// No description provided for @historyNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get historyNewest;

  /// No description provided for @historyOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get historyOldest;

  /// No description provided for @historyEmptyFiltered.
  ///
  /// In en, this message translates to:
  /// **'No donations match these filters.'**
  String get historyEmptyFiltered;

  /// No description provided for @historyConfirmedOn.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {date}'**
  String historyConfirmedOn(String date);

  /// No description provided for @timelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timelineTitle;

  /// No description provided for @timelineOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the timeline'**
  String get timelineOpen;

  /// No description provided for @timelineEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet.'**
  String get timelineEmpty;

  /// No description provided for @timelineSourceMatch.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get timelineSourceMatch;

  /// No description provided for @timelineSourceOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get timelineSourceOffer;

  /// No description provided for @timelineSourceArrangement.
  ///
  /// In en, this message translates to:
  /// **'Arrangement'**
  String get timelineSourceArrangement;

  /// No description provided for @timelineSourceConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Confirmation'**
  String get timelineSourceConfirmation;

  /// No description provided for @timelineSourceOutcome.
  ///
  /// In en, this message translates to:
  /// **'Outcome'**
  String get timelineSourceOutcome;

  /// No description provided for @homeImpact.
  ///
  /// In en, this message translates to:
  /// **'My impact'**
  String get homeImpact;

  /// No description provided for @impactTitle.
  ///
  /// In en, this message translates to:
  /// **'My impact'**
  String get impactTitle;

  /// No description provided for @overviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Platform overview'**
  String get overviewTitle;

  /// No description provided for @factorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Impact factors'**
  String get factorsTitle;

  /// No description provided for @impactPeriod.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String impactPeriod(String from, String to);

  /// No description provided for @impactLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get impactLastMonth;

  /// No description provided for @impactThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get impactThisMonth;

  /// No description provided for @impactPickPeriod.
  ///
  /// In en, this message translates to:
  /// **'Choose dates'**
  String get impactPickPeriod;

  /// No description provided for @impactConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get impactConfirmed;

  /// No description provided for @impactCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get impactCompleted;

  /// No description provided for @impactCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get impactCancelled;

  /// No description provided for @impactVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified totals'**
  String get impactVerified;

  /// No description provided for @impactVerifiedNote.
  ///
  /// In en, this message translates to:
  /// **'From completed donations: the quantity the charity received.'**
  String get impactVerifiedNote;

  /// No description provided for @impactEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimates'**
  String get impactEstimated;

  /// No description provided for @impactNoEstimates.
  ///
  /// In en, this message translates to:
  /// **'No estimates: the needed factors aren\'t set.'**
  String get impactNoEstimates;

  /// No description provided for @impactNothing.
  ///
  /// In en, this message translates to:
  /// **'No completed donations in this period.'**
  String get impactNothing;

  /// No description provided for @labelVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get labelVerified;

  /// No description provided for @labelEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get labelEstimated;

  /// No description provided for @metricMeals.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get metricMeals;

  /// No description provided for @metricWaste.
  ///
  /// In en, this message translates to:
  /// **'Food waste avoided'**
  String get metricWaste;

  /// No description provided for @metricCo2.
  ///
  /// In en, this message translates to:
  /// **'CO₂ avoided'**
  String get metricCo2;

  /// No description provided for @metricEstimatedKg.
  ///
  /// In en, this message translates to:
  /// **'Estimated weight'**
  String get metricEstimatedKg;

  /// No description provided for @impactFormula.
  ///
  /// In en, this message translates to:
  /// **'Formula: {formula}'**
  String impactFormula(String formula);

  /// No description provided for @impactFactorLine.
  ///
  /// In en, this message translates to:
  /// **'{kind} = {value} {unit} · {source} · from {date}'**
  String impactFactorLine(
    String kind,
    String value,
    String unit,
    String source,
    String date,
  );

  /// No description provided for @formulaMeals.
  ///
  /// In en, this message translates to:
  /// **'food kg ÷ kg per meal'**
  String get formulaMeals;

  /// No description provided for @formulaWaste.
  ///
  /// In en, this message translates to:
  /// **'food kg × waste factor for the category'**
  String get formulaWaste;

  /// No description provided for @formulaCo2.
  ///
  /// In en, this message translates to:
  /// **'food kg × CO₂ factor for the category'**
  String get formulaCo2;

  /// No description provided for @formulaEstimatedKg.
  ///
  /// In en, this message translates to:
  /// **'pieces or boxes × average kg for the category'**
  String get formulaEstimatedKg;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportPdf;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @exportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the report…'**
  String get exportPreparing;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'The report couldn\'t be generated. Try again.'**
  String get exportFailed;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'My reports'**
  String get reportsTitle;

  /// No description provided for @reportsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reports yet.'**
  String get reportsEmpty;

  /// No description provided for @reportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get reportShare;

  /// No description provided for @overviewAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts by type and status'**
  String get overviewAccounts;

  /// No description provided for @overviewAvailableOffers.
  ///
  /// In en, this message translates to:
  /// **'Available offers'**
  String get overviewAvailableOffers;

  /// No description provided for @overviewActiveRequests.
  ///
  /// In en, this message translates to:
  /// **'Active requests'**
  String get overviewActiveRequests;

  /// No description provided for @overviewCompletionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get overviewCompletionRate;

  /// No description provided for @overviewNoRate.
  ///
  /// In en, this message translates to:
  /// **'No donations confirmed in this period'**
  String get overviewNoRate;

  /// No description provided for @factorAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a factor version'**
  String get factorAdd;

  /// No description provided for @factorKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get factorKind;

  /// No description provided for @factorName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get factorName;

  /// No description provided for @factorValue.
  ///
  /// In en, this message translates to:
  /// **'Value (> 0)'**
  String get factorValue;

  /// No description provided for @factorUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get factorUnit;

  /// No description provided for @factorSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get factorSource;

  /// No description provided for @factorEffective.
  ///
  /// In en, this message translates to:
  /// **'Effective from {date}'**
  String factorEffective(String date);

  /// No description provided for @factorSaved.
  ///
  /// In en, this message translates to:
  /// **'Factor saved.'**
  String get factorSaved;

  /// No description provided for @factorsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No factors.'**
  String get factorsEmpty;

  /// No description provided for @factorKindMeal.
  ///
  /// In en, this message translates to:
  /// **'Kilograms per meal'**
  String get factorKindMeal;

  /// No description provided for @factorKindWaste.
  ///
  /// In en, this message translates to:
  /// **'Waste avoided per kg'**
  String get factorKindWaste;

  /// No description provided for @factorKindCo2.
  ///
  /// In en, this message translates to:
  /// **'CO₂ avoided per kg'**
  String get factorKindCo2;

  /// No description provided for @factorKindPiece.
  ///
  /// In en, this message translates to:
  /// **'Average kg per piece'**
  String get factorKindPiece;

  /// No description provided for @factorKindBox.
  ///
  /// In en, this message translates to:
  /// **'Average kg per box'**
  String get factorKindBox;

  /// No description provided for @reviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get reviewAction;

  /// No description provided for @reviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review the donation'**
  String get reviewTitle;

  /// No description provided for @reviewOf.
  ///
  /// In en, this message translates to:
  /// **'Your review of {name}'**
  String reviewOf(String name);

  /// No description provided for @reviewFinal.
  ///
  /// In en, this message translates to:
  /// **'A review can\'t be edited or deleted after you send it.'**
  String get reviewFinal;

  /// No description provided for @ratingOverall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get ratingOverall;

  /// No description provided for @ratingQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get ratingQuality;

  /// No description provided for @ratingCondition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get ratingCondition;

  /// No description provided for @ratingFreshness.
  ///
  /// In en, this message translates to:
  /// **'Freshness'**
  String get ratingFreshness;

  /// No description provided for @ratingCommunication.
  ///
  /// In en, this message translates to:
  /// **'Communication'**
  String get ratingCommunication;

  /// No description provided for @ratingCoordination.
  ///
  /// In en, this message translates to:
  /// **'Coordination'**
  String get ratingCoordination;

  /// No description provided for @ratingPunctuality.
  ///
  /// In en, this message translates to:
  /// **'Punctuality'**
  String get ratingPunctuality;

  /// No description provided for @ratingValue.
  ///
  /// In en, this message translates to:
  /// **'{value} of 5'**
  String ratingValue(String value);

  /// No description provided for @ratingRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a rating from 1 to 5.'**
  String get ratingRequired;

  /// No description provided for @quantityMatchedQuestion.
  ///
  /// In en, this message translates to:
  /// **'Did the received quantity match the agreed quantity?'**
  String get quantityMatchedQuestion;

  /// No description provided for @quantityMatchedPrefill.
  ///
  /// In en, this message translates to:
  /// **'Filled in from the quantity you confirmed: {received} of {offered}.'**
  String quantityMatchedPrefill(String received, String offered);

  /// No description provided for @quantityMatchedYes.
  ///
  /// In en, this message translates to:
  /// **'Quantity matched'**
  String get quantityMatchedYes;

  /// No description provided for @quantityMatchedNo.
  ///
  /// In en, this message translates to:
  /// **'Quantity didn\'t match'**
  String get quantityMatchedNo;

  /// No description provided for @reviewComment.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get reviewComment;

  /// No description provided for @reviewSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send review'**
  String get reviewSubmit;

  /// No description provided for @reviewSent.
  ///
  /// In en, this message translates to:
  /// **'Thank you. Your review is published.'**
  String get reviewSent;

  /// No description provided for @reviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviewsTitle;

  /// No description provided for @noReviews.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet.'**
  String get noReviews;

  /// No description provided for @reviewReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reviewReport;

  /// No description provided for @reviewReportReason.
  ///
  /// In en, this message translates to:
  /// **'Why are you reporting this review?'**
  String get reviewReportReason;

  /// No description provided for @reviewReported.
  ///
  /// In en, this message translates to:
  /// **'Thank you. An administrator will look at it.'**
  String get reviewReported;

  /// No description provided for @reviewRemovedLabel.
  ///
  /// In en, this message translates to:
  /// **'Removed by an administrator'**
  String get reviewRemovedLabel;

  /// No description provided for @reviewReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reported reviews'**
  String get reviewReportsTitle;

  /// No description provided for @noReviewReports.
  ///
  /// In en, this message translates to:
  /// **'No reported reviews.'**
  String get noReviewReports;

  /// No description provided for @reportStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get reportStatusOpen;

  /// No description provided for @reportStatusInvestigation.
  ///
  /// In en, this message translates to:
  /// **'Under investigation'**
  String get reportStatusInvestigation;

  /// No description provided for @reportStatusResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get reportStatusResolved;

  /// No description provided for @reportedBy.
  ///
  /// In en, this message translates to:
  /// **'Reported by {name}'**
  String reportedBy(String name);

  /// No description provided for @reviewReportDetail.
  ///
  /// In en, this message translates to:
  /// **'Reported review'**
  String get reviewReportDetail;

  /// No description provided for @reviewFromTo.
  ///
  /// In en, this message translates to:
  /// **'{reviewer} → {reviewee}'**
  String reviewFromTo(String reviewer, String reviewee);

  /// No description provided for @reviewKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get reviewKeep;

  /// No description provided for @reviewRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get reviewRemove;

  /// No description provided for @moderationReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for your decision'**
  String get moderationReason;

  /// No description provided for @reviewKept.
  ///
  /// In en, this message translates to:
  /// **'The review was kept.'**
  String get reviewKept;

  /// No description provided for @reviewRemovedToast.
  ///
  /// In en, this message translates to:
  /// **'The review was removed.'**
  String get reviewRemovedToast;

  /// No description provided for @resolutionLabel.
  ///
  /// In en, this message translates to:
  /// **'Decision: {text}'**
  String resolutionLabel(String text);

  /// No description provided for @viewProfile.
  ///
  /// In en, this message translates to:
  /// **'View profile'**
  String get viewProfile;

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get loadMore;

  /// No description provided for @topDonorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Top donors'**
  String get topDonorsTitle;

  /// No description provided for @periodMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get periodMonth;

  /// No description provided for @periodQuarter.
  ///
  /// In en, this message translates to:
  /// **'Quarter'**
  String get periodQuarter;

  /// No description provided for @periodYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get periodYear;

  /// No description provided for @periodCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get periodCustom;

  /// No description provided for @rankingScore.
  ///
  /// In en, this message translates to:
  /// **'Score {score}'**
  String rankingScore(String score);

  /// No description provided for @rankingCompleted.
  ///
  /// In en, this message translates to:
  /// **'{count} completed donations'**
  String rankingCompleted(String count);

  /// No description provided for @rankingKg.
  ///
  /// In en, this message translates to:
  /// **'About {kg} kg (estimated)'**
  String rankingKg(String kg);

  /// No description provided for @rankingConsistency.
  ///
  /// In en, this message translates to:
  /// **'Donated in {percent}% of weeks'**
  String rankingConsistency(String percent);

  /// No description provided for @rankingCharities.
  ///
  /// In en, this message translates to:
  /// **'{count} charities served'**
  String rankingCharities(String count);

  /// No description provided for @rankingRating.
  ///
  /// In en, this message translates to:
  /// **'Rating {value} of 5'**
  String rankingRating(String value);

  /// No description provided for @rankingHow.
  ///
  /// In en, this message translates to:
  /// **'The score combines completed donations, estimated kilograms, weekly consistency and rating. Sponsored placements never count.'**
  String get rankingHow;

  /// No description provided for @rankingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No completed donations in this period.'**
  String get rankingEmpty;

  /// No description provided for @placementFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get placementFeatured;

  /// No description provided for @placementSponsored.
  ///
  /// In en, this message translates to:
  /// **'Sponsored'**
  String get placementSponsored;

  /// No description provided for @placementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Placements'**
  String get placementsTitle;

  /// No description provided for @placementsHome.
  ///
  /// In en, this message translates to:
  /// **'Featured organizations'**
  String get placementsHome;

  /// No description provided for @placementNew.
  ///
  /// In en, this message translates to:
  /// **'New placement'**
  String get placementNew;

  /// No description provided for @placementEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit placement'**
  String get placementEdit;

  /// No description provided for @placementOrg.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get placementOrg;

  /// No description provided for @placementChooseOrg.
  ///
  /// In en, this message translates to:
  /// **'Choose an organization'**
  String get placementChooseOrg;

  /// No description provided for @placementLabelField.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get placementLabelField;

  /// No description provided for @placementStart.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get placementStart;

  /// No description provided for @placementEnd.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get placementEnd;

  /// No description provided for @placementSaved.
  ///
  /// In en, this message translates to:
  /// **'Placement saved.'**
  String get placementSaved;

  /// No description provided for @placementRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove placement'**
  String get placementRemove;

  /// No description provided for @placementRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this placement? It stops showing at once.'**
  String get placementRemoveConfirm;

  /// No description provided for @placementRemoved.
  ///
  /// In en, this message translates to:
  /// **'Placement removed.'**
  String get placementRemoved;

  /// No description provided for @placementShowingNow.
  ///
  /// In en, this message translates to:
  /// **'Showing now'**
  String get placementShowingNow;

  /// No description provided for @placementScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get placementScheduled;

  /// No description provided for @placementEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get placementEnded;

  /// No description provided for @placementIncludeEnded.
  ///
  /// In en, this message translates to:
  /// **'Show ended'**
  String get placementIncludeEnded;

  /// No description provided for @placementsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No placements.'**
  String get placementsEmpty;

  /// No description provided for @placementNote.
  ///
  /// In en, this message translates to:
  /// **'Only a few placements can show at the same time. No payment is involved.'**
  String get placementNote;

  /// No description provided for @placementFeaturedDonorsOnly.
  ///
  /// In en, this message translates to:
  /// **'Featured is for Donators; use Sponsored for other organizations.'**
  String get placementFeaturedDonorsOnly;

  /// No description provided for @suggestionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Suggested: last month\'s top donors'**
  String get suggestionsTitle;

  /// No description provided for @suggestionFeature.
  ///
  /// In en, this message translates to:
  /// **'Feature'**
  String get suggestionFeature;

  /// No description provided for @noSuggestions.
  ///
  /// In en, this message translates to:
  /// **'No suggestions: no completed donations last month.'**
  String get noSuggestions;

  /// No description provided for @errorLimitReached.
  ///
  /// In en, this message translates to:
  /// **'The maximum number of placements is already reached on some of these days.'**
  String get errorLimitReached;

  /// No description provided for @errorPlacementChanged.
  ///
  /// In en, this message translates to:
  /// **'This placement was changed by someone else. Review it and try again.'**
  String get errorPlacementChanged;

  /// No description provided for @fieldDateNotPast.
  ///
  /// In en, this message translates to:
  /// **'Choose today or a later date.'**
  String get fieldDateNotPast;

  /// No description provided for @tagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsTitle;

  /// No description provided for @tagRecommendationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag recommendations'**
  String get tagRecommendationsTitle;

  /// No description provided for @noTagRecommendations.
  ///
  /// In en, this message translates to:
  /// **'No recommendations waiting.'**
  String get noTagRecommendations;

  /// No description provided for @tagRecAdd.
  ///
  /// In en, this message translates to:
  /// **'Recommended: add {tag}'**
  String tagRecAdd(String tag);

  /// No description provided for @tagRecRemove.
  ///
  /// In en, this message translates to:
  /// **'Recommended: remove {tag}'**
  String tagRecRemove(String tag);

  /// No description provided for @tagApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get tagApprove;

  /// No description provided for @tagDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get tagDismiss;

  /// No description provided for @tagApproved.
  ///
  /// In en, this message translates to:
  /// **'Recommendation approved.'**
  String get tagApproved;

  /// No description provided for @tagDismissed.
  ///
  /// In en, this message translates to:
  /// **'Recommendation dismissed.'**
  String get tagDismissed;

  /// No description provided for @tagModeAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get tagModeAutomatic;

  /// No description provided for @tagModeRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended to administrators'**
  String get tagModeRecommended;

  /// No description provided for @tagModeDerived.
  ///
  /// In en, this message translates to:
  /// **'Derived from approval'**
  String get tagModeDerived;

  /// No description provided for @tagGroupQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get tagGroupQuality;

  /// No description provided for @tagGroupContribution.
  ///
  /// In en, this message translates to:
  /// **'Contribution'**
  String get tagGroupContribution;

  /// No description provided for @tagEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit tag'**
  String get tagEdit;

  /// No description provided for @criterionMinAverage.
  ///
  /// In en, this message translates to:
  /// **'Minimum average rating'**
  String get criterionMinAverage;

  /// No description provided for @criterionMinReviews.
  ///
  /// In en, this message translates to:
  /// **'Minimum visible reviews'**
  String get criterionMinReviews;

  /// No description provided for @criterionMinCompleted.
  ///
  /// In en, this message translates to:
  /// **'Minimum completed donations'**
  String get criterionMinCompleted;

  /// No description provided for @criterionTopN.
  ///
  /// In en, this message translates to:
  /// **'Top N of the last completed quarter'**
  String get criterionTopN;

  /// No description provided for @tagNextReassessment.
  ///
  /// In en, this message translates to:
  /// **'Changes apply at the next reassessment.'**
  String get tagNextReassessment;

  /// No description provided for @tagSaved.
  ///
  /// In en, this message translates to:
  /// **'Tag saved.'**
  String get tagSaved;

  /// No description provided for @tagRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get tagRevoke;

  /// No description provided for @tagRevokeReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for revoking'**
  String get tagRevokeReason;

  /// No description provided for @tagRevoked.
  ///
  /// In en, this message translates to:
  /// **'Tag revoked. It won\'t be given automatically until you re-enable it.'**
  String get tagRevoked;

  /// No description provided for @tagReEnable.
  ///
  /// In en, this message translates to:
  /// **'Re-enable'**
  String get tagReEnable;

  /// No description provided for @tagReEnabled.
  ///
  /// In en, this message translates to:
  /// **'Automatic assignment re-enabled.'**
  String get tagReEnabled;

  /// No description provided for @tagNotShown.
  ///
  /// In en, this message translates to:
  /// **'Not shown'**
  String get tagNotShown;

  /// No description provided for @tagShown.
  ///
  /// In en, this message translates to:
  /// **'Shown'**
  String get tagShown;

  /// No description provided for @errorTagChanged.
  ///
  /// In en, this message translates to:
  /// **'This tag was changed by someone else. Review it and try again.'**
  String get errorTagChanged;

  /// No description provided for @homeOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Volunteer opportunities'**
  String get homeOpportunities;

  /// No description provided for @homeFindOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Find volunteer opportunities'**
  String get homeFindOpportunities;

  /// No description provided for @homeMyApplications.
  ///
  /// In en, this message translates to:
  /// **'My applications'**
  String get homeMyApplications;

  /// No description provided for @oppNew.
  ///
  /// In en, this message translates to:
  /// **'New opportunity'**
  String get oppNew;

  /// No description provided for @oppEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit opportunity'**
  String get oppEdit;

  /// No description provided for @oppTitleField.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get oppTitleField;

  /// No description provided for @oppActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get oppActivity;

  /// No description provided for @oppResponsibilities.
  ///
  /// In en, this message translates to:
  /// **'Responsibilities'**
  String get oppResponsibilities;

  /// No description provided for @oppNeeded.
  ///
  /// In en, this message translates to:
  /// **'Volunteers needed'**
  String get oppNeeded;

  /// No description provided for @oppAddress.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get oppAddress;

  /// No description provided for @oppPickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on map'**
  String get oppPickOnMap;

  /// No description provided for @oppDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get oppDate;

  /// No description provided for @oppStart.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get oppStart;

  /// No description provided for @oppEnd.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get oppEnd;

  /// No description provided for @oppSkills.
  ///
  /// In en, this message translates to:
  /// **'Required skills (optional)'**
  String get oppSkills;

  /// No description provided for @oppMinAge.
  ///
  /// In en, this message translates to:
  /// **'Minimum age (optional)'**
  String get oppMinAge;

  /// No description provided for @oppPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get oppPublish;

  /// No description provided for @oppSaved.
  ///
  /// In en, this message translates to:
  /// **'Opportunity saved.'**
  String get oppSaved;

  /// No description provided for @oppStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get oppStatusOpen;

  /// No description provided for @oppStatusFilled.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get oppStatusFilled;

  /// No description provided for @oppStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get oppStatusCompleted;

  /// No description provided for @oppStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get oppStatusCancelled;

  /// No description provided for @oppWhen.
  ///
  /// In en, this message translates to:
  /// **'{date} · {start}–{end}'**
  String oppWhen(String date, String start, String end);

  /// No description provided for @oppSpots.
  ///
  /// In en, this message translates to:
  /// **'{accepted} of {needed} volunteers'**
  String oppSpots(String accepted, String needed);

  /// No description provided for @oppMinAgeLine.
  ///
  /// In en, this message translates to:
  /// **'Minimum age {age}'**
  String oppMinAgeLine(String age);

  /// No description provided for @oppSkillsLine.
  ///
  /// In en, this message translates to:
  /// **'Skills: {skills}'**
  String oppSkillsLine(String skills);

  /// No description provided for @oppEmpty.
  ///
  /// In en, this message translates to:
  /// **'No opportunities.'**
  String get oppEmpty;

  /// No description provided for @oppBrowseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No open opportunities match.'**
  String get oppBrowseEmpty;

  /// No description provided for @oppSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get oppSearch;

  /// No description provided for @oppWithinKm.
  ///
  /// In en, this message translates to:
  /// **'Within {km} km'**
  String oppWithinKm(String km);

  /// No description provided for @oppAnyDistance.
  ///
  /// In en, this message translates to:
  /// **'Any distance'**
  String get oppAnyDistance;

  /// No description provided for @oppCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel opportunity'**
  String get oppCancel;

  /// No description provided for @oppCancelReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for cancelling'**
  String get oppCancelReason;

  /// No description provided for @oppCancelled.
  ///
  /// In en, this message translates to:
  /// **'Opportunity cancelled.'**
  String get oppCancelled;

  /// No description provided for @oppComplete.
  ///
  /// In en, this message translates to:
  /// **'Record attendance and complete'**
  String get oppComplete;

  /// No description provided for @oppAttended.
  ///
  /// In en, this message translates to:
  /// **'Attended ({max} offered)'**
  String oppAttended(String max);

  /// No description provided for @oppCompleted.
  ///
  /// In en, this message translates to:
  /// **'Opportunity completed.'**
  String get oppCompleted;

  /// No description provided for @oppApplications.
  ///
  /// In en, this message translates to:
  /// **'Applications'**
  String get oppApplications;

  /// No description provided for @oppNoApplications.
  ///
  /// In en, this message translates to:
  /// **'No applications yet.'**
  String get oppNoApplications;

  /// No description provided for @appAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get appAccept;

  /// No description provided for @appReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get appReject;

  /// No description provided for @appRejectReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get appRejectReason;

  /// No description provided for @appOverCapacity.
  ///
  /// In en, this message translates to:
  /// **'Accepting this application goes over the number needed. Accept anyway?'**
  String get appOverCapacity;

  /// No description provided for @appAccepted.
  ///
  /// In en, this message translates to:
  /// **'Application accepted.'**
  String get appAccepted;

  /// No description provided for @appRejected.
  ///
  /// In en, this message translates to:
  /// **'Application rejected.'**
  String get appRejected;

  /// No description provided for @appStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get appStatusPending;

  /// No description provided for @appStatusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get appStatusAccepted;

  /// No description provided for @appStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get appStatusRejected;

  /// No description provided for @appStatusWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get appStatusWithdrawn;

  /// No description provided for @appStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get appStatusCancelled;

  /// No description provided for @appStatusClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get appStatusClosed;

  /// No description provided for @appParticipants.
  ///
  /// In en, this message translates to:
  /// **'{count} participants'**
  String appParticipants(String count);

  /// No description provided for @appApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get appApply;

  /// No description provided for @appCount.
  ///
  /// In en, this message translates to:
  /// **'Number of participants'**
  String get appCount;

  /// No description provided for @appNote.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get appNote;

  /// No description provided for @appContactName.
  ///
  /// In en, this message translates to:
  /// **'Contact name'**
  String get appContactName;

  /// No description provided for @appContactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact phone'**
  String get appContactPhone;

  /// No description provided for @appDeclaration.
  ///
  /// In en, this message translates to:
  /// **'I confirm that the participants meet the required skills and minimum age, and that we hold any consents they need.'**
  String get appDeclaration;

  /// No description provided for @appSent.
  ///
  /// In en, this message translates to:
  /// **'Application sent.'**
  String get appSent;

  /// No description provided for @appWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get appWithdraw;

  /// No description provided for @appWithdrawConfirm.
  ///
  /// In en, this message translates to:
  /// **'Withdraw this application?'**
  String get appWithdrawConfirm;

  /// No description provided for @appWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Application withdrawn.'**
  String get appWithdrawn;

  /// No description provided for @appContact.
  ///
  /// In en, this message translates to:
  /// **'Contact: {name} · {phone}'**
  String appContact(String name, String phone);

  /// No description provided for @appAttendedLine.
  ///
  /// In en, this message translates to:
  /// **'Attended: {count}'**
  String appAttendedLine(String count);

  /// No description provided for @appMine.
  ///
  /// In en, this message translates to:
  /// **'Your application: {status}'**
  String appMine(String status);

  /// No description provided for @appNone.
  ///
  /// In en, this message translates to:
  /// **'No applications.'**
  String get appNone;

  /// No description provided for @errorParticipantsBelowMinimum.
  ///
  /// In en, this message translates to:
  /// **'Independent volunteers need at least 5 participants.'**
  String get errorParticipantsBelowMinimum;

  /// No description provided for @errorConfirmationRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm to continue.'**
  String get errorConfirmationRequired;

  /// No description provided for @errorOpportunityChanged.
  ///
  /// In en, this message translates to:
  /// **'This opportunity was changed. Review it and try again.'**
  String get errorOpportunityChanged;

  /// No description provided for @amHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator home'**
  String get amHomeTitle;

  /// No description provided for @amPendingRegistrations.
  ///
  /// In en, this message translates to:
  /// **'Pending registrations'**
  String get amPendingRegistrations;

  /// No description provided for @amPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Pending profile changes'**
  String get amPendingChanges;

  /// No description provided for @amUnresolvedReports.
  ///
  /// In en, this message translates to:
  /// **'Unresolved reports'**
  String get amUnresolvedReports;

  /// No description provided for @amActiveDonations.
  ///
  /// In en, this message translates to:
  /// **'Active donations'**
  String get amActiveDonations;

  /// No description provided for @amPendingTagRecs.
  ///
  /// In en, this message translates to:
  /// **'Tag recommendations waiting'**
  String get amPendingTagRecs;

  /// No description provided for @amRecentActions.
  ///
  /// In en, this message translates to:
  /// **'Recent administrator actions'**
  String get amRecentActions;

  /// No description provided for @amSearchOrgs.
  ///
  /// In en, this message translates to:
  /// **'Search organizations'**
  String get amSearchOrgs;

  /// No description provided for @amSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Name (Arabic or English)'**
  String get amSearchHint;

  /// No description provided for @amNoResults.
  ///
  /// In en, this message translates to:
  /// **'No organizations found.'**
  String get amNoResults;

  /// No description provided for @amReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get amReportsTitle;

  /// No description provided for @amReportTypeDonation.
  ///
  /// In en, this message translates to:
  /// **'Donation'**
  String get amReportTypeDonation;

  /// No description provided for @amReportTypeReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get amReportTypeReview;

  /// No description provided for @amReportDetail.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get amReportDetail;

  /// No description provided for @amNotes.
  ///
  /// In en, this message translates to:
  /// **'Internal notes'**
  String get amNotes;

  /// No description provided for @amAddNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get amAddNote;

  /// No description provided for @amNoteAdded.
  ///
  /// In en, this message translates to:
  /// **'Note added.'**
  String get amNoteAdded;

  /// No description provided for @amInvestigate.
  ///
  /// In en, this message translates to:
  /// **'Start investigating'**
  String get amInvestigate;

  /// No description provided for @amInvestigating.
  ///
  /// In en, this message translates to:
  /// **'The report is under investigation.'**
  String get amInvestigating;

  /// No description provided for @amResolve.
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get amResolve;

  /// No description provided for @amResolutionText.
  ///
  /// In en, this message translates to:
  /// **'Resolution (sent to both sides)'**
  String get amResolutionText;

  /// No description provided for @amResolved.
  ///
  /// In en, this message translates to:
  /// **'Report resolved.'**
  String get amResolved;

  /// No description provided for @amOpenDonation.
  ///
  /// In en, this message translates to:
  /// **'Open the donation'**
  String get amOpenDonation;

  /// No description provided for @amModerateReview.
  ///
  /// In en, this message translates to:
  /// **'Keep or remove the review'**
  String get amModerateReview;

  /// No description provided for @amParties.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get amParties;

  /// No description provided for @amActionLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator action log'**
  String get amActionLogTitle;

  /// No description provided for @amActionFilter.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get amActionFilter;

  /// No description provided for @amNoActions.
  ///
  /// In en, this message translates to:
  /// **'No actions.'**
  String get amNoActions;

  /// No description provided for @amMonitoringTitle.
  ///
  /// In en, this message translates to:
  /// **'Monitoring'**
  String get amMonitoringTitle;

  /// No description provided for @amAccountsActive.
  ///
  /// In en, this message translates to:
  /// **'Active accounts (logged in at least once)'**
  String get amAccountsActive;

  /// No description provided for @amNewRegistrations.
  ///
  /// In en, this message translates to:
  /// **'New registrations'**
  String get amNewRegistrations;

  /// No description provided for @amOffersCreated.
  ///
  /// In en, this message translates to:
  /// **'Offers created'**
  String get amOffersCreated;

  /// No description provided for @amRequestsCreated.
  ///
  /// In en, this message translates to:
  /// **'Requests created'**
  String get amRequestsCreated;

  /// No description provided for @amDonationsConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Donations confirmed'**
  String get amDonationsConfirmed;

  /// No description provided for @amDonationsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Donations completed'**
  String get amDonationsCompleted;

  /// No description provided for @amCompletionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get amCompletionRate;

  /// No description provided for @amSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get amSettingsTitle;

  /// No description provided for @amSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved.'**
  String get amSettingsSaved;

  /// No description provided for @amSettingsHistory.
  ///
  /// In en, this message translates to:
  /// **'Change history'**
  String get amSettingsHistory;

  /// No description provided for @amFixedValues.
  ///
  /// In en, this message translates to:
  /// **'Fixed: 5 failed logins lock an account; sessions end after 30 idle minutes; independent volunteers need 5 participants.'**
  String get amFixedValues;

  /// No description provided for @amAppliesNew.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to records created afterwards.'**
  String get amAppliesNew;

  /// No description provided for @amWeightsTotal.
  ///
  /// In en, this message translates to:
  /// **'The four weights must total 100.'**
  String get amWeightsTotal;

  /// No description provided for @amChangeLine.
  ///
  /// In en, this message translates to:
  /// **'{field}: {old} → {value}'**
  String amChangeLine(String field, String old, String value);

  /// No description provided for @setLockout.
  ///
  /// In en, this message translates to:
  /// **'Lockout duration (minutes)'**
  String get setLockout;

  /// No description provided for @setResetLink.
  ///
  /// In en, this message translates to:
  /// **'Password-reset link validity (minutes)'**
  String get setResetLink;

  /// No description provided for @setReminderFirst.
  ///
  /// In en, this message translates to:
  /// **'First collection reminder (hours before)'**
  String get setReminderFirst;

  /// No description provided for @setReminderSecond.
  ///
  /// In en, this message translates to:
  /// **'Second collection reminder (hours before)'**
  String get setReminderSecond;

  /// No description provided for @setConfirmationReminder.
  ///
  /// In en, this message translates to:
  /// **'Second-confirmation reminder (hours)'**
  String get setConfirmationReminder;

  /// No description provided for @setUnderReviewLimit.
  ///
  /// In en, this message translates to:
  /// **'Under Review limit (hours)'**
  String get setUnderReviewLimit;

  /// No description provided for @setNoConfirmation.
  ///
  /// In en, this message translates to:
  /// **'No-confirmation limit after the agreed time (hours)'**
  String get setNoConfirmation;

  /// No description provided for @setNoArrangement.
  ///
  /// In en, this message translates to:
  /// **'No-arrangement limit after confirmation (hours)'**
  String get setNoArrangement;

  /// No description provided for @setHighlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight Under Review after (days)'**
  String get setHighlight;

  /// No description provided for @setTopN.
  ///
  /// In en, this message translates to:
  /// **'Top contributors N'**
  String get setTopN;

  /// No description provided for @setWeightCompleted.
  ///
  /// In en, this message translates to:
  /// **'Ranking weight: completed donations'**
  String get setWeightCompleted;

  /// No description provided for @setWeightKg.
  ///
  /// In en, this message translates to:
  /// **'Ranking weight: estimated kg'**
  String get setWeightKg;

  /// No description provided for @setWeightConsistency.
  ///
  /// In en, this message translates to:
  /// **'Ranking weight: consistency'**
  String get setWeightConsistency;

  /// No description provided for @setWeightRating.
  ///
  /// In en, this message translates to:
  /// **'Ranking weight: rating'**
  String get setWeightRating;

  /// No description provided for @setMaxPlacements.
  ///
  /// In en, this message translates to:
  /// **'Maximum active placements'**
  String get setMaxPlacements;

  /// No description provided for @setSchedule.
  ///
  /// In en, this message translates to:
  /// **'Tag reassessment'**
  String get setSchedule;

  /// No description provided for @scheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get scheduleDaily;

  /// No description provided for @scheduleWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get scheduleWeekly;

  /// No description provided for @scheduleMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get scheduleMonthly;

  /// No description provided for @demoAccountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo accounts'**
  String get demoAccountsTitle;

  /// No description provided for @demoAccountsHint.
  ///
  /// In en, this message translates to:
  /// **'Sample data only. Tap an account to enter it; reload the page to start again.'**
  String get demoAccountsHint;

  /// No description provided for @demoAccountVolunteerGroup.
  ///
  /// In en, this message translates to:
  /// **'Volunteer group'**
  String get demoAccountVolunteerGroup;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
