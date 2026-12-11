import '../../../l10n/app_localizations.dart';
import '../data/models.dart';

extension DccLabels on AppLocalizations {
  String methodName(TransportMethod m) => switch (m) {
    TransportMethod.donorDelivers => methodDonorDelivers,
    TransportMethod.charityCollects => methodCharityCollects,
    TransportMethod.other => methodOther,
  };

  String viewName(DonationView v) => switch (v) {
    DonationView.active => donationViewActive,
    DonationView.completed => donationViewCompleted,
    DonationView.cancelled => donationViewCancelled,
  };

  String problemName(ProblemType p) => switch (p) {
    ProblemType.noShow => problemNoShow,
    ProblemType.itemMismatch => problemItemMismatch,
    ProblemType.qualityIssue => problemQuality,
    ProblemType.conduct => problemConduct,
    ProblemType.other => problemOther,
  };
}
