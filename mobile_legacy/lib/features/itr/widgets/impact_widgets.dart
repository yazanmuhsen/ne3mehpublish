import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/itr_providers.dart';

extension ImpactLabels on AppLocalizations {
  String metricName(String m) => switch (m) {
    'MEALS' => metricMeals,
    'FOOD_WASTE_AVOIDED' => metricWaste,
    'CO2_AVOIDED' => metricCo2,
    _ => metricEstimatedKg,
  };

  String formulaFor(String m) => switch (m) {
    'MEALS' => formulaMeals,
    'FOOD_WASTE_AVOIDED' => formulaWaste,
    'CO2_AVOIDED' => formulaCo2,
    _ => formulaEstimatedKg,
  };

  String factorKindName(FactorKind k) => switch (k) {
    FactorKind.kgPerMeal => factorKindMeal,
    FactorKind.wastePerKg => factorKindWaste,
    FactorKind.co2PerKg => factorKindCo2,
    FactorKind.avgKgPerPiece => factorKindPiece,
    FactorKind.avgKgPerBox => factorKindBox,
  };
}

/// The previous calendar month (Asia/Amman), the default period.
(DateTime, DateTime) lastMonth(DateTime nowUtc) {
  final today = ammanNow(nowUtc).today;
  final first = DateTime(today.year, today.month - 1, 1);
  return (first, DateTime(today.year, today.month, 0));
}

/// Period chips: last month, this month, or two picked dates.
class PeriodBar extends ConsumerWidget {
  const PeriodBar({super.key, required this.from, required this.to, required this.onChanged});

  final DateTime from;
  final DateTime to;
  final void Function(DateTime from, DateTime to) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final now = ref.read(offerNowProvider)();
    final today = ammanNow(now).today;
    return Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      ActionChip(key: const Key('period-last-month'), label: Text(l.impactLastMonth), onPressed: () {
        final (f, t) = lastMonth(now);
        onChanged(f, t);
      }),
      ActionChip(key: const Key('period-this-month'), label: Text(l.impactThisMonth),
          onPressed: () => onChanged(DateTime(today.year, today.month, 1), today)),
      ActionChip(
        key: const Key('period-pick'),
        avatar: const Icon(Icons.date_range, size: 18),
        label: Text(l.impactPickPeriod),
        onPressed: () async {
          final pick = ref.read(datePickerProvider);
          final f = await pick(context, initial: from, first: DateTime(2024), last: today);
          if (f == null || !context.mounted) return;
          final t = await pick(context, initial: f.isAfter(to) ? f : to, first: f, last: today);
          if (t != null) onChanged(f, t);
        },
      ),
      Text(l.impactPeriod(formatShortDate(from, lang), formatShortDate(to, lang)), key: const Key('period-label')),
    ]);
  }
}

/// D-15: verified totals and the estimates with formula and factors, each with its label.
class FiguresView extends StatelessWidget {
  const FiguresView({super.key, required this.verified, required this.estimates});

  final List<VerifiedTotal> verified;
  final List<EstimatedFigure> estimates;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    Widget label(String text, Color color) => Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: color), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: theme.textTheme.labelSmall?.copyWith(color: color)),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.impactVerified, style: theme.textTheme.titleMedium),
      Text(l.impactVerifiedNote, style: theme.textTheme.bodySmall),
      if (verified.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.impactNothing, key: const Key('impact-nothing'))),
      for (final v in verified)
        ListTile(
          key: Key('verified-${v.unit.api}-${v.category?.api}'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('${formatQuantity(v.quantity, lang)} ${l.offerUnitName(v.unit)}'),
          subtitle: v.category == null ? null : Text(l.offerCategoryName(v.category!)),
          trailing: label(l.labelVerified, theme.colorScheme.primary),
        ),
      const SizedBox(height: 12),
      Text(l.impactEstimated, style: theme.textTheme.titleMedium),
      if (estimates.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.impactNoEstimates, key: const Key('no-estimates'))),
      for (final e in estimates)
        Card(
          key: Key('estimate-${e.metric}-${e.category?.api}'),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${l.metricName(e.metric)}${e.category == null ? '' : ' · ${l.offerCategoryName(e.category!)}'}',
                    style: theme.textTheme.titleSmall)),
                label(l.labelEstimated, theme.colorScheme.tertiary),
              ]),
              Text('${formatQuantity(e.value, lang)} ${e.unit}', style: theme.textTheme.headlineSmall),
              Text(l.impactFormula(l.formulaFor(e.metric))),
              for (final f in e.factors)
                Text(l.impactFactorLine(f.kind, f.value, f.unit, f.source, formatShortDate(f.effectiveDate, lang)), style: theme.textTheme.bodySmall),
            ]),
          ),
        ),
    ]);
  }
}

/// FR-ITR-04: generate a PDF / CSV on the backend, wait for it, then share it from the phone (D-32).
class ExportButtons extends ConsumerStatefulWidget {
  const ExportButtons({super.key, required this.platform, required this.from, required this.to, this.poll = const Duration(seconds: 1)});

  final bool platform;
  final DateTime from;
  final DateTime to;
  final Duration poll;

  @override
  ConsumerState<ExportButtons> createState() => _ExportButtonsState();
}

class _ExportButtonsState extends ConsumerState<ExportButtons> {
  ReportFormat? _busy;

  Future<void> _export(ReportFormat format) async {
    final l = AppLocalizations.of(context);
    final repo = ref.read(impactRepositoryProvider);
    setState(() => _busy = format);
    try {
      var r = await repo.createReport(platform: widget.platform, from: widget.from, to: widget.to, format: format,
          clientRequestId: newClientRequestId());
      for (var i = 0; i < 60 && r.state == ReportState.pending; i++) {
        await Future<void>.delayed(widget.poll);
        r = await repo.report(r.id);
      }
      if (r.state != ReportState.ready) {
        if (mounted) showToast(context, l.exportFailed);
        return;
      }
      final (bytes, type) = await repo.file(r.id);
      await ref.read(shareFileProvider)(bytes, r.fileName, type.split(';').first);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      BusyButton(key: const Key('export-pdf'), label: l.exportPdf, busy: _busy == ReportFormat.pdf, icon: Icons.picture_as_pdf_outlined,
          onPressed: _busy == null ? () => _export(ReportFormat.pdf) : null),
      BusyButton(key: const Key('export-csv'), label: l.exportCsv, busy: _busy == ReportFormat.csv, icon: Icons.table_view_outlined, outlined: true,
          onPressed: _busy == null ? () => _export(ReportFormat.csv) : null),
    ]);
  }
}
