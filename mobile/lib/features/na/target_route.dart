import '../auth/data/models.dart';

/// The screen a notification opens (contract "Tap handling"). Null = stay on the notification
/// center, used for targets whose module has no screen yet (offers, matches, …).
String? routeForTarget(Account account, String? targetType, String? targetId) {
  switch (targetType) {
    case 'ACCOUNT':
      if (account.isAdmin) return targetId == null ? '/admin' : '/admin/accounts/$targetId';
      return account.needsStatusScreen ? '/status' : '/profile';
    case 'PROFILE_CHANGE_REQUEST':
      if (account.isAdmin) return targetId == null ? '/admin' : '/admin/change-requests/$targetId';
      return account.needsStatusScreen ? '/status' : '/profile';
    case 'OFFER':
      if (targetId == null) return null;
      return account.isAdmin ? '/admin/offers/$targetId' : '/offers/$targetId';
    case 'EXTRACTION':
      if (targetId == null || account.isAdmin) return null; // administrators never see extractions
      return '/extractions/$targetId';
    case 'REQUEST':
      if (targetId == null) return null;
      return account.isAdmin ? '/admin/requests/$targetId' : '/requests/$targetId';
    case 'MATCH':
      if (targetId == null) return account.isAdmin ? '/admin/matches' : '/matches';
      return account.isAdmin ? '/admin/matches/$targetId' : '/matches/$targetId';
    case 'MATCHES':
      return account.isAdmin ? '/admin/matches' : '/matches';
    default:
      return null;
  }
}

/// Top-level screens are replaced (`go`); detail screens are stacked on the center (`push`).
bool isTopLevelRoute(String route) => route == '/status' || route == '/home' || route == '/admin';
