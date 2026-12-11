import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/data/models.dart' show MatchSide;
import '../../dcc/data/models.dart';
import '../../dcc/providers/dcc_providers.dart';
import '../../dcm/providers/dcm_providers.dart' show newClientRequestId;
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../data/models.dart';
import '../providers/orr_providers.dart';
import '../widgets/review_widgets.dart';

/// R1 — Review the other organization of a Completed donation (FR-ORR-01…04). The fields follow the
/// reviewer's side; "quantity matched" is prefilled from the received vs the offered quantity (C3).
class ReviewFormScreen extends ConsumerStatefulWidget {
  const ReviewFormScreen({super.key, required this.donationId});

  final String donationId;

  @override
  ConsumerState<ReviewFormScreen> createState() => _ReviewFormScreenState();
}

class _ReviewFormScreenState extends ConsumerState<ReviewFormScreen> {
  Donation? _d;
  String? _error;
  bool _saving = false;
  final Map<RatingField, int> _ratings = {};
  bool? _matched;
  final _comment = TextEditingController();
  final String _crid = newClientRequestId(); // one per form: a retry returns the stored review (GR-08)
  Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  bool get _byCharity => _d?.mySide == MatchSide.receiver;

  List<RatingField> get _fields =>
      RatingField.of(_byCharity ? ReviewDirection.receiverReviewsDonor : ReviewDirection.donorReviewsReceiver, food: _d!.offer.category.isFood);

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await ref.read(donationRepositoryProvider).get(widget.donationId);
      final received = double.tryParse(d.received ?? '');
      final offered = double.tryParse(d.offer.quantity);
      setState(() {
        _d = d;
        if (received != null && offered != null) _matched = received >= offered;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  String _message(AppLocalizations l, String field, String code) => switch (code) {
    'FIELD_REQUIRED' => field == 'quantity_matched' ? l.fieldRequired : l.ratingRequired,
    'LENGTH_INVALID' => l.fieldMaxLength(500),
    _ => l.ratingRequired,
  };

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final missing = {
      for (final f in _fields) if (_ratings[f] == null) f.api: 'FIELD_REQUIRED',
      if (_byCharity && _matched == null) 'quantity_matched': 'FIELD_REQUIRED',
    };
    if (missing.isNotEmpty) {
      setState(() => _fieldErrors = missing);
      return;
    }
    setState(() {
      _saving = true;
      _fieldErrors = {};
    });
    try {
      final input = ReviewInput(ratings: {for (final f in _fields) f: _ratings[f]!}, quantityMatched: _byCharity ? _matched : null, comment: _comment.text);
      await ref.read(reviewRepositoryProvider).submit(widget.donationId, input, clientRequestId: _crid);
      if (!mounted) return;
      showToast(context, l.reviewSent);
      context.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _fieldErrors = {for (final f in e.fields) f.field: f.code});
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _d;
    String? err(String f) => _fieldErrors[f] == null ? null : _message(l, f, _fieldErrors[f]!);
    return Scaffold(
      appBar: AppBar(title: Text(l.reviewTitle, key: const Key('review-form-title'))),
      body: SafeArea(
        child: StateView(
          loading: d == null && _error == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  Text(l.reviewOf(d.counterparty.name), style: Theme.of(context).textTheme.titleMedium),
                  Text('${d.offer.itemName} · ${formatQuantity(d.offer.quantity, lang)}'),
                  const SizedBox(height: 12),
                  for (final f in _fields)
                    StarInput(field: f, value: _ratings[f], errorText: err(f.api), onChanged: (v) => setState(() => _ratings[f] = v)),
                  if (_byCharity) ...[
                    const SizedBox(height: 12),
                    Text(l.quantityMatchedQuestion, style: Theme.of(context).textTheme.titleSmall),
                    if (d.received != null)
                      Text(l.quantityMatchedPrefill(formatQuantity(d.received!, lang), formatQuantity(d.offer.quantity, lang)),
                          key: const Key('qty-prefill-note')),
                    Wrap(spacing: 8, children: [
                      ChoiceChip(key: const Key('qty-matched-yes'), label: Text(l.answerYes), selected: _matched == true,
                          onSelected: (_) => setState(() => _matched = true)),
                      ChoiceChip(key: const Key('qty-matched-no'), label: Text(l.answerNo), selected: _matched == false,
                          onSelected: (_) => setState(() => _matched = false)),
                    ]),
                    if (err('quantity_matched') != null)
                      Text(err('quantity_matched')!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 12),
                  TextField(key: const Key('review-comment'), controller: _comment, maxLength: 500, minLines: 1, maxLines: 5,
                      decoration: InputDecoration(labelText: l.reviewComment, errorText: err('comment'))),
                  Text(l.reviewFinal, key: const Key('review-final-note'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 16),
                  BusyButton(key: const Key('review-submit'), label: l.reviewSubmit, busy: _saving, onPressed: _submit, icon: Icons.send),
                ]),
        ),
      ),
    );
  }
}
