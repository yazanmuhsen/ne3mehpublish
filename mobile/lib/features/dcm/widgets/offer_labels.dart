import '../../../core/l10n/error_messages.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';

/// Localized names for the module 2.2 lists, and field messages per field + code (Q-19).
extension OfferLabels on AppLocalizations {
  String offerCategoryName(OfferCategory c) => switch (c) {
    OfferCategory.cookedFood => catCookedFood,
    OfferCategory.packagedFood => catPackagedFood,
    OfferCategory.freshProduce => catFreshProduce,
    OfferCategory.clothing => catClothing,
    OfferCategory.cleaningSupplies => catCleaningSupplies,
    OfferCategory.furniture => catFurniture,
    OfferCategory.schoolSupplies => catSchoolSupplies,
    OfferCategory.hygieneProducts => catHygieneProducts,
    OfferCategory.other => catOther,
  };

  String offerUnitName(OfferUnit u) => switch (u) {
    OfferUnit.kg => unitKg,
    OfferUnit.pieces => unitPieces,
    OfferUnit.boxes => unitBoxes,
    OfferUnit.litres => unitLitres,
  };

  String offerStatusName(OfferStatus s) => switch (s) {
    OfferStatus.draft => offerStatusDraft,
    OfferStatus.available => offerStatusAvailable,
    OfferStatus.matched => offerStatusMatched,
    OfferStatus.collected => offerStatusCollected,
    OfferStatus.underReview => offerStatusUnderReview,
    OfferStatus.completed => offerStatusCompleted,
    OfferStatus.cancelled => offerStatusCancelled,
    OfferStatus.expired => offerStatusExpired,
  };

  String answer(bool? v) => v == null ? answerUnset : (v ? answerYes : answerNo);

  /// The label of a history field name.
  String offerFieldName(String field) => switch (field) {
    'item_name' => offerItemName,
    'category' => offerCategory,
    'quantity' => offerQuantity,
    'unit' => offerUnit,
    'expiry_date' => offerExpiry,
    'availability_start' => offerAvailabilityStart,
    'availability_end' => offerAvailabilityEnd,
    'notes' => offerNotes,
    'pickup_address_text' => offerPickupAddress,
    'pickup_latitude' || 'pickup_longitude' => offerPickup,
    'handling' => offerHandlingTitle,
    'collection_windows' => offerWindows,
    _ => field,
  };

  /// A precise message for a field path + code (docs/contracts/dcm.md, Q-19).
  String offerFieldMessage(String path, String code) {
    final window = path.startsWith('collection_windows[');
    return switch ((code, path)) {
      ('START_IN_PAST', _) when window => fieldWindowEnded,
      ('START_IN_PAST', _) => fieldInPast,
      ('VALUE_OUT_OF_RANGE', 'quantity') => fieldQuantityRange,
      ('INVALID_FORMAT', 'quantity') => fieldQuantityFormat,
      ('VALUE_OUT_OF_RANGE', 'collection_windows') => fieldWindowsCount,
      ('FIELD_REQUIRED', 'collection_windows') => fieldWindowsCount,
      ('VALUE_OUT_OF_RANGE', 'availability_end') => fieldEndNotBeforeStart,
      ('VALUE_OUT_OF_RANGE', _) when path.endsWith('.date') => fieldWindowOutside,
      ('VALUE_OUT_OF_RANGE', _) when path.endsWith('.end_time') => fieldEndAfterStart,
      ('VALUE_OUT_OF_RANGE', _) when window => fieldWindowOverlap,
      ('FIELD_REQUIRED', 'pickup_latitude') => fieldPickupRequired,
      ('LENGTH_INVALID', 'item_name') => fieldLengthInvalid(2, 100),
      ('LENGTH_INVALID', 'notes') => fieldMaxLength(500),
      ('LENGTH_INVALID', 'pickup_address_text') => fieldMaxLength(200),
      _ => fieldMessage(this, code),
    };
  }

  /// The end-date message depends on why it failed (after start vs. food expiry).
  String offerEndMessage(String code, {required bool afterExpiry}) =>
      code == 'VALUE_OUT_OF_RANGE' && afterExpiry ? fieldEndAfterExpiry : offerFieldMessage('availability_end', code);
}
