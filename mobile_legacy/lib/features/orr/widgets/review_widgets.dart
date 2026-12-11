import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/providers/dcm_providers.dart' show newClientRequestId;
import '../data/models.dart';
import '../providers/orr_providers.dart';

String ratingFieldName(AppLocalizations l, RatingField f) => switch (f) {
  RatingField.overall => l.ratingOverall,
  RatingField.quality => l.ratingQuality,
  RatingField.condition => l.ratingCondition,
  RatingField.freshness => l.ratingFreshness,
  RatingField.communication => l.ratingCommunication,
  RatingField.coordination => l.ratingCoordination,
  RatingField.punctuality => l.ratingPunctuality,
};

String reportStatusName(AppLocalizations l, ReportStatus s) => switch (s) {
  ReportStatus.open => l.reportStatusOpen,
  ReportStatus.underInvestigation => l.reportStatusInvestigation,
  ReportStatus.resolved => l.reportStatusResolved,
};

/// 1–5 stars to tap (FR-ORR-01…03). Each star is a 48 dp target with its own label for screen readers.
class StarInput extends StatelessWidget {
  const StarInput({super.key, required this.field, required this.value, required this.onChanged, this.errorText});

  final RatingField field;
  final int? value;
  final ValueChanged<int> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(ratingFieldName(l, field), style: Theme.of(context).textTheme.titleSmall),
      Wrap(children: [
        for (var n = 1; n <= 5; n++)
          IconButton(
            key: Key('rating-${field.api}-$n'),
            tooltip: l.ratingValue('$n'),
            isSelected: value != null && n <= value!,
            onPressed: () => onChanged(n),
            icon: Icon(Icons.star_border, color: scheme.onSurfaceVariant),
            selectedIcon: Icon(Icons.star, color: scheme.primary),
          ),
      ]),
      if (errorText != null) Text(errorText!, key: Key('rating-${field.api}-error'), style: TextStyle(color: scheme.error)),
    ]);
  }
}

/// Read-only stars with the value as text (screen readers hear "4 of 5").
class StarsLine extends StatelessWidget {
  const StarsLine({super.key, required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: '$label: ${l.ratingValue('$value')}',
      excludeSemantics: true,
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
        Text(label),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var n = 1; n <= 5; n++) Icon(n <= value ? Icons.star : Icons.star_border, size: 18, color: color),
        ]),
      ]),
    );
  }
}

/// One review: reviewer's current name, date, ratings, quantity answer, comment (FR-ORR-06).
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, this.onReport, this.showReviewee = false});

  final Review review;
  final VoidCallback? onReport;
  final bool showReviewee;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final r = review;
    return Card(
      key: Key('review-${r.id}'),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(showReviewee ? l.reviewFromTo(r.reviewer.name, r.reviewee.name) : r.reviewer.name, style: theme.textTheme.titleSmall),
          Text(formatLongDate(r.createdAt.toLocal(), lang), style: theme.textTheme.bodySmall),
          if (r.removed)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4),
              child: Text(l.reviewRemovedLabel, key: Key('review-removed-${r.id}'), style: TextStyle(color: theme.colorScheme.error)),
            ),
          const SizedBox(height: 8),
          for (final f in RatingField.values)
            if (r.ratings[f] != null) StarsLine(label: ratingFieldName(l, f), value: r.ratings[f]!),
          if (r.quantityMatched != null) Text(r.quantityMatched! ? l.quantityMatchedYes : l.quantityMatchedNo),
          if (r.comment != null) ...[const SizedBox(height: 8), Text(r.comment!, style: theme.textTheme.bodyLarge)],
          if (onReport != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(key: Key('review-report-${r.id}'), onPressed: onReport, icon: const Icon(Icons.flag_outlined), label: Text(l.reviewReport)),
            ),
        ]),
      ),
    );
  }
}

/// The reviews part of an organization's profile: rating with count, then the visible reviews newest
/// first, 20 at a time, each with "Report" (FR-ORR-05…07).
class OrganizationReviews extends ConsumerStatefulWidget {
  const OrganizationReviews({super.key, required this.organizationId});

  final String organizationId;

  @override
  ConsumerState<OrganizationReviews> createState() => _OrganizationReviewsState();
}

class _OrganizationReviewsState extends ConsumerState<OrganizationReviews> {
  final List<Review> _items = [];
  ReviewPage? _last;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(1));
  }

  Future<void> _load(int page) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ref.read(reviewRepositoryProvider).organizationReviews(widget.organizationId, page: page);
      if (!mounted) return;
      setState(() {
        if (page == 1) _items.clear();
        _items.addAll(p.items);
        _last = p;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _report(Review r) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final crid = newClientRequestId();
    final ok = await confirmDialog(context, message: l.reviewReportReason, action: l.reviewReport,
        extra: TextField(key: const Key('review-report-reason'), controller: reason, maxLength: 500, minLines: 1, maxLines: 4,
            decoration: InputDecoration(labelText: l.reasonLabel)));
    if (!ok || !mounted) return;
    try {
      await ref.read(reviewRepositoryProvider).report(r.id, reason.text, clientRequestId: crid);
      if (mounted) showToast(context, l.reviewReported);
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, e.fieldCode('reason') != null ? (e.fieldCode('reason') == 'LENGTH_INVALID' ? l.fieldMaxLength(500) : l.fieldRequired) : apiErrorMessage(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final last = _last;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.reviewsTitle, style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      if (last == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
      if (_error != null) ErrorBanner(message: _error!, onRetry: () => _load(1)),
      if (last != null) ...[
        Text(
          last.rating == null ? l.noRatings : l.ratingSummary(formatNumber(last.rating!.average, lang), last.rating!.count),
          key: const Key('reviews-rating'),
        ),
        const SizedBox(height: 8),
        if (_items.isEmpty) Text(l.noReviews, key: const Key('reviews-empty')),
        for (final r in _items) ReviewCard(review: r, onReport: r.removed ? null : () => _report(r)),
        if (last.hasMore)
          TextButton(key: const Key('reviews-more'), onPressed: _loading ? null : () => _load(last.page + 1), child: Text(l.loadMore)),
      ],
    ]);
  }
}
