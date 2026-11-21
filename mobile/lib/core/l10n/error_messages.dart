import '../../l10n/app_localizations.dart';
import '../api/api_exception.dart';

/// Backend error code -> the user's-language message that explains the fix (SR-05, NFR-USAB-03).
/// Modules add their codes here as they are built.
String errorMessage(AppLocalizations l, String code) => switch (code) {
  'INVALID_CREDENTIALS' => l.errorInvalidCredentials,
  'ACCOUNT_LOCKED' => l.errorAccountLocked,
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
  'FILE_TYPE_NOT_ALLOWED' => l.errorFileTypeNotAllowed,
  'SERVER_ERROR' => l.errorServer,
  'SERVICE_UNAVAILABLE' => l.errorServiceUnavailable,
  ApiException.networkError => l.errorNetwork,
  _ => l.errorUnknown,
};
