import '../../../l10n/app_localizations.dart';
import '../../auth/data/models.dart';

/// Localized names for the account enums.
extension OvamLabels on AppLocalizations {
  String category(Category c) => switch (c) {
    Category.business => categoryBusiness,
    Category.charity => categoryCharity,
    Category.school => categorySchool,
    Category.university => categoryUniversity,
    Category.independentVolunteer => categoryIndependent,
  };

  String status(AccountStatus s) => switch (s) {
    AccountStatus.pending => statusPending,
    AccountStatus.approved => statusApproved,
    AccountStatus.rejected => statusRejected,
    AccountStatus.suspended => statusSuspended,
    AccountStatus.deactivated => statusDeactivated,
  };

  String statusApi(String api) => status(AccountStatus.parse(api));

  String orgType(OrgType t) => switch (t) {
    OrgType.donator => typeDonator,
    OrgType.receiver => typeReceiver,
    OrgType.volunteerProvider => typeVolunteerProvider,
  };

  String kind(ProviderKind k) => switch (k) {
    ProviderKind.institutional => kindInstitutional,
    ProviderKind.independent => kindIndependent,
  };

  String event(String e) => switch (e) {
    'REGISTERED' => eventREGISTERED,
    'APPROVED' => eventAPPROVED,
    'REJECTED' => eventREJECTED,
    'RESUBMITTED' => eventRESUBMITTED,
    'SUSPENDED' => eventSUSPENDED,
    'DEACTIVATED' => eventDEACTIVATED,
    'REACTIVATED' => eventREACTIVATED,
    _ => e,
  };

  String typeAndKind(OrgType t, ProviderKind? k) => k == null ? orgType(t) : '${orgType(t)} · ${kind(k)}';
}
