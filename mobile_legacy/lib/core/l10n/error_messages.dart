import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../api/api_exception.dart';
import 'digits.dart';

/// Backend error code -> the user's-language message (SR-05, NFR-USAB-03, module 2.1 §5).
/// [lockedUntil] fills ACCOUNT_LOCKED's time; [types] fills FILE_TYPE_NOT_ALLOWED.
String errorMessage(AppLocalizations l, String code, {DateTime? lockedUntil, String types = 'PDF, JPG, PNG'}) => switch (code) {
  'INVALID_CREDENTIALS' => l.errorInvalidCredentials,
  'ACCOUNT_LOCKED' =>
    lockedUntil == null ? l.errorAccountLocked : l.errorAccountLockedUntil(normalizeDigits(DateFormat.Hm().format(lockedUntil.toLocal()))),
  'ACCOUNT_SUSPENDED' => l.errorAccountSuspended,
  'ACCOUNT_DEACTIVATED' => l.errorAccountDeactivated,
  'SESSION_EXPIRED' => l.errorSessionExpired,
  'UNAUTHENTICATED' => l.errorUnauthenticated,
  'ACCOUNT_NOT_APPROVED' => l.errorAccountNotApproved,
  'FORBIDDEN' => l.errorForbidden,
  'NOT_FOUND' => l.errorNotFound,
  'INVALID_STATUS' => l.errorInvalidStatus,
  'VALIDATION_ERROR' => l.errorValidation,
  'FILE_TOO_LARGE' => l.errorFileTooLarge,
  'FILE_TYPE_NOT_ALLOWED' => l.errorFileTypeNotAllowed(types),
  'SERVER_ERROR' => l.errorServer,
  'SERVICE_UNAVAILABLE' => l.errorServiceUnavailable,
  'EMAIL_TAKEN' => l.errorEmailTaken,
  'INVALID_OR_EXPIRED_TOKEN' => l.errorInvalidOrExpiredToken,
  'CHANGE_REQUEST_PENDING' => l.errorChangeRequestPending,
  'USE_CHANGE_REQUEST' => l.errorUseChangeRequest,
  'FIELD_NOT_EDITABLE' => l.errorFieldNotEditable,
  'NOT_EDITABLE_IN_STATUS' => l.errorNotEditableInStatus,
  'RATE_LIMITED' => l.errorRateLimited,
  'OFFER_CHANGED' => l.errorOfferChanged,
  'PHOTO_LIMIT_REACHED' => l.errorPhotoLimit,
  'REQUEST_CHANGED' => l.errorRequestChanged,
  'REQUEST_UNAVAILABLE' => l.errorRequestUnavailable,
  'ALREADY_RESPONDED' => l.errorAlreadyResponded,
  'COUNTERPARTY_UNAVAILABLE' => l.errorCounterpartyUnavailable,
  'OFFER_UNAVAILABLE' => l.errorOfferUnavailable,
  'SETTINGS_CHANGED' => l.errorSettingsChanged,
  'ARRANGEMENT_CHANGED' => l.errorArrangementChanged,
  'LIMIT_REACHED' => l.errorLimitReached,
  'PLACEMENT_CHANGED' => l.errorPlacementChanged,
  'TAG_CHANGED' => l.errorTagChanged,
  'PARTICIPANTS_BELOW_MINIMUM' => l.errorParticipantsBelowMinimum,
  'CONFIRMATION_REQUIRED' => l.errorConfirmationRequired,
  'OPPORTUNITY_CHANGED' => l.errorOpportunityChanged,
  'HANDOFF_CONTACT_REQUIRED' => l.errorHandoffContactRequired,
  'ALREADY_EXISTS' => l.errorAlreadyExists,
  'NO_OPEN_REPORT' => l.errorNoOpenReport,
  ApiException.networkError => l.errorNetwork,
  _ => l.errorUnknown,
};

/// The message for an [ApiException], including its lock time.
String apiErrorMessage(AppLocalizations l, ApiException e) => errorMessage(l, e.code, lockedUntil: e.lockedUntil);

/// Field code -> message shown under the field (module 2.1 §5 message catalogue).
/// [min]/[max] fill LENGTH_INVALID; a [min] of 0 shows the max-only message.
String fieldMessage(AppLocalizations l, String code, {int min = 0, int max = 0, String types = 'PDF, JPG, PNG'}) => switch (code) {
  'FIELD_REQUIRED' => l.fieldRequired,
  'LENGTH_INVALID' => min <= 1 ? l.fieldMaxLength(max) : l.fieldLengthInvalid(min, max),
  'EMAIL_INVALID' => l.fieldEmailInvalid,
  'EMAIL_TAKEN' => l.errorEmailTaken,
  'PHONE_INVALID' => l.fieldPhoneInvalid,
  'PASSWORD_WEAK' => l.fieldPasswordWeak,
  'PASSWORD_MISMATCH' => l.fieldPasswordMismatch,
  'LOCATION_REQUIRED' => l.fieldLocationRequired,
  'LOCATION_INVALID' => l.fieldLocationInvalid,
  'PARTICIPANTS_INVALID' => l.fieldParticipantsInvalid,
  'DOCUMENT_REQUIRED' => l.fieldDocumentRequired,
  'REASON_REQUIRED' => l.fieldReasonRequired,
  'CHANGE_NOTHING_CHANGED' => l.fieldChangeNothingChanged,
  'CATEGORY_INVALID' => l.fieldCategoryInvalid,
  'VALUE_OUT_OF_RANGE' => l.fieldValueOutOfRange,
  'FILE_TOO_LARGE' => l.errorFileTooLarge,
  'FILE_TYPE_NOT_ALLOWED' => l.errorFileTypeNotAllowed(types),
  'USE_CHANGE_REQUEST' => l.errorUseChangeRequest,
  'FIELD_NOT_EDITABLE' => l.errorFieldNotEditable,
  _ => l.fieldInvalidFormat,
};
