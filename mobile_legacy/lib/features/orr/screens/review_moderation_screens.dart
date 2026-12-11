import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../data/models.dart';
import '../providers/orr_providers.dart';
import '../widgets/review_widgets.dart';

/// R3 — Reported reviews (the REVIEW part of the report queue, D-26), Open by default.
class ReviewReportsScreen extends ConsumerStatefulWidget {
  const ReviewReportsScreen({super.key});

  @override
  ConsumerState<ReviewReportsScreen> createState() => _ReviewReportsScreenState();
}

class _ReviewReportsScreenState extends ConsumerState<ReviewReportsScreen> {
  ReportStatus? _status = ReportStatus.open;
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.reviewReportsTitle, key: const Key('review-reports-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final s in [null, ...ReportStatus.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('rr-filter-${s?.api ?? 'ALL'}'),
                    label: Text(s == null ? l.filterAll : reportStatusName(l, s)),
                    selected: _status == s,
                    onSelected: (_) => setState(() => _status = s),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<ProblemReport>(
              loadKey: (_status, _generation),
              load: (ref, page) => ref.read(reviewRepositoryProvider).reviewReports(status: _status, page: page),
              emptyText: l.noReviewReports,
              itemBuilder: (context, r, reload) => ListTile(
                key: Key('rr-${r.id}'),
                title: Text(r.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${l.reportedBy(r.reporter.name)} · ${formatShortDate(r.createdAt.toLocal(), lang)} · ${reportStatusName(l, r.status)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await context.push('/admin/review-reports/${r.id}');
                  if (mounted) setState(() => _generation++);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// R4 — A reported review: the review, the report, and Keep / Remove with a reason (FR-ORR-09, D-28).
class ReviewReportScreen extends ConsumerStatefulWidget {
  const ReviewReportScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ReviewReportScreen> createState() => _ReviewReportScreenState();
}

class _ReviewReportScreenState extends ConsumerState<ReviewReportScreen> {
  ProblemReport? _report;
  Review? _review;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final (report, review) = await ref.read(reviewRepositoryProvider).reviewReport(widget.id);
      if (mounted) {
        setState(() {
          _report = report;
          _review = review;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _decide(ModerationDecision decision) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context,
        message: decision == ModerationDecision.keep ? l.reviewKeep : l.reviewRemove,
        action: decision == ModerationDecision.keep ? l.reviewKeep : l.reviewRemove,
        extra: TextField(key: const Key('moderation-reason'), controller: reason, maxLength: 500, minLines: 1, maxLines: 4,
            decoration: InputDecoration(labelText: l.moderationReason)));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(reviewRepositoryProvider).moderate(_review!.id, decision, reason.text);
      if (!mounted) return;
      showToast(context, decision == ModerationDecision.keep ? l.reviewKept : l.reviewRemovedToast);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      final field = e.fieldCode('reason');
      showToast(context, field == null ? apiErrorMessage(l, e) : (field == 'LENGTH_INVALID' ? l.fieldMaxLength(500) : l.fieldRequired));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final report = _report;
    final review = _review;
    final open = report != null && report.status != ReportStatus.resolved;
    return Scaffold(
      appBar: AppBar(title: Text(l.reviewReportDetail)),
      body: SafeArea(
        child: StateView(
          loading: report == null && _error == null,
          error: report == null ? _error : null,
          onRetry: _load,
          child: report == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  Text(reportStatusName(l, report.status), key: const Key('rr-status'), style: theme.textTheme.titleMedium),
                  Text('${l.reportedBy(report.reporter.name)} · ${formatLongDate(report.createdAt.toLocal(), lang)}'),
                  const SizedBox(height: 4),
                  Text(report.description, key: const Key('rr-reason'), style: theme.textTheme.bodyLarge),
                  if (report.resolutionText != null) ...[
                    const SizedBox(height: 4),
                    Text(l.resolutionLabel(report.resolutionText!), key: const Key('rr-resolution')),
                  ],
                  const SizedBox(height: 12),
                  if (review != null) ReviewCard(review: review, showReviewee: true),
                  if (open && review != null && !review.removed) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, runSpacing: 8, children: [
                      OutlinedButton.icon(key: const Key('review-keep'), onPressed: _busy ? null : () => _decide(ModerationDecision.keep),
                          icon: const Icon(Icons.check), label: Text(l.reviewKeep)),
                      FilledButton.icon(key: const Key('review-remove'), onPressed: _busy ? null : () => _decide(ModerationDecision.remove),
                          style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error, foregroundColor: theme.colorScheme.onError),
                          icon: const Icon(Icons.delete_outline), label: Text(l.reviewRemove)),
                    ]),
                  ],
                ]),
        ),
      ),
    );
  }
}
