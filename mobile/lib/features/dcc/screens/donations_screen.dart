import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/dcc_providers.dart';
import '../widgets/dcc_labels.dart';

/// D1 — My donations (minimal; 2.9 extends it): Active (default), Completed, Cancelled; newest confirmed first.
class DonationsScreen extends ConsumerStatefulWidget {
  const DonationsScreen({super.key, this.admin = false});

  final bool admin;

  @override
  ConsumerState<DonationsScreen> createState() => _DonationsScreenState();
}

class _DonationsScreenState extends ConsumerState<DonationsScreen> {
  DonationView _view = DonationView.active;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.donationsTitle, key: const Key('donations-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final v in DonationView.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('dview-${v.api}'),
                    label: Text(l.viewName(v)),
                    selected: _view == v,
                    onSelected: (_) => setState(() => _view = v),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<DonationSummary>(
              loadKey: _view,
              load: (ref, page) => ref.read(donationRepositoryProvider).list(view: _view, page: page),
              emptyText: l.donationsEmpty,
              itemBuilder: (context, d, reload) => ListTile(
                key: Key('donation-${d.id}'),
                onTap: () async {
                  await context.push(widget.admin ? '/admin/donations/${d.id}' : '/donations/${d.id}');
                  await reload();
                },
                title: Text(d.itemName),
                subtitle: Text('${formatQuantity(d.quantity, lang)} ${l.offerUnitName(d.unit)} · ${l.donationWith(d.counterparty.name)}\n'
                    '${formatShortDate(d.confirmedAt.toLocal(), lang)}'),
                isThreeLine: true,
                trailing: Text(l.offerStatusName(d.offerStatus)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
