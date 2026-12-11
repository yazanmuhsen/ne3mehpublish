// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Ne3meh';

  @override
  String get welcomeTitle => 'Welcome to Ne3meh';

  @override
  String get welcomeSubtitle =>
      'Surplus food and goods reach the charities that need them.';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get goToLogin => 'Log in';

  @override
  String get goToRegister => 'Register';

  @override
  String get loginTitle => 'Log in';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get loginButton => 'Log in';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccountRegister => 'New to Ne3meh? Register';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String get statusPendingTitle => 'Your registration is under review';

  @override
  String get statusPendingBody =>
      'An administrator is reviewing your registration. You will be notified when a decision is made.';

  @override
  String get statusRejectedTitle => 'Registration not approved';

  @override
  String get statusRejectedBody =>
      'Correct your details or document, then resubmit for review.';

  @override
  String statusSubmittedOn(String date) {
    return 'Submitted on $date';
  }

  @override
  String get rejectionReasonLabel => 'Reason';

  @override
  String get editAndResubmit => 'Edit and resubmit';

  @override
  String get notApprovedBanner =>
      'This action is available after your registration is approved.';

  @override
  String get checkAgain => 'Refresh';

  @override
  String get logout => 'Log out';

  @override
  String get logoutConfirm => 'Log out?';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get openSettings => 'Open settings';

  @override
  String get homeAdminTitle => 'Administrator';

  @override
  String get homeDonatorTitle => 'Donator';

  @override
  String get homeReceiverTitle => 'Charity';

  @override
  String get homeVolunteerTitle => 'Volunteer provider';

  @override
  String homeGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get homePlaceholder =>
      'Your features will appear here as they are added.';

  @override
  String todayIs(String date) {
    return 'Today is $date';
  }

  @override
  String get loading => 'Loading…';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get back => 'Back';

  @override
  String get myProfile => 'My profile';

  @override
  String get registerTitle => 'Register';

  @override
  String get registerButton => 'Register';

  @override
  String get alreadyHaveAccount => 'Already have an account? Log in';

  @override
  String get logInInstead => 'Log in instead';

  @override
  String get categoryLabel => 'Category';

  @override
  String get categoryBusiness => 'Business';

  @override
  String get categoryCharity => 'Charity';

  @override
  String get categorySchool => 'School';

  @override
  String get categoryUniversity => 'University';

  @override
  String get categoryIndependent => 'Independent volunteer';

  @override
  String get nameLabelOrg => 'Organization name';

  @override
  String get nameLabelIndependent => 'Your name or group name';

  @override
  String get registrationNumberLabel => 'Registration / licence number';

  @override
  String get addressLabel => 'Address';

  @override
  String get locationLabel => 'Location on map';

  @override
  String get locationOptionalLabel => 'Location on map (optional)';

  @override
  String get chooseOnMap => 'Choose on map';

  @override
  String get locationSelected => 'Location selected ✓';

  @override
  String get contactPersonLabel => 'Contact person name';

  @override
  String get phoneLabel => 'Phone';

  @override
  String get documentLabel => 'Supporting document';

  @override
  String get attachDocument => 'Attach document';

  @override
  String get removeFile => 'Remove';

  @override
  String get participantsLabel => 'Number of participants';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get passwordHint =>
      'At least 8 characters, including a letter and a number.';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get mapTitle => 'Choose location';

  @override
  String get mapHint => 'Tap the map or drag to move the pin.';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String get locationPermissionDenied =>
      'Location permission denied. Move the pin yourself.';

  @override
  String get resetRequestTitle => 'Reset password';

  @override
  String get sendResetLink => 'Send reset link';

  @override
  String get resetSentMessage =>
      'If this email is registered, we sent a link. It is valid for 1 hour.';

  @override
  String get backToLogin => 'Back to log in';

  @override
  String get sendAgain => 'Send again';

  @override
  String get setNewPasswordTitle => 'Set new password';

  @override
  String get resetCodeLabel => 'Reset code';

  @override
  String get resetCodeHint =>
      'Open the link from the email, or paste the code from it.';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get confirmNewPasswordLabel => 'Confirm new password';

  @override
  String get setNewPasswordButton => 'Set new password';

  @override
  String get passwordUpdated => 'Password updated. Please log in.';

  @override
  String get requestNewLink => 'Request a new link';

  @override
  String get statusLabel => 'Status';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusSuspended => 'Suspended';

  @override
  String get statusDeactivated => 'Deactivated';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get typeDonator => 'Donator';

  @override
  String get typeReceiver => 'Receiver';

  @override
  String get typeVolunteerProvider => 'Volunteer provider';

  @override
  String get kindInstitutional => 'Institutional';

  @override
  String get kindIndependent => 'Independent';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get viewOnMap => 'View on map';

  @override
  String get requestChange => 'Request name / registration number change';

  @override
  String get requestPendingHint => 'A request is already under review';

  @override
  String get changePendingTitle => 'Change request under review';

  @override
  String changeNameTo(String name) {
    return 'Name → $name';
  }

  @override
  String changeNumberTo(String number) {
    return 'Registration number → $number';
  }

  @override
  String get cancelRequest => 'Cancel request';

  @override
  String get cancelRequestConfirm => 'Cancel this change request?';

  @override
  String get requestCancelled => 'Change request cancelled';

  @override
  String get alreadyDecided => 'It was already decided.';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get changeLogo => 'Change logo';

  @override
  String get replaceDocument => 'Replace document';

  @override
  String get resubmitForReview => 'Resubmit for review';

  @override
  String get resubmitted => 'Resubmitted for review';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discard => 'Discard';

  @override
  String get uploading => 'Uploading…';

  @override
  String get changeRequestTitle => 'Change request';

  @override
  String get currentNameLabel => 'Current name';

  @override
  String get currentNumberLabel => 'Current registration number';

  @override
  String get newNameLabel => 'New name (optional)';

  @override
  String get newNumberLabel => 'New registration number (optional)';

  @override
  String get changeInfo =>
      'Your current details stay active until an administrator approves the change.';

  @override
  String get submitRequest => 'Submit request';

  @override
  String get submitRequestConfirm =>
      'Submit change request? Your current details stay in use until it is approved.';

  @override
  String get requestSubmitted => 'Request submitted';

  @override
  String get orgNotAvailable => 'This organization is not available.';

  @override
  String get noRatings => 'No ratings yet';

  @override
  String ratingSummary(String average, int count) {
    return '$average · $count reviews';
  }

  @override
  String get tagsLabel => 'Tags';

  @override
  String get noTags => 'No tags yet';

  @override
  String get adminQueueTitle => 'Review queue';

  @override
  String get tabAccounts => 'Accounts';

  @override
  String get tabProfileChanges => 'Profile changes';

  @override
  String get noPendingRegistrations => 'No pending registrations.';

  @override
  String get noPendingChanges => 'No pending changes.';

  @override
  String get noAccountsInStatus => 'No accounts with this status.';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String get suspend => 'Suspend';

  @override
  String get deactivate => 'Deactivate';

  @override
  String get reactivate => 'Reactivate';

  @override
  String approveConfirm(String name) {
    return 'Approve $name?';
  }

  @override
  String reactivateConfirm(String name) {
    return 'Reactivate $name?';
  }

  @override
  String get applyChangesConfirm => 'Apply these changes?';

  @override
  String get reasonLabel => 'Reason';

  @override
  String get reasonOptionalLabel => 'Reason (optional)';

  @override
  String get rejectRegistrationTitle => 'Reject registration';

  @override
  String get suspendAccountTitle => 'Suspend account';

  @override
  String get deactivateAccountTitle => 'Deactivate account';

  @override
  String get rejectChangeTitle => 'Reject change';

  @override
  String get suspendWarning =>
      'The organization will be logged out, its offers hidden, and its pending proposals cancelled.';

  @override
  String get deactivateWarning => 'Deactivation is permanent.';

  @override
  String get actionDone => 'Done';

  @override
  String alreadyChangedBy(String status) {
    return 'This account was already $status by someone else.';
  }

  @override
  String get crAlreadyDecided =>
      'This request was already decided or cancelled.';

  @override
  String get viewDocument => 'View document';

  @override
  String get noDocument => 'No document';

  @override
  String get sectionSummary => 'Summary';

  @override
  String get sectionContact => 'Contact';

  @override
  String get sectionAddress => 'Address';

  @override
  String get sectionRegistration => 'Registration';

  @override
  String get sectionParticipants => 'Participants';

  @override
  String get sectionHistory => 'Status history';

  @override
  String get pendingChangeBanner => 'Pending change request';

  @override
  String get currentLabel => 'Current';

  @override
  String get requestedLabel => 'Requested';

  @override
  String historyBy(String event, String actor) {
    return '$event · $actor';
  }

  @override
  String get actorSystem => 'System';

  @override
  String get eventREGISTERED => 'Registered';

  @override
  String get eventAPPROVED => 'Approved';

  @override
  String get eventREJECTED => 'Rejected';

  @override
  String get eventRESUBMITTED => 'Resubmitted';

  @override
  String get eventSUSPENDED => 'Suspended';

  @override
  String get eventDEACTIVATED => 'Deactivated';

  @override
  String get eventREACTIVATED => 'Reactivated';

  @override
  String get documentTitle => 'Document';

  @override
  String createdOn(String date) {
    return 'Created $date';
  }

  @override
  String get errorInvalidCredentials => 'Email or password is incorrect.';

  @override
  String get errorAccountLocked => 'Too many failed attempts. Try again later.';

  @override
  String errorAccountLockedUntil(String time) {
    return 'Too many failed attempts. Try again at $time.';
  }

  @override
  String get errorAccountSuspended =>
      'This account is suspended. Check your email for details.';

  @override
  String get errorAccountDeactivated => 'This account has been deactivated.';

  @override
  String get errorSessionExpired =>
      'Your session expired. Please log in again.';

  @override
  String get errorUnauthenticated => 'Please log in to continue.';

  @override
  String get errorAccountNotApproved =>
      'This action is available after your registration is approved.';

  @override
  String get errorForbidden => 'You do not have permission for this action.';

  @override
  String get errorNotFound => 'This item is no longer available.';

  @override
  String get errorInvalidStatus => 'This was already updated by someone else.';

  @override
  String get errorValidation =>
      'Some fields need attention. Check the highlighted fields.';

  @override
  String get errorFileTooLarge => 'The file is larger than 5 MB.';

  @override
  String errorFileTypeNotAllowed(String types) {
    return 'This file type is not allowed. Allowed: $types.';
  }

  @override
  String get errorServer => 'Something went wrong. Please try again.';

  @override
  String get errorServiceUnavailable =>
      'The service is temporarily unavailable. Nothing was changed; try again shortly.';

  @override
  String get errorNetwork =>
      'Couldn\'t reach the server. Check your connection and try again.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get errorEmailTaken =>
      'This email is already registered. Log in instead.';

  @override
  String get errorInvalidOrExpiredToken =>
      'This link is invalid or has expired.';

  @override
  String get errorChangeRequestPending =>
      'A change request is already under review.';

  @override
  String get errorUseChangeRequest =>
      'To change this, submit a change request.';

  @override
  String get errorFieldNotEditable => 'This field cannot be changed.';

  @override
  String get errorNotEditableInStatus =>
      'Your account cannot be edited right now.';

  @override
  String get errorRateLimited =>
      'Too many requests. Wait a minute and try again.';

  @override
  String fieldLengthInvalid(int min, int max) {
    return 'Enter between $min and $max characters.';
  }

  @override
  String fieldMaxLength(int max) {
    return 'Enter at most $max characters.';
  }

  @override
  String get fieldEmailInvalid => 'Enter a valid email address.';

  @override
  String get fieldPhoneInvalid =>
      'Enter 8 to 15 digits, optionally starting with +.';

  @override
  String get fieldPasswordWeak =>
      'Use at least 8 characters, including a letter and a number.';

  @override
  String get fieldPasswordMismatch => 'The passwords do not match.';

  @override
  String get fieldLocationRequired => 'Choose the location on the map.';

  @override
  String get fieldLocationInvalid => 'The chosen location is not valid.';

  @override
  String get fieldParticipantsInvalid => 'Enter a whole number of 1 or more.';

  @override
  String get fieldDocumentRequired => 'Attach a supporting document.';

  @override
  String get fieldReasonRequired => 'Enter a reason.';

  @override
  String get fieldChangeNothingChanged =>
      'Enter a new name or registration number that is different from the current one.';

  @override
  String get fieldCategoryInvalid => 'Choose a category.';

  @override
  String get fieldInvalidFormat => 'Check this value.';

  @override
  String get fieldValueOutOfRange => 'This value is out of range.';

  @override
  String get notifAccountApproved => 'Your account was approved';

  @override
  String get notifAccountRejected => 'Your registration was not approved';

  @override
  String get notifAccountReactivated => 'Your account was reactivated';

  @override
  String get notifChangeRequestApproved => 'Your profile change was approved';

  @override
  String get notifChangeRequestRejected =>
      'Your profile change was not approved';

  @override
  String get notifOfferExpired => 'Your offer has expired';

  @override
  String get notifProposalCancelled => 'A proposed match was cancelled';

  @override
  String get notifMatchedOfferCancelled => 'A matched offer was cancelled';

  @override
  String get notifDraftsReady => 'Your donation drafts are ready to review';

  @override
  String get notifExtractionFailed => 'We couldn\'t read your donation details';

  @override
  String get notifExtractionNoItems =>
      'No items were found in your description';

  @override
  String get notifRequestExpired => 'Your request has expired';

  @override
  String get notifRequestClosedDonationContinues =>
      'The request was closed; your donation continues';

  @override
  String get notifMatchProposed => 'New match suggestions';

  @override
  String get notifMatchAcceptedByOther => 'The other party accepted a match';

  @override
  String get notifMatchConfirmed => 'Donation confirmed';

  @override
  String get notifMatchRejected => 'A match was declined';

  @override
  String get notifMatchExpired => 'A match proposal expired';

  @override
  String get notifMatchCancelledCompeting =>
      'A match was cancelled because another was confirmed';

  @override
  String get notifMatchCancelledWindowEnded =>
      'A match was cancelled: the collection window ended';

  @override
  String get notifCounterpartyUnavailable =>
      'The other organization is no longer available';

  @override
  String get notifNewMessage => 'New message';

  @override
  String get notifArrangementProposed => 'Handoff arrangement proposed';

  @override
  String get notifArrangementAgreed => 'Handoff arrangement agreed';

  @override
  String get notifArrangementRejected => 'Handoff arrangement declined';

  @override
  String get notifArrangementChanged => 'Handoff arrangement changed';

  @override
  String get notifCollectionReminder => 'Collection reminder';

  @override
  String get notifConfirmHandoff => 'Please confirm the handoff';

  @override
  String get notifConfirmationReminder => 'Reminder: confirm the handoff';

  @override
  String get notifDonationUnderReview => 'A donation is under review';

  @override
  String get notifDonationCompleted => 'Donation completed';

  @override
  String get notifDonationExtended => 'Donation time extended';

  @override
  String get notifDonationResolved => 'Donation review resolved';

  @override
  String get notifReportReceived => 'We received your report';

  @override
  String get notifReportResolved => 'A report was resolved';

  @override
  String get notifReviewDecision => 'Decision on a review';

  @override
  String get notifReviewRestored => 'A review was restored';

  @override
  String get notifTagAdded => 'New tag on your profile';

  @override
  String get notifTagRemoved => 'A tag was removed from your profile';

  @override
  String get notifOpportunityPublished => 'New volunteer opportunity';

  @override
  String get notifApplicationReceived => 'New volunteer application';

  @override
  String get notifApplicationWithdrawn =>
      'A volunteer application was withdrawn';

  @override
  String get notifApplicationAccepted =>
      'Your volunteer application was accepted';

  @override
  String get notifApplicationRejected =>
      'Your volunteer application was not accepted';

  @override
  String get notifOpportunityChanged => 'A volunteer opportunity changed';

  @override
  String get notifOpportunityCancelled =>
      'A volunteer opportunity was cancelled';

  @override
  String get cancelReasonOfferEdited => 'The offer was edited';

  @override
  String get cancelReasonOfferCancelled => 'The offer was cancelled';

  @override
  String get cancelReasonOfferExpired => 'The offer expired';

  @override
  String get cancelReasonRequestEdited => 'The request was edited';

  @override
  String get cancelReasonRequestClosed => 'The request was closed';

  @override
  String get cancelReasonRequestExpired => 'The request expired';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get noNotifications => 'No notifications yet';

  @override
  String notificationsUnreadLabel(String count) {
    return 'Notifications, $count unread';
  }

  @override
  String get unreadLabel => 'Unread';

  @override
  String get notifGeneric => 'You have a new notification';

  @override
  String notifReasonLine(String reason) {
    return 'Reason: $reason';
  }

  @override
  String notifChangeLine(String field, String previous, String next) {
    return '$field changed from $previous to $next';
  }

  @override
  String get notifFieldName => 'Name';

  @override
  String get notifFieldRegistrationNumber => 'Registration number';

  @override
  String notifRequestedName(String name) {
    return 'Requested name: $name';
  }

  @override
  String notifRequestedNumber(String number) {
    return 'Requested registration number: $number';
  }

  @override
  String notifFrom(String name) {
    return 'From $name';
  }

  @override
  String get pushOpen => 'View';

  @override
  String get markedAllRead => 'All notifications marked read';

  @override
  String get offersMyTitle => 'My offers';

  @override
  String get offerNew => 'New offer';

  @override
  String get offerEditTitle => 'Edit offer';

  @override
  String get offerDetailTitle => 'Offer';

  @override
  String get offerAdminTitle => 'Offer (administrator view)';

  @override
  String get offerItemName => 'Item name';

  @override
  String get offerCategory => 'Category';

  @override
  String get offerUnit => 'Unit';

  @override
  String get offerQuantity => 'Quantity';

  @override
  String get offerExpiry => 'Expiry date';

  @override
  String get offerAvailabilityStart => 'Available from';

  @override
  String get offerAvailabilityEnd => 'Available until';

  @override
  String get offerNotes => 'Notes (optional)';

  @override
  String get offerHandlingTitle => 'Handling (optional)';

  @override
  String get handlingRefrigerated => 'Needs refrigeration';

  @override
  String get handlingSealed => 'Sealed packaging';

  @override
  String get handlingFitsCar => 'Fits in a passenger car';

  @override
  String get answerYes => 'Yes';

  @override
  String get answerNo => 'No';

  @override
  String get answerUnset => 'Not answered';

  @override
  String get offerPickup => 'Pickup location';

  @override
  String get offerPickupAddress => 'Pickup address';

  @override
  String get offerPickupHint =>
      'Prefilled from your profile. A change applies to this offer only.';

  @override
  String get offerWindows => 'Collection windows';

  @override
  String get offerWindowsHint =>
      '1 to 10 windows, each inside the availability dates.';

  @override
  String get offerWindowAdd => 'Add window';

  @override
  String get offerWindowRemove => 'Remove window';

  @override
  String get offerWindowDate => 'Date';

  @override
  String get offerWindowStart => 'From';

  @override
  String get offerWindowEnd => 'To';

  @override
  String offerWindowLabel(String number) {
    return 'Window $number';
  }

  @override
  String get offerChooseDate => 'Choose a date';

  @override
  String get offerPublish => 'Publish offer';

  @override
  String get offerSave => 'Save changes';

  @override
  String get offerCreated => 'Your offer is published.';

  @override
  String get offerSaved => 'Changes saved.';

  @override
  String offerSavedProposalsCancelled(String count) {
    return 'Changes saved. $count open match proposals were cancelled.';
  }

  @override
  String get offerNoChanges => 'Nothing changed.';

  @override
  String get offerEditWarning =>
      'Saving cancels any open match proposals for this offer.';

  @override
  String get errorOfferChanged =>
      'This offer was changed elsewhere. Reload it and try again.';

  @override
  String get errorPhotoLimit => 'You can add up to 5 photos.';

  @override
  String get offerReload => 'Reload';

  @override
  String get offerCancelAction => 'Cancel offer';

  @override
  String get offerCancelTitle => 'Cancel this offer?';

  @override
  String get offerCancelWarning =>
      'Any open match proposals are cancelled. This cannot be undone.';

  @override
  String get offerCancelMatchedWarning =>
      'This offer is matched. The charity is told it was cancelled, with your reason.';

  @override
  String get offerCancelled => 'The offer is cancelled.';

  @override
  String get offerKeep => 'Keep offer';

  @override
  String get offerEditAction => 'Edit';

  @override
  String get offerAddPhoto => 'Add photo';

  @override
  String get offerRemovePhoto => 'Remove photo';

  @override
  String get offerPhotoRemoveConfirm => 'Remove this photo?';

  @override
  String offerPhotos(String count) {
    return 'Photos ($count/5)';
  }

  @override
  String get offerPhotoAdded => 'Photo added.';

  @override
  String get offerHistory => 'History';

  @override
  String get offerStatusHistory => 'Status changes';

  @override
  String get offerEditHistory => 'Edits';

  @override
  String get offerNoEdits => 'No edits yet.';

  @override
  String historyChange(String field, String old, String next) {
    return '$field: from $old to $next';
  }

  @override
  String get historyPhotoAdded => 'Photo added';

  @override
  String get historyPhotoRemoved => 'Photo removed';

  @override
  String get historyEmptyValue => '(empty)';

  @override
  String offerOpenProposals(String count) {
    return 'Open match proposals: $count';
  }

  @override
  String offerUntil(String date) {
    return 'Until $date';
  }

  @override
  String get offersEmpty => 'You have no offers yet. Publish your first one.';

  @override
  String get offersEmptyFilter => 'No offers with this status.';

  @override
  String get filterAll => 'All';

  @override
  String get offerExpiredNote =>
      'The availability end date has passed, so this offer is expired.';

  @override
  String get homeMyOffers => 'My offers';

  @override
  String get homeNewOffer => 'New offer';

  @override
  String get offerStatusDraft => 'Draft';

  @override
  String get offerStatusAvailable => 'Available';

  @override
  String get offerStatusMatched => 'Matched';

  @override
  String get offerStatusCollected => 'Collected';

  @override
  String get offerStatusUnderReview => 'Under review';

  @override
  String get offerStatusCompleted => 'Completed';

  @override
  String get offerStatusCancelled => 'Cancelled';

  @override
  String get offerStatusExpired => 'Expired';

  @override
  String get catCookedFood => 'Cooked food';

  @override
  String get catPackagedFood => 'Packaged food';

  @override
  String get catFreshProduce => 'Fresh produce';

  @override
  String get catClothing => 'Clothing';

  @override
  String get catCleaningSupplies => 'Cleaning supplies';

  @override
  String get catFurniture => 'Furniture';

  @override
  String get catSchoolSupplies => 'School supplies';

  @override
  String get catHygieneProducts => 'Hygiene products';

  @override
  String get catOther => 'Other';

  @override
  String get unitKg => 'kg';

  @override
  String get unitPieces => 'pieces';

  @override
  String get unitBoxes => 'boxes';

  @override
  String get unitLitres => 'litres';

  @override
  String get fieldInPast => 'This date or time has already passed.';

  @override
  String get fieldWindowEnded => 'This window has already ended.';

  @override
  String get fieldWindowOverlap => 'This window overlaps another one.';

  @override
  String get fieldWindowOutside =>
      'Choose a date inside the availability dates.';

  @override
  String get fieldEndAfterStart => 'Must be after the start.';

  @override
  String get fieldEndNotBeforeStart => 'Must be on or after the start date.';

  @override
  String get fieldEndAfterExpiry => 'Must be on or before the expiry date.';

  @override
  String get fieldQuantityRange => 'Enter a quantity above 0 and up to 100000.';

  @override
  String get fieldQuantityWhole => 'Pieces and boxes need a whole number.';

  @override
  String get fieldQuantityFormat => 'Enter a number with at most 2 decimals.';

  @override
  String get fieldWindowsCount => 'Add 1 to 10 collection windows.';

  @override
  String get fieldPickupRequired => 'Choose the pickup location on the map.';

  @override
  String get requestsMyTitle => 'My requests';

  @override
  String get requestNew => 'New request';

  @override
  String get requestEditTitle => 'Edit request';

  @override
  String get requestDetailTitle => 'Request';

  @override
  String get requestAdminTitle => 'Request (administrator view)';

  @override
  String get requestItemNameOptional => 'Item name (optional)';

  @override
  String get requestUrgency => 'Urgency';

  @override
  String get urgencyLow => 'Low';

  @override
  String get urgencyMedium => 'Medium';

  @override
  String get urgencyHigh => 'High';

  @override
  String get requestNeededBy => 'Needed by';

  @override
  String get requestNeededByHint => 'Required for high urgency.';

  @override
  String get requestOpenUntil => 'Open until';

  @override
  String get requestRequiredTitle => 'Required handling';

  @override
  String get requestRequiredHint =>
      'An offer meets a condition only when it answered Yes.';

  @override
  String get requestLocation => 'Delivery / collection location';

  @override
  String get requestAddress => 'Address';

  @override
  String get requestPublish => 'Publish request';

  @override
  String get requestCreated => 'Your request is published.';

  @override
  String get requestEditWarning =>
      'Saving cancels any open match proposals for this request.';

  @override
  String get errorRequestChanged =>
      'This request was changed elsewhere. Reload it and try again.';

  @override
  String get errorRequestUnavailable => 'This request is no longer open.';

  @override
  String get requestCloseAction => 'Close request';

  @override
  String get requestCloseTitle => 'Close this request?';

  @override
  String get requestCloseWarning =>
      'Open proposals are cancelled. Confirmed donations continue, and their donors are told. A closed request cannot be reopened.';

  @override
  String get requestClosed => 'The request is closed.';

  @override
  String get requestRequested => 'Requested';

  @override
  String get requestMatched => 'Matched';

  @override
  String get requestRemaining => 'Remaining';

  @override
  String requestRemainingOf(String remaining, String total, String unit) {
    return '$remaining of $total $unit remaining';
  }

  @override
  String get requestConfirmedMatches => 'Confirmed matches';

  @override
  String get requestNoMatches => 'No confirmed matches yet.';

  @override
  String ledgerCounted(String offered, String counted) {
    return 'Offer $offered · counted $counted';
  }

  @override
  String get ledgerConfirmed => 'Confirmed';

  @override
  String get ledgerCompleted => 'Completed';

  @override
  String get ledgerReleased => 'Released';

  @override
  String get requestStatusOpen => 'Open';

  @override
  String get requestStatusMatched => 'Matched';

  @override
  String get requestStatusFulfilled => 'Fulfilled';

  @override
  String get requestStatusClosed => 'Closed';

  @override
  String get requestStatusExpired => 'Expired';

  @override
  String get requestsEmpty =>
      'You have no requests yet. Publish your first one.';

  @override
  String get requestsEmptyFilter => 'No requests with this status.';

  @override
  String get homeMyRequests => 'My requests';

  @override
  String get homeNewRequest => 'New request';

  @override
  String get fieldLocked =>
      'This can\'t change while a confirmed match exists.';

  @override
  String fieldQuantityBelowMatched(String matched) {
    return 'Can\'t be less than the matched quantity ($matched).';
  }

  @override
  String get fieldOpenUntilAfterNeededBy =>
      'Must be on or before the needed-by date.';

  @override
  String get fieldWindowAfterNeededBy =>
      'Choose a date on or before the needed-by date.';

  @override
  String get requestExpiredNote =>
      'The open-until date has passed, so this request is expired.';

  @override
  String get requestLockedNote =>
      'A confirmed match exists: item, category and unit can\'t change.';

  @override
  String requestUnnamed(String category) {
    return '$category (no name)';
  }

  @override
  String get homeDescribe => 'Describe your donation';

  @override
  String get homeDrafts => 'My drafts';

  @override
  String get homeAttention => 'Needs attention';

  @override
  String get describeTitle => 'Describe your donation';

  @override
  String get describeLabel => 'Description';

  @override
  String get describeHint =>
      'Write what you\'d like to donate, in Arabic or English. For example: 20 kg rice and 3 boxes of milk expiring 2026-12-01.';

  @override
  String get describePrivacy =>
      'Emails and phone numbers are removed before the text is read automatically. You check every draft before anything is published.';

  @override
  String get describeSend => 'Read my description';

  @override
  String get describeManual => 'Use the manual form instead';

  @override
  String get fieldDescriptionRequired => 'Write a description.';

  @override
  String get fieldDescriptionTooLong => 'At most 1000 characters.';

  @override
  String get extractionTitle => 'Your description';

  @override
  String get extractionProcessing => 'Reading your description…';

  @override
  String get extractionProcessingNote =>
      'You can close the app; we\'ll notify you when it\'s done.';

  @override
  String extractionDraftsFound(String count) {
    return 'Drafts found: $count';
  }

  @override
  String get extractionNoItems => 'No items were found in your description.';

  @override
  String get extractionFailed => 'We couldn\'t read your description.';

  @override
  String get failureAiUnavailable =>
      'The reading service is unavailable right now.';

  @override
  String get failureAiTimeout => 'Reading took too long.';

  @override
  String get failureAiResponseInvalid =>
      'The reading service gave an unusable answer.';

  @override
  String get failureSaveFailed => 'The drafts couldn\'t be saved.';

  @override
  String get failureInterrupted => 'Reading was interrupted.';

  @override
  String get extractionTryAgain => 'Try again';

  @override
  String get extractionDiscard => 'Discard';

  @override
  String get extractionDiscardConfirm =>
      'Discard this description? It will be deleted.';

  @override
  String get extractionDiscarded => 'Description discarded.';

  @override
  String extractionAttempt(String count) {
    return 'Attempt $count';
  }

  @override
  String get moreItemsFound =>
      'Your description had more than 10 items; only the first 10 became drafts. Add the rest with the manual form or a new description.';

  @override
  String get extractionOffers => 'Published offers';

  @override
  String get extractionDrafts => 'Drafts';

  @override
  String get attentionTitle => 'Needs attention';

  @override
  String get attentionEmpty => 'Nothing needs your attention.';

  @override
  String get extractionStatusProcessing => 'Processing';

  @override
  String get extractionStatusFailed => 'Failed';

  @override
  String get extractionStatusNoItems => 'No items found';

  @override
  String get extractionStatusCompleted => 'Completed';

  @override
  String get draftsTitle => 'My drafts';

  @override
  String get draftsEmpty => 'No drafts yet. Describe a donation to get some.';

  @override
  String get draftUntitled => 'Untitled item';

  @override
  String get draftIncomplete => 'Needs details';

  @override
  String get draftReviewTitle => 'Review draft';

  @override
  String get draftOriginal => 'Your description';

  @override
  String get suggestedByAi => 'Suggested by AI';

  @override
  String hintNotStated(String field) {
    return 'The description doesn\'t say the $field. What is it?';
  }

  @override
  String hintAmbiguous(String field) {
    return 'The $field in the description isn\'t clear. What is it exactly?';
  }

  @override
  String get draftSave => 'Save draft';

  @override
  String get draftSaved => 'Draft saved.';

  @override
  String get draftConfirm => 'Confirm and publish';

  @override
  String get draftConfirmMessage =>
      'Publish this draft as an available offer? Charities can then be matched with it.';

  @override
  String get draftConfirmed => 'Offer published.';

  @override
  String get draftDelete => 'Delete draft';

  @override
  String get draftDeleteConfirm => 'Delete this draft?';

  @override
  String get draftDeleted => 'Draft deleted.';

  @override
  String get homeMatches => 'Match proposals';

  @override
  String get homeBrowse => 'Browse available offers';

  @override
  String get adminMatchingSettings => 'Matching settings';

  @override
  String get adminMatches => 'All proposals and matches';

  @override
  String get matchesTitle => 'Match proposals';

  @override
  String get inboxNeedsResponse => 'Needs my response';

  @override
  String get inboxWaiting => 'Waiting';

  @override
  String get inboxConfirmed => 'Confirmed';

  @override
  String get inboxClosed => 'Closed';

  @override
  String get inboxEmptyNeeds => 'Nothing needs your response.';

  @override
  String get inboxEmpty => 'No proposals here.';

  @override
  String get matchStatusPending => 'Proposed';

  @override
  String get matchStatusDonorAccepted => 'Accepted by the donor';

  @override
  String get matchStatusReceiverAccepted => 'Accepted by the charity';

  @override
  String get matchStatusConfirmed => 'Confirmed';

  @override
  String get matchStatusCompleted => 'Completed';

  @override
  String get matchStatusRejected => 'Declined';

  @override
  String get matchStatusExpired => 'Expired';

  @override
  String get matchStatusCancelled => 'Cancelled';

  @override
  String get fitPartial => 'Covers part of the need';

  @override
  String get fitFull => 'Covers the whole need';

  @override
  String get fitOversized => 'More than needed';

  @override
  String get fitDifferentUnit => 'Different unit — not counted';

  @override
  String get sourceAi => 'Item type checked automatically';

  @override
  String get sourceCategoryOnly => 'Same category (no item name to compare)';

  @override
  String get sourceFallback => 'Same category; item type not checked';

  @override
  String get cancelOfferEdited => 'The offer was edited';

  @override
  String get cancelOfferCancelled => 'The offer was cancelled';

  @override
  String get cancelOfferExpired => 'The offer expired';

  @override
  String get cancelRequestEdited => 'The request was edited';

  @override
  String get cancelRequestClosed => 'The request was closed';

  @override
  String get cancelRequestExpired => 'The request expired';

  @override
  String get cancelAccountRestricted =>
      'An organization is no longer available';

  @override
  String get cancelCompetingOfferMatched =>
      'The offer was matched with another request';

  @override
  String get cancelRequestFullyCovered => 'The request is fully covered';

  @override
  String get cancelCollectionWindowEnded => 'The collection times ended';

  @override
  String get cancelByDonor => 'Cancelled by the donor';

  @override
  String get cancelByAdmin => 'Cancelled by an administrator';

  @override
  String timeLeftHours(String hours, String minutes) {
    return '$hours h $minutes min left';
  }

  @override
  String timeLeftMinutes(String minutes) {
    return '$minutes min left';
  }

  @override
  String get timeLeftUnderMinute => 'Less than a minute left';

  @override
  String get closesByWindows => 'Closes when the collection times end';

  @override
  String get closesByExpiry => 'Closes when the response time ends';

  @override
  String distanceKm(String km) {
    return 'About $km km';
  }

  @override
  String get distanceUnder1 => 'Less than 1 km';

  @override
  String matchScore(String score) {
    return 'Score $score';
  }

  @override
  String get scoreTitle => 'How the score was calculated';

  @override
  String get compSuitability => 'Item type';

  @override
  String get compQuantity => 'Quantity';

  @override
  String get compLocation => 'Distance';

  @override
  String get compAvailability => 'Collection times';

  @override
  String get compUrgency => 'Urgency';

  @override
  String get colValue => 'Value';

  @override
  String get colWeight => 'Weight';

  @override
  String get colPoints => 'Points';

  @override
  String get scoreTotal => 'Total';

  @override
  String get explanationTitle => 'Why this match';

  @override
  String explainTemplate(String score, String fit, String best, String worst) {
    return '$score out of 100. $fit. Strongest factor: $best. Weakest factor: $worst.';
  }

  @override
  String get currentFitTitle => 'Right now';

  @override
  String currentFitText(String remaining, String count, String unit) {
    return 'Still needed: $remaining $unit · would count: $count $unit';
  }

  @override
  String get matchOfferSection => 'Offer';

  @override
  String get matchRequestSection => 'Request';

  @override
  String get matchCounterparty => 'Organization';

  @override
  String get matchLocationSection => 'Address and location';

  @override
  String get matchHistory => 'History';

  @override
  String get matchPrivacyNote =>
      'The address, location and contacts are shown once both organizations accept.';

  @override
  String get matchAccept => 'Accept';

  @override
  String get matchReject => 'Decline';

  @override
  String get acceptConfirmMessage =>
      'Accept this match? An acceptance can\'t be withdrawn.';

  @override
  String get acceptedWaiting => 'Accepted. Waiting for the other organization.';

  @override
  String get matchConfirmedToast => 'Match confirmed.';

  @override
  String get rejectMessage =>
      'Decline this match? It won\'t be proposed again.';

  @override
  String get rejectReasonLabel => 'Reason (optional)';

  @override
  String get rejectedToast => 'Match declined.';

  @override
  String reasonShown(String reason) {
    return 'Reason: $reason';
  }

  @override
  String countedLabel(String qty, String unit) {
    return 'Counted: $qty $unit';
  }

  @override
  String get waitingOther => 'Waiting for the other organization';

  @override
  String get rankedTitleOffer => 'Proposals for this offer';

  @override
  String get rankedTitleRequest => 'Proposals for this request';

  @override
  String get rankedEmpty => 'No proposals yet.';

  @override
  String get seeProposals => 'See proposals';

  @override
  String get browseTitle => 'Available offers';

  @override
  String get browseEmpty => 'No available offers right now.';

  @override
  String get browseHasProposal => 'You have a proposal for this offer';

  @override
  String get browseOpenProposal => 'Open my proposal';

  @override
  String get noRatingsYet => 'No ratings yet';

  @override
  String get browseInfo =>
      'Offers can\'t be requested directly: the system proposes matches with your requests.';

  @override
  String get browseFeatured => 'Featured';

  @override
  String get tagVerified => 'Verified';

  @override
  String get settingsWeights => 'Weights (total 100)';

  @override
  String settingsWeightsTotal(String total) {
    return 'Total: $total';
  }

  @override
  String get settingsNear => 'Near distance (km)';

  @override
  String get settingsMax => 'Maximum distance (km)';

  @override
  String get settingsOverlap => 'Minimum handoff overlap (minutes)';

  @override
  String get settingsMinScore => 'Minimum match score';

  @override
  String get settingsResponse => 'Response window (hours)';

  @override
  String get settingsSave => 'Save settings';

  @override
  String get settingsSaved => 'Settings saved.';

  @override
  String get settingsHistory => 'Change history';

  @override
  String get settingsHistoryEmpty => 'No changes yet.';

  @override
  String get settingsNote =>
      'Changes apply to matching runs that start afterwards and to new proposals only.';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String settingChangeLine(String field, String from, String to) {
    return '$field: $from → $to';
  }

  @override
  String get fieldWeightsTotal => 'The weights must total 100.';

  @override
  String get fieldDistanceOrder =>
      'The near distance must be less than the maximum.';

  @override
  String get fieldWholeNumber => 'Enter a whole number.';

  @override
  String get adminMatchesTitle => 'All proposals and matches';

  @override
  String get adminMatchesEmpty => 'No proposals or matches.';

  @override
  String get adminAiReason => 'AI reason';

  @override
  String get adminSource => 'Item-type check';

  @override
  String get adminExplanationAi => 'Explanation written automatically';

  @override
  String get adminExplanationTemplate => 'Explanation from the template';

  @override
  String adminMinScore(String score) {
    return 'Minimum score used: $score';
  }

  @override
  String adminDistance(String km) {
    return 'Distance: $km km';
  }

  @override
  String adminBestOverlap(String value) {
    return 'Best overlap: $value';
  }

  @override
  String get adminDonor => 'Donor';

  @override
  String get adminReceiver => 'Charity';

  @override
  String get adminPickup => 'Pickup address';

  @override
  String get adminRequestAddress => 'Charity address';

  @override
  String get adminReadOnly =>
      'Administrators can read proposals but can\'t accept, decline or cancel them.';

  @override
  String get errorAlreadyResponded => 'You\'ve already responded to this.';

  @override
  String get errorCounterpartyUnavailable =>
      'The other organization is no longer available.';

  @override
  String get errorOfferUnavailable => 'The offer is no longer available.';

  @override
  String get errorSettingsChanged =>
      'The settings were changed by someone else. Reload and try again.';

  @override
  String get homeDonations => 'My active donations';

  @override
  String get donationsTitle => 'My donations';

  @override
  String get donationViewActive => 'Active';

  @override
  String get donationViewCompleted => 'Completed';

  @override
  String get donationViewCancelled => 'Cancelled';

  @override
  String get donationsEmpty => 'No donations here.';

  @override
  String get donationTitle => 'Donation';

  @override
  String get openDonation => 'Open the donation page';

  @override
  String donationWith(String name) {
    return 'With $name';
  }

  @override
  String get donationLocations => 'Addresses';

  @override
  String get pickupLocation => 'Pickup';

  @override
  String get charityLocation => 'Charity';

  @override
  String get arrangementTitle => 'Collection arrangement';

  @override
  String get arrangementNone =>
      'No arrangement yet. Either side can propose one.';

  @override
  String get arrangementProposedByMe =>
      'You proposed — waiting for the other side.';

  @override
  String get arrangementProposedByOther => 'The other side proposed:';

  @override
  String get arrangementAgreed => 'Agreed';

  @override
  String get arrangementRejected => 'The last proposal was rejected.';

  @override
  String get arrangementLastAgreed =>
      'Last agreed (still in force until a new one is agreed):';

  @override
  String get methodDonorDelivers => 'Donor delivers';

  @override
  String get methodCharityCollects => 'Charity collects';

  @override
  String get methodOther => 'Other';

  @override
  String get arrangementMethod => 'Transport';

  @override
  String get arrangementDate => 'Date';

  @override
  String get arrangementTime => 'Start time';

  @override
  String get arrangementLocation => 'Location';

  @override
  String get arrangementNotes => 'Notes (vehicle, access)';

  @override
  String get arrangementPropose => 'Propose';

  @override
  String get arrangementCounter => 'Propose something else';

  @override
  String get arrangementChange => 'Change the arrangement';

  @override
  String get arrangementAccept => 'Accept';

  @override
  String get arrangementReject => 'Reject';

  @override
  String get arrangementSent => 'Proposal sent.';

  @override
  String get arrangementAcceptedToast => 'Arrangement agreed.';

  @override
  String get arrangementRejectedToast => 'Proposal rejected.';

  @override
  String get arrangementRejectReason => 'Reason (optional)';

  @override
  String get arrangementChangeNote =>
      'Changing it sends it back for the other side to accept.';

  @override
  String get fieldExpiredFood =>
      'For food, the date can\'t be after the expiry date.';

  @override
  String get contactsTitle => 'Handoff contacts';

  @override
  String get myContact => 'My contact';

  @override
  String get otherContact => 'Their contact';

  @override
  String get contactNone => 'Not set';

  @override
  String get contactName => 'Name';

  @override
  String get contactPhone => 'Phone';

  @override
  String get contactEdit => 'Edit my contact';

  @override
  String get contactSave => 'Save contact';

  @override
  String get contactSaved => 'Contact saved.';

  @override
  String get contactHint =>
      'Who will hand over or receive — a driver can be entered here.';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get reportType => 'Problem';

  @override
  String get problemNoShow => 'No-show';

  @override
  String get problemItemMismatch => 'Item mismatch';

  @override
  String get problemQuality => 'Quality issue';

  @override
  String get problemConduct => 'Conduct';

  @override
  String get problemOther => 'Other';

  @override
  String get reportDescription => 'What happened? (10–1000 characters)';

  @override
  String get reportSend => 'Send report';

  @override
  String get reportReceived =>
      'Report received. An administrator will look into it.';

  @override
  String get reportOpen => 'Your report is open.';

  @override
  String get conversationTitle => 'Conversation';

  @override
  String get conversationEmpty => 'No messages yet.';

  @override
  String get conversationClosed => 'This conversation is read-only now.';

  @override
  String get conversationNoAccess =>
      'Administrators can read this conversation only with an open report or while Under Review.';

  @override
  String get messageHint => 'Write a message';

  @override
  String get messageSend => 'Send';

  @override
  String get administrator => 'Administrator';

  @override
  String get donationTimeline => 'History';

  @override
  String get errorArrangementChanged =>
      'The arrangement changed meanwhile. Reload and try again.';

  @override
  String get errorHandoffContactRequired =>
      'Add your handoff contact before accepting.';

  @override
  String get errorAlreadyExists => 'You already have an open report here.';

  @override
  String get handoffTitle => 'Handoff confirmation';

  @override
  String get handoffWaitAgreed =>
      'You can confirm once the arrangement is agreed.';

  @override
  String get handoffHandedOver => 'Handed over';

  @override
  String get handoffReceived => 'Received';

  @override
  String get handoffDidNotHappen => 'Did not happen';

  @override
  String handoffMine(String answer) {
    return 'My answer: $answer';
  }

  @override
  String handoffTheirs(String answer) {
    return 'Their answer: $answer';
  }

  @override
  String get handoffTheirsNone => 'They haven\'t confirmed yet.';

  @override
  String handoffReceivedQty(String qty, String unit) {
    return 'Received $qty $unit';
  }

  @override
  String handoffReceivedLabel(String unit) {
    return 'Received quantity ($unit)';
  }

  @override
  String get handoffNoteLabel => 'Note (required if the quantity differs)';

  @override
  String get handoffReasonLabel => 'What happened? (required)';

  @override
  String get handoffConfirmHandedOver =>
      'Confirm that you handed over the donation? This can\'t be changed.';

  @override
  String get handoffDone => 'Thank you — your answer is saved.';

  @override
  String get fieldNoteRequiredDiffers =>
      'Add a note: the quantity differs from the offer.';

  @override
  String get fieldReceivedRange =>
      'More than 0 and at most the offered quantity.';

  @override
  String get outcomeCompleted => 'Completed';

  @override
  String get outcomeFailed => 'Failed collection';

  @override
  String get outcomeCancelled => 'Cancelled';

  @override
  String outcomeLine(String outcome) {
    return 'Outcome: $outcome';
  }

  @override
  String get underReviewBanner => 'Under review by an administrator';

  @override
  String underReviewSince(String date, String hours) {
    return 'Since $date · $hours h';
  }

  @override
  String underReviewDeadline(String date) {
    return 'Review deadline: $date';
  }

  @override
  String get routeConfirmationTimeout => 'A confirmation is missing';

  @override
  String get routeDidNotHappen => 'Reported as not happened';

  @override
  String get routeConflict => 'The answers conflict';

  @override
  String get routeNoConfirmation => 'No confirmation after the agreed time';

  @override
  String get routeNoArrangement => 'No arrangement was agreed';

  @override
  String get routeAdminReport => 'Opened from a problem report';

  @override
  String get underReviewNote =>
      'Only messages and the missing confirmation are possible now.';

  @override
  String get adminActions => 'Administrator actions';

  @override
  String get adminMoveUnderReview => 'Move to Under Review';

  @override
  String get adminExtend => 'Extend 48 h';

  @override
  String get adminComplete => 'Mark completed';

  @override
  String get adminCancel => 'Mark cancelled (failed collection)';

  @override
  String get adminReasonLabel => 'Reason (required)';

  @override
  String get adminActionDone => 'Done.';

  @override
  String get underReviewListTitle => 'Under Review';

  @override
  String get underReviewEmpty => 'Nothing is under review.';

  @override
  String underReviewAge(String hours) {
    return '$hours h under review';
  }

  @override
  String get errorNoOpenReport =>
      'There is no open problem report on this donation.';

  @override
  String get historyTitle => 'Donation history';

  @override
  String get historyAllCategories => 'All categories';

  @override
  String historyFrom(String date) {
    return 'From $date';
  }

  @override
  String historyTo(String date) {
    return 'To $date';
  }

  @override
  String get historyAnyFrom => 'From date';

  @override
  String get historyAnyTo => 'To date';

  @override
  String get historyClearDates => 'Clear dates';

  @override
  String get historyNewest => 'Newest first';

  @override
  String get historyOldest => 'Oldest first';

  @override
  String get historyEmptyFiltered => 'No donations match these filters.';

  @override
  String historyConfirmedOn(String date) {
    return 'Confirmed $date';
  }

  @override
  String get timelineTitle => 'Timeline';

  @override
  String get timelineOpen => 'Open the timeline';

  @override
  String get timelineEmpty => 'Nothing recorded yet.';

  @override
  String get timelineSourceMatch => 'Match';

  @override
  String get timelineSourceOffer => 'Offer';

  @override
  String get timelineSourceArrangement => 'Arrangement';

  @override
  String get timelineSourceConfirmation => 'Confirmation';

  @override
  String get timelineSourceOutcome => 'Outcome';

  @override
  String get homeImpact => 'My impact';

  @override
  String get impactTitle => 'My impact';

  @override
  String get overviewTitle => 'Platform overview';

  @override
  String get factorsTitle => 'Impact factors';

  @override
  String impactPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String get impactLastMonth => 'Last month';

  @override
  String get impactThisMonth => 'This month';

  @override
  String get impactPickPeriod => 'Choose dates';

  @override
  String get impactConfirmed => 'Confirmed';

  @override
  String get impactCompleted => 'Completed';

  @override
  String get impactCancelled => 'Cancelled';

  @override
  String get impactVerified => 'Verified totals';

  @override
  String get impactVerifiedNote =>
      'From completed donations: the quantity the charity received.';

  @override
  String get impactEstimated => 'Estimates';

  @override
  String get impactNoEstimates =>
      'No estimates: the needed factors aren\'t set.';

  @override
  String get impactNothing => 'No completed donations in this period.';

  @override
  String get labelVerified => 'Verified';

  @override
  String get labelEstimated => 'Estimated';

  @override
  String get metricMeals => 'Meals';

  @override
  String get metricWaste => 'Food waste avoided';

  @override
  String get metricCo2 => 'CO₂ avoided';

  @override
  String get metricEstimatedKg => 'Estimated weight';

  @override
  String impactFormula(String formula) {
    return 'Formula: $formula';
  }

  @override
  String impactFactorLine(
    String kind,
    String value,
    String unit,
    String source,
    String date,
  ) {
    return '$kind = $value $unit · $source · from $date';
  }

  @override
  String get formulaMeals => 'food kg ÷ kg per meal';

  @override
  String get formulaWaste => 'food kg × waste factor for the category';

  @override
  String get formulaCo2 => 'food kg × CO₂ factor for the category';

  @override
  String get formulaEstimatedKg =>
      'pieces or boxes × average kg for the category';

  @override
  String get exportPdf => 'Export PDF';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get exportPreparing => 'Preparing the report…';

  @override
  String get exportFailed => 'The report couldn\'t be generated. Try again.';

  @override
  String get reportsTitle => 'My reports';

  @override
  String get reportsEmpty => 'No reports yet.';

  @override
  String get reportShare => 'Share';

  @override
  String get overviewAccounts => 'Accounts by type and status';

  @override
  String get overviewAvailableOffers => 'Available offers';

  @override
  String get overviewActiveRequests => 'Active requests';

  @override
  String get overviewCompletionRate => 'Completion rate';

  @override
  String get overviewNoRate => 'No donations confirmed in this period';

  @override
  String get factorAdd => 'Add a factor version';

  @override
  String get factorKind => 'Kind';

  @override
  String get factorName => 'Name';

  @override
  String get factorValue => 'Value (> 0)';

  @override
  String get factorUnit => 'Unit';

  @override
  String get factorSource => 'Source';

  @override
  String factorEffective(String date) {
    return 'Effective from $date';
  }

  @override
  String get factorSaved => 'Factor saved.';

  @override
  String get factorsEmpty => 'No factors.';

  @override
  String get factorKindMeal => 'Kilograms per meal';

  @override
  String get factorKindWaste => 'Waste avoided per kg';

  @override
  String get factorKindCo2 => 'CO₂ avoided per kg';

  @override
  String get factorKindPiece => 'Average kg per piece';

  @override
  String get factorKindBox => 'Average kg per box';

  @override
  String get reviewAction => 'Review';

  @override
  String get reviewTitle => 'Review the donation';

  @override
  String reviewOf(String name) {
    return 'Your review of $name';
  }

  @override
  String get reviewFinal =>
      'A review can\'t be edited or deleted after you send it.';

  @override
  String get ratingOverall => 'Overall';

  @override
  String get ratingQuality => 'Quality';

  @override
  String get ratingCondition => 'Condition';

  @override
  String get ratingFreshness => 'Freshness';

  @override
  String get ratingCommunication => 'Communication';

  @override
  String get ratingCoordination => 'Coordination';

  @override
  String get ratingPunctuality => 'Punctuality';

  @override
  String ratingValue(String value) {
    return '$value of 5';
  }

  @override
  String get ratingRequired => 'Choose a rating from 1 to 5.';

  @override
  String get quantityMatchedQuestion =>
      'Did the received quantity match the agreed quantity?';

  @override
  String quantityMatchedPrefill(String received, String offered) {
    return 'Filled in from the quantity you confirmed: $received of $offered.';
  }

  @override
  String get quantityMatchedYes => 'Quantity matched';

  @override
  String get quantityMatchedNo => 'Quantity didn\'t match';

  @override
  String get reviewComment => 'Comment (optional)';

  @override
  String get reviewSubmit => 'Send review';

  @override
  String get reviewSent => 'Thank you. Your review is published.';

  @override
  String get reviewsTitle => 'Reviews';

  @override
  String get noReviews => 'No reviews yet.';

  @override
  String get reviewReport => 'Report';

  @override
  String get reviewReportReason => 'Why are you reporting this review?';

  @override
  String get reviewReported => 'Thank you. An administrator will look at it.';

  @override
  String get reviewRemovedLabel => 'Removed by an administrator';

  @override
  String get reviewReportsTitle => 'Reported reviews';

  @override
  String get noReviewReports => 'No reported reviews.';

  @override
  String get reportStatusOpen => 'Open';

  @override
  String get reportStatusInvestigation => 'Under investigation';

  @override
  String get reportStatusResolved => 'Resolved';

  @override
  String reportedBy(String name) {
    return 'Reported by $name';
  }

  @override
  String get reviewReportDetail => 'Reported review';

  @override
  String reviewFromTo(String reviewer, String reviewee) {
    return '$reviewer → $reviewee';
  }

  @override
  String get reviewKeep => 'Keep';

  @override
  String get reviewRemove => 'Remove';

  @override
  String get moderationReason => 'Reason for your decision';

  @override
  String get reviewKept => 'The review was kept.';

  @override
  String get reviewRemovedToast => 'The review was removed.';

  @override
  String resolutionLabel(String text) {
    return 'Decision: $text';
  }

  @override
  String get viewProfile => 'View profile';

  @override
  String get loadMore => 'Show more';

  @override
  String get topDonorsTitle => 'Top donors';

  @override
  String get periodMonth => 'Month';

  @override
  String get periodQuarter => 'Quarter';

  @override
  String get periodYear => 'Year';

  @override
  String get periodCustom => 'Custom';

  @override
  String rankingScore(String score) {
    return 'Score $score';
  }

  @override
  String rankingCompleted(String count) {
    return '$count completed donations';
  }

  @override
  String rankingKg(String kg) {
    return 'About $kg kg (estimated)';
  }

  @override
  String rankingConsistency(String percent) {
    return 'Donated in $percent% of weeks';
  }

  @override
  String rankingCharities(String count) {
    return '$count charities served';
  }

  @override
  String rankingRating(String value) {
    return 'Rating $value of 5';
  }

  @override
  String get rankingHow =>
      'The score combines completed donations, estimated kilograms, weekly consistency and rating. Sponsored placements never count.';

  @override
  String get rankingEmpty => 'No completed donations in this period.';

  @override
  String get placementFeatured => 'Featured';

  @override
  String get placementSponsored => 'Sponsored';

  @override
  String get placementsTitle => 'Placements';

  @override
  String get placementsHome => 'Featured organizations';

  @override
  String get placementNew => 'New placement';

  @override
  String get placementEdit => 'Edit placement';

  @override
  String get placementOrg => 'Organization';

  @override
  String get placementChooseOrg => 'Choose an organization';

  @override
  String get placementLabelField => 'Label';

  @override
  String get placementStart => 'Start date';

  @override
  String get placementEnd => 'End date';

  @override
  String get placementSaved => 'Placement saved.';

  @override
  String get placementRemove => 'Remove placement';

  @override
  String get placementRemoveConfirm =>
      'Remove this placement? It stops showing at once.';

  @override
  String get placementRemoved => 'Placement removed.';

  @override
  String get placementShowingNow => 'Showing now';

  @override
  String get placementScheduled => 'Scheduled';

  @override
  String get placementEnded => 'Ended';

  @override
  String get placementIncludeEnded => 'Show ended';

  @override
  String get placementsEmpty => 'No placements.';

  @override
  String get placementNote =>
      'Only a few placements can show at the same time. No payment is involved.';

  @override
  String get placementFeaturedDonorsOnly =>
      'Featured is for Donators; use Sponsored for other organizations.';

  @override
  String get suggestionsTitle => 'Suggested: last month\'s top donors';

  @override
  String get suggestionFeature => 'Feature';

  @override
  String get noSuggestions =>
      'No suggestions: no completed donations last month.';

  @override
  String get errorLimitReached =>
      'The maximum number of placements is already reached on some of these days.';

  @override
  String get errorPlacementChanged =>
      'This placement was changed by someone else. Review it and try again.';

  @override
  String get fieldDateNotPast => 'Choose today or a later date.';

  @override
  String get tagsTitle => 'Tags';

  @override
  String get tagRecommendationsTitle => 'Tag recommendations';

  @override
  String get noTagRecommendations => 'No recommendations waiting.';

  @override
  String tagRecAdd(String tag) {
    return 'Recommended: add $tag';
  }

  @override
  String tagRecRemove(String tag) {
    return 'Recommended: remove $tag';
  }

  @override
  String get tagApprove => 'Approve';

  @override
  String get tagDismiss => 'Dismiss';

  @override
  String get tagApproved => 'Recommendation approved.';

  @override
  String get tagDismissed => 'Recommendation dismissed.';

  @override
  String get tagModeAutomatic => 'Automatic';

  @override
  String get tagModeRecommended => 'Recommended to administrators';

  @override
  String get tagModeDerived => 'Derived from approval';

  @override
  String get tagGroupQuality => 'Quality';

  @override
  String get tagGroupContribution => 'Contribution';

  @override
  String get tagEdit => 'Edit tag';

  @override
  String get criterionMinAverage => 'Minimum average rating';

  @override
  String get criterionMinReviews => 'Minimum visible reviews';

  @override
  String get criterionMinCompleted => 'Minimum completed donations';

  @override
  String get criterionTopN => 'Top N of the last completed quarter';

  @override
  String get tagNextReassessment => 'Changes apply at the next reassessment.';

  @override
  String get tagSaved => 'Tag saved.';

  @override
  String get tagRevoke => 'Revoke';

  @override
  String get tagRevokeReason => 'Reason for revoking';

  @override
  String get tagRevoked =>
      'Tag revoked. It won\'t be given automatically until you re-enable it.';

  @override
  String get tagReEnable => 'Re-enable';

  @override
  String get tagReEnabled => 'Automatic assignment re-enabled.';

  @override
  String get tagNotShown => 'Not shown';

  @override
  String get tagShown => 'Shown';

  @override
  String get errorTagChanged =>
      'This tag was changed by someone else. Review it and try again.';

  @override
  String get homeOpportunities => 'Volunteer opportunities';

  @override
  String get homeFindOpportunities => 'Find volunteer opportunities';

  @override
  String get homeMyApplications => 'My applications';

  @override
  String get oppNew => 'New opportunity';

  @override
  String get oppEdit => 'Edit opportunity';

  @override
  String get oppTitleField => 'Title';

  @override
  String get oppActivity => 'Activity';

  @override
  String get oppResponsibilities => 'Responsibilities';

  @override
  String get oppNeeded => 'Volunteers needed';

  @override
  String get oppAddress => 'Location';

  @override
  String get oppPickOnMap => 'Pick on map';

  @override
  String get oppDate => 'Date';

  @override
  String get oppStart => 'Start time';

  @override
  String get oppEnd => 'End time';

  @override
  String get oppSkills => 'Required skills (optional)';

  @override
  String get oppMinAge => 'Minimum age (optional)';

  @override
  String get oppPublish => 'Publish';

  @override
  String get oppSaved => 'Opportunity saved.';

  @override
  String get oppStatusOpen => 'Open';

  @override
  String get oppStatusFilled => 'Filled';

  @override
  String get oppStatusCompleted => 'Completed';

  @override
  String get oppStatusCancelled => 'Cancelled';

  @override
  String oppWhen(String date, String start, String end) {
    return '$date · $start–$end';
  }

  @override
  String oppSpots(String accepted, String needed) {
    return '$accepted of $needed volunteers';
  }

  @override
  String oppMinAgeLine(String age) {
    return 'Minimum age $age';
  }

  @override
  String oppSkillsLine(String skills) {
    return 'Skills: $skills';
  }

  @override
  String get oppEmpty => 'No opportunities.';

  @override
  String get oppBrowseEmpty => 'No open opportunities match.';

  @override
  String get oppSearch => 'Search';

  @override
  String oppWithinKm(String km) {
    return 'Within $km km';
  }

  @override
  String get oppAnyDistance => 'Any distance';

  @override
  String get oppCancel => 'Cancel opportunity';

  @override
  String get oppCancelReason => 'Reason for cancelling';

  @override
  String get oppCancelled => 'Opportunity cancelled.';

  @override
  String get oppComplete => 'Record attendance and complete';

  @override
  String oppAttended(String max) {
    return 'Attended ($max offered)';
  }

  @override
  String get oppCompleted => 'Opportunity completed.';

  @override
  String get oppApplications => 'Applications';

  @override
  String get oppNoApplications => 'No applications yet.';

  @override
  String get appAccept => 'Accept';

  @override
  String get appReject => 'Reject';

  @override
  String get appRejectReason => 'Reason (optional)';

  @override
  String get appOverCapacity =>
      'Accepting this application goes over the number needed. Accept anyway?';

  @override
  String get appAccepted => 'Application accepted.';

  @override
  String get appRejected => 'Application rejected.';

  @override
  String get appStatusPending => 'Pending';

  @override
  String get appStatusAccepted => 'Accepted';

  @override
  String get appStatusRejected => 'Rejected';

  @override
  String get appStatusWithdrawn => 'Withdrawn';

  @override
  String get appStatusCancelled => 'Cancelled';

  @override
  String get appStatusClosed => 'Closed';

  @override
  String appParticipants(String count) {
    return '$count participants';
  }

  @override
  String get appApply => 'Apply';

  @override
  String get appCount => 'Number of participants';

  @override
  String get appNote => 'Note (optional)';

  @override
  String get appContactName => 'Contact name';

  @override
  String get appContactPhone => 'Contact phone';

  @override
  String get appDeclaration =>
      'I confirm that the participants meet the required skills and minimum age, and that we hold any consents they need.';

  @override
  String get appSent => 'Application sent.';

  @override
  String get appWithdraw => 'Withdraw';

  @override
  String get appWithdrawConfirm => 'Withdraw this application?';

  @override
  String get appWithdrawn => 'Application withdrawn.';

  @override
  String appContact(String name, String phone) {
    return 'Contact: $name · $phone';
  }

  @override
  String appAttendedLine(String count) {
    return 'Attended: $count';
  }

  @override
  String appMine(String status) {
    return 'Your application: $status';
  }

  @override
  String get appNone => 'No applications.';

  @override
  String get errorParticipantsBelowMinimum =>
      'Independent volunteers need at least 5 participants.';

  @override
  String get errorConfirmationRequired => 'Please confirm to continue.';

  @override
  String get errorOpportunityChanged =>
      'This opportunity was changed. Review it and try again.';

  @override
  String get amHomeTitle => 'Administrator home';

  @override
  String get amPendingRegistrations => 'Pending registrations';

  @override
  String get amPendingChanges => 'Pending profile changes';

  @override
  String get amUnresolvedReports => 'Unresolved reports';

  @override
  String get amActiveDonations => 'Active donations';

  @override
  String get amPendingTagRecs => 'Tag recommendations waiting';

  @override
  String get amRecentActions => 'Recent administrator actions';

  @override
  String get amSearchOrgs => 'Search organizations';

  @override
  String get amSearchHint => 'Name (Arabic or English)';

  @override
  String get amNoResults => 'No organizations found.';

  @override
  String get amReportsTitle => 'Reports';

  @override
  String get amReportTypeDonation => 'Donation';

  @override
  String get amReportTypeReview => 'Review';

  @override
  String get amReportDetail => 'Report';

  @override
  String get amNotes => 'Internal notes';

  @override
  String get amAddNote => 'Add note';

  @override
  String get amNoteAdded => 'Note added.';

  @override
  String get amInvestigate => 'Start investigating';

  @override
  String get amInvestigating => 'The report is under investigation.';

  @override
  String get amResolve => 'Resolve';

  @override
  String get amResolutionText => 'Resolution (sent to both sides)';

  @override
  String get amResolved => 'Report resolved.';

  @override
  String get amOpenDonation => 'Open the donation';

  @override
  String get amModerateReview => 'Keep or remove the review';

  @override
  String get amParties => 'Parties';

  @override
  String get amActionLogTitle => 'Administrator action log';

  @override
  String get amActionFilter => 'Action';

  @override
  String get amNoActions => 'No actions.';

  @override
  String get amMonitoringTitle => 'Monitoring';

  @override
  String get amAccountsActive => 'Active accounts (logged in at least once)';

  @override
  String get amNewRegistrations => 'New registrations';

  @override
  String get amOffersCreated => 'Offers created';

  @override
  String get amRequestsCreated => 'Requests created';

  @override
  String get amDonationsConfirmed => 'Donations confirmed';

  @override
  String get amDonationsCompleted => 'Donations completed';

  @override
  String get amCompletionRate => 'Completion rate';

  @override
  String get amSettingsTitle => 'Settings';

  @override
  String get amSettingsSaved => 'Settings saved.';

  @override
  String get amSettingsHistory => 'Change history';

  @override
  String get amFixedValues =>
      'Fixed: 5 failed logins lock an account; sessions end after 30 idle minutes; independent volunteers need 5 participants.';

  @override
  String get amAppliesNew => 'Changes apply to records created afterwards.';

  @override
  String get amWeightsTotal => 'The four weights must total 100.';

  @override
  String amChangeLine(String field, String old, String value) {
    return '$field: $old → $value';
  }

  @override
  String get setLockout => 'Lockout duration (minutes)';

  @override
  String get setResetLink => 'Password-reset link validity (minutes)';

  @override
  String get setReminderFirst => 'First collection reminder (hours before)';

  @override
  String get setReminderSecond => 'Second collection reminder (hours before)';

  @override
  String get setConfirmationReminder => 'Second-confirmation reminder (hours)';

  @override
  String get setUnderReviewLimit => 'Under Review limit (hours)';

  @override
  String get setNoConfirmation =>
      'No-confirmation limit after the agreed time (hours)';

  @override
  String get setNoArrangement =>
      'No-arrangement limit after confirmation (hours)';

  @override
  String get setHighlight => 'Highlight Under Review after (days)';

  @override
  String get setTopN => 'Top contributors N';

  @override
  String get setWeightCompleted => 'Ranking weight: completed donations';

  @override
  String get setWeightKg => 'Ranking weight: estimated kg';

  @override
  String get setWeightConsistency => 'Ranking weight: consistency';

  @override
  String get setWeightRating => 'Ranking weight: rating';

  @override
  String get setMaxPlacements => 'Maximum active placements';

  @override
  String get setSchedule => 'Tag reassessment';

  @override
  String get scheduleDaily => 'Daily';

  @override
  String get scheduleWeekly => 'Weekly';

  @override
  String get scheduleMonthly => 'Monthly';

  @override
  String get demoAccountsTitle => 'Demo accounts';

  @override
  String get demoAccountsHint =>
      'Sample data only. Tap an account to enter it; reload the page to start again.';

  @override
  String get demoAccountVolunteerGroup => 'Volunteer group';
}
