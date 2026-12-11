import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/digits.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/match_labels.dart' show MatchLabels;
import '../../aidm/widgets/paged_list.dart';
import '../../auth/data/models.dart';
import '../../auth/providers/auth_controller.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../oqst/widgets/tag_badges.dart';
import '../../ovam/providers/pickers.dart';
import '../data/models.dart';
import '../providers/usvr_providers.dart';

String oppStatusName(AppLocalizations l, OpportunityStatus s) => switch (s) {
  OpportunityStatus.open => l.oppStatusOpen,
  OpportunityStatus.filled => l.oppStatusFilled,
  OpportunityStatus.completed => l.oppStatusCompleted,
  OpportunityStatus.cancelled => l.oppStatusCancelled,
};

String appStatusName(AppLocalizations l, ApplicationStatus s) => switch (s) {
  ApplicationStatus.pending => l.appStatusPending,
  ApplicationStatus.accepted => l.appStatusAccepted,
  ApplicationStatus.rejected => l.appStatusRejected,
  ApplicationStatus.withdrawn => l.appStatusWithdrawn,
  ApplicationStatus.cancelled => l.appStatusCancelled,
  ApplicationStatus.closed => l.appStatusClosed,
};

Account? _me(WidgetRef ref) => switch (ref.read(authControllerProvider)) { SignedIn(:final account) => account, _ => null };

DateTime _nowAmman(WidgetRef ref) => ref.read(offerNowProvider)().toUtc().add(const Duration(hours: 3));

class OpportunityTile extends StatelessWidget {
  const OpportunityTile({super.key, required this.opportunity, required this.onTap});

  final Opportunity opportunity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final o = opportunity;
    return ListTile(
      key: Key('opp-${o.id}'),
      onTap: onTap,
      title: Text(o.title),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(o.charity.name),
        Text(l.oppWhen(formatShortDate(o.date, lang), o.startTime, o.endTime)),
        Text('${oppStatusName(l, o.status)} · ${l.oppSpots('${o.acceptedParticipants}', '${o.volunteersNeeded}')}'),
        if (o.approxKm != null) Text(l.distance(o.approxKm!)),
      ]),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

/// Receiver: my opportunities (FR-USVR-11) with a status filter; "New opportunity".
class MyOpportunitiesScreen extends ConsumerStatefulWidget {
  const MyOpportunitiesScreen({super.key, this.admin = false});

  final bool admin;

  @override
  ConsumerState<MyOpportunitiesScreen> createState() => _MyOpportunitiesScreenState();
}

class _MyOpportunitiesScreenState extends ConsumerState<MyOpportunitiesScreen> {
  OpportunityStatus? _status;
  int _generation = 0;

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) setState(() => _generation++);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final repo = ref.read(volunteerRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.homeOpportunities, key: const Key('my-opps-title'))),
      floatingActionButton: widget.admin
          ? null
          : FloatingActionButton.extended(key: const Key('opp-new'), onPressed: () => _open('/opportunities/new'), icon: const Icon(Icons.add),
              label: Text(l.oppNew)),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final s in [null, ...OpportunityStatus.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(key: Key('opp-filter-${s?.api ?? 'ALL'}'), label: Text(s == null ? l.filterAll : oppStatusName(l, s)),
                      selected: _status == s, onSelected: (_) => setState(() => _status = s)),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<Opportunity>(
              loadKey: (_status, _generation),
              load: (ref, page) => widget.admin ? repo.adminList(status: _status, page: page) : repo.mine(status: _status, page: page),
              emptyText: l.oppEmpty,
              itemBuilder: (context, o, _) =>
                  OpportunityTile(opportunity: o, onTap: () => _open(widget.admin ? '/admin/opportunities/${o.id}' : '/opportunities/${o.id}')),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Receiver: create or edit (FR-USVR-01/02/09). The location starts from the charity's profile.
class OpportunityFormScreen extends ConsumerStatefulWidget {
  const OpportunityFormScreen({super.key, this.opportunityId});

  final String? opportunityId;

  @override
  ConsumerState<OpportunityFormScreen> createState() => _OpportunityFormScreenState();
}

class _OpportunityFormScreenState extends ConsumerState<OpportunityFormScreen> {
  final _title = TextEditingController();
  final _activity = TextEditingController();
  final _resp = TextEditingController();
  final _needed = TextEditingController();
  final _address = TextEditingController();
  final _skills = TextEditingController();
  final _age = TextEditingController();
  double? _lat;
  double? _lng;
  late DateTime _date;
  String _start = '09:00';
  String _end = '12:00';
  Opportunity? _existing;
  bool _loading = false;
  bool _saving = false;
  final String _crid = newClientRequestId();
  Map<String, String> _errors = {};

  @override
  void initState() {
    super.initState();
    _date = ammanNow(ref.read(offerNowProvider)()).today.add(const Duration(days: 1));
    final me = _me(ref);
    _address.text = me?.addressText ?? '';
    _lat = me?.latitude;
    _lng = me?.longitude;
    if (widget.opportunityId != null) Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final o = await ref.read(volunteerRepositoryProvider).get(widget.opportunityId!);
      setState(() {
        _existing = o;
        _title.text = o.title;
        _activity.text = o.activity;
        _resp.text = o.responsibilities;
        _needed.text = '${o.volunteersNeeded}';
        _address.text = o.addressText;
        _lat = o.latitude;
        _lng = o.longitude;
        _date = o.date;
        _start = o.startTime;
        _end = o.endTime;
        _skills.text = o.requiredSkills ?? '';
        _age.text = o.minimumAge == null ? '' : '${o.minimumAge}';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _activity, _resp, _needed, _address, _skills, _age]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final d = await ref.read(datePickerProvider)(context, initial: _date.isBefore(today) ? today : _date, first: today,
        last: today.add(const Duration(days: 365)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await ref.read(timePickerProvider)(context, initial: start ? _start : _end);
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Future<void> _pickMap() async {
    final p = await ref.read(locationPickerProvider)(context, _lat == null ? null : GeoPoint(_lat!, _lng!));
    if (p != null) {
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
      });
    }
  }

  String _message(AppLocalizations l, String code) => switch (code) {
    'FIELD_REQUIRED' => l.fieldRequired,
    'LENGTH_INVALID' => l.fieldInvalidFormat,
    _ => l.fieldInvalidFormat,
  };

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _errors = {};
    });
    final input = OpportunityInput(
      title: _title.text, activity: _activity.text, responsibilities: _resp.text, volunteersNeeded: int.tryParse(_needed.text.trim()),
      addressText: _address.text, latitude: _lat, longitude: _lng, date: _date, startTime: _start, endTime: _end,
      requiredSkills: _skills.text, minimumAge: int.tryParse(_age.text.trim()),
    );
    try {
      final repo = ref.read(volunteerRepositoryProvider);
      final o = _existing == null
          ? await repo.create(input, clientRequestId: _crid)
          : await repo.update(_existing!.id, input, expectedVersion: _existing!.version);
      if (!mounted) return;
      showToast(context, l.oppSaved);
      if (_existing == null) {
        context.pushReplacement('/opportunities/${o.id}');
      } else {
        context.pop(true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {for (final f in e.fields) f.field: _message(l, f.code)});
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _text(String key, TextEditingController c, String label, {int? max, bool number = false, int lines = 1}) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: 8),
    child: TextField(
      key: Key('opp-$key'),
      controller: c,
      maxLength: max,
      minLines: 1,
      maxLines: lines,
      keyboardType: number ? TextInputType.number : null,
      inputFormatters: number ? const [DigitNormalizingFormatter()] : null,
      decoration: InputDecoration(labelText: label, errorText: _errors[key]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(_existing == null ? l.oppNew : l.oppEdit, key: const Key('opp-form-title'))),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : FormScroll(children: [
                _text('title', _title, l.oppTitleField, max: 100),
                _text('activity_description', _activity, l.oppActivity, max: 1000, lines: 4),
                _text('responsibilities', _resp, l.oppResponsibilities, max: 1000, lines: 4),
                _text('volunteers_needed', _needed, l.oppNeeded, number: true),
                _text('address_text', _address, l.oppAddress, max: 200),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(key: const Key('opp-map'), onPressed: _pickMap, icon: const Icon(Icons.place_outlined),
                      label: Text(_lat == null ? l.oppPickOnMap : '${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)}')),
                ),
                if (_errors['latitude'] != null) Text(_errors['latitude']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ListTile(key: const Key('opp-date'), contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event), title: Text(l.oppDate),
                    subtitle: Text(formatLongDate(_date, lang)), onTap: _pickDate),
                if (_errors['date'] != null) Text(l.fieldDateNotPast, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                Wrap(spacing: 8, children: [
                  ActionChip(key: const Key('opp-start'), avatar: const Icon(Icons.schedule), label: Text('${l.oppStart} $_start'), onPressed: () => _pickTime(true)),
                  ActionChip(key: const Key('opp-end'), avatar: const Icon(Icons.schedule), label: Text('${l.oppEnd} $_end'), onPressed: () => _pickTime(false)),
                ]),
                if (_errors['end_time'] != null) Text(l.fieldEndAfterStart, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 8),
                _text('required_skills', _skills, l.oppSkills, max: 300),
                _text('minimum_age', _age, l.oppMinAge, number: true),
                const SizedBox(height: 8),
                BusyButton(key: const Key('opp-save'), label: _existing == null ? l.oppPublish : l.save, busy: _saving, onPressed: _save, icon: Icons.check),
              ]),
      ),
    );
  }
}

/// Opportunity detail: the owner charity manages it and its applications (FR-USVR-07/09/10); a provider applies or
/// sees its application (FR-USVR-06); administrators read it (FR-USVR-11).
class OpportunityScreen extends ConsumerStatefulWidget {
  const OpportunityScreen({super.key, required this.id, this.admin = false});

  final String id;
  final bool admin;

  @override
  ConsumerState<OpportunityScreen> createState() => _OpportunityScreenState();
}

class _OpportunityScreenState extends ConsumerState<OpportunityScreen> {
  Opportunity? _o;
  List<Application> _apps = const [];
  Application? _mine;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  bool get _owner => _o != null && _me(ref)?.id == _o!.charity.id;

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final repo = ref.read(volunteerRepositoryProvider);
      final o = await repo.get(widget.id);
      final me = _me(ref);
      List<Application> apps = const [];
      Application? mine;
      if (widget.admin || me?.id == o.charity.id) {
        apps = (await repo.applications(o.id)).items;
      } else if (o.myApplicationId != null) {
        mine = (await repo.myApplications()).items.where((a) => a.id == o.myApplicationId).firstOrNull;
      }
      if (!mounted) return;
      setState(() {
        _o = o;
        _apps = apps;
        _mine = mine;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _act(Future<void> Function() action, String done) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showToast(context, done);
    } on ApiException catch (e) {
      if (mounted) {
        final f = e.fieldCode('reason');
        showToast(context, f == null ? apiErrorMessage(l, e) : (f == 'LENGTH_INVALID' ? l.fieldMaxLength(500) : l.fieldRequired));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  Future<void> _accept(Application a) async {
    final l = AppLocalizations.of(context);
    final repo = ref.read(volunteerRepositoryProvider);
    final o = _o!;
    var confirm = false;
    if (o.acceptedParticipants + a.participantCount > o.volunteersNeeded) {
      confirm = await confirmDialog(context, message: l.appOverCapacity, action: l.appAccept);
      if (!confirm) return;
    }
    await _act(() => repo.accept(a.id, confirmOverCapacity: confirm), l.appAccepted);
  }

  Future<void> _reject(Application a) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: l.appReject, action: l.appReject,
        extra: TextField(key: const Key('app-reject-reason'), controller: reason, maxLength: 500, decoration: InputDecoration(labelText: l.appRejectReason)));
    if (ok) await _act(() => ref.read(volunteerRepositoryProvider).reject(a.id, reason: reason.text), l.appRejected);
  }

  Future<void> _cancel() async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: l.oppCancel, action: l.oppCancel,
        extra: TextField(key: const Key('opp-cancel-reason'), controller: reason, maxLength: 500, decoration: InputDecoration(labelText: l.oppCancelReason)));
    if (ok) await _act(() => ref.read(volunteerRepositoryProvider).cancel(widget.id, reason.text), l.oppCancelled);
  }

  Future<void> _complete() async {
    final l = AppLocalizations.of(context);
    final accepted = _apps.where((a) => a.status == ApplicationStatus.accepted).toList();
    final fields = {for (final a in accepted) a.id: TextEditingController(text: '${a.participantCount}')};
    final ok = await confirmDialog(context, message: l.oppComplete, action: l.oppComplete,
        extra: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final a in accepted)
            TextField(key: Key('attended-${a.id}'), controller: fields[a.id], keyboardType: TextInputType.number,
                inputFormatters: const [DigitNormalizingFormatter()],
                decoration: InputDecoration(labelText: '${a.providerName} — ${l.oppAttended('${a.participantCount}')}')),
        ]));
    if (!ok) return;
    final attendance = {for (final e in fields.entries) e.key: int.tryParse(e.value.text.trim()) ?? -1};
    await _act(() => ref.read(volunteerRepositoryProvider).complete(widget.id, attendance), l.oppCompleted);
  }

  Future<void> _withdraw(Application a) async {
    final l = AppLocalizations.of(context);
    if (await confirmDialog(context, message: l.appWithdrawConfirm, action: l.appWithdraw)) {
      await _act(() => ref.read(volunteerRepositoryProvider).withdraw(a.id), l.appWithdrawn);
    }
  }

  Widget _appCard(AppLocalizations l, String lang, Application a, {required bool charitySide}) => Card(
    key: Key('app-${a.id}'),
    child: Padding(
      padding: const EdgeInsetsDirectional.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(charitySide ? a.providerName : l.appMine(appStatusName(l, a.status)), style: Theme.of(context).textTheme.titleSmall),
        if (charitySide) Text('${l.appParticipants('${a.participantCount}')} · ${appStatusName(l, a.status)}', key: Key('app-status-${a.id}')),
        if (!charitySide) Text(l.appParticipants('${a.participantCount}')),
        if (a.note != null) Text(a.note!),
        if (a.decisionReason != null) Text(a.decisionReason!),
        if (a.contact != null) Text(l.appContact(a.contact!.name, a.contact!.phone), key: Key('app-contact-${a.id}'), textDirection: null),
        if (a.attendedCount != null) Text(l.appAttendedLine('${a.attendedCount}')),
        if (charitySide && !widget.admin && a.status == ApplicationStatus.pending)
          Wrap(spacing: 8, children: [
            FilledButton(key: Key('app-accept-${a.id}'), onPressed: _busy ? null : () => _accept(a), child: Text(l.appAccept)),
            OutlinedButton(key: Key('app-reject-${a.id}'), onPressed: _busy ? null : () => _reject(a), child: Text(l.appReject)),
          ]),
        if (!charitySide && (a.status == ApplicationStatus.pending || a.status == ApplicationStatus.accepted) && _nowAmman(ref).isBefore(_o!.start))
          TextButton(key: Key('app-withdraw-${a.id}'), onPressed: _busy ? null : () => _withdraw(a), child: Text(l.appWithdraw)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final o = _o;
    final now = _nowAmman(ref);
    final me = _me(ref);
    return Scaffold(
      appBar: AppBar(title: Text(o?.title ?? l.homeOpportunities, key: const Key('opp-title'))),
      body: SafeArea(
        child: StateView(
          loading: o == null && _error == null,
          error: o == null ? _error : null,
          onRetry: _load,
          child: o == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(children: [
                    Text(o.charity.name, style: Theme.of(context).textTheme.titleMedium),
                    TagBadges(tags: o.charity.tags),
                    Text(oppStatusName(l, o.status), key: const Key('opp-status')),
                    Text(l.oppWhen(formatLongDate(o.date, lang), o.startTime, o.endTime)),
                    Text(o.addressText),
                    Text(l.oppSpots('${o.acceptedParticipants}', '${o.volunteersNeeded}'), key: const Key('opp-spots')),
                    if (o.minimumAge != null) Text(l.oppMinAgeLine('${o.minimumAge}')),
                    if (o.requiredSkills != null) Text(l.oppSkillsLine(o.requiredSkills!)),
                    const SizedBox(height: 8),
                    Text(o.activity),
                    const SizedBox(height: 4),
                    Text(o.responsibilities),
                    if (o.cancelReason != null) Text(o.cancelReason!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 12),
                    if (_owner && o.status.isActive) ...[
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (now.isBefore(DateTime(o.date.year, o.date.month, o.date.day)))
                          OutlinedButton.icon(key: const Key('opp-edit'), onPressed: () async {
                            await context.push('/opportunities/${o.id}/edit');
                            await _load();
                          }, icon: const Icon(Icons.edit_outlined), label: Text(l.oppEdit)),
                        if (!now.isBefore(o.end))
                          FilledButton.icon(key: const Key('opp-complete'), onPressed: _busy ? null : _complete, icon: const Icon(Icons.task_alt),
                              label: Text(l.oppComplete)),
                        OutlinedButton.icon(key: const Key('opp-cancel'), onPressed: _busy ? null : _cancel, icon: const Icon(Icons.cancel_outlined),
                            label: Text(l.oppCancel)),
                      ]),
                    ],
                    if (_owner || widget.admin) ...[
                      const SizedBox(height: 12),
                      Text(l.oppApplications, style: Theme.of(context).textTheme.titleMedium),
                      if (_apps.isEmpty) Text(l.oppNoApplications, key: const Key('opp-no-apps')),
                      for (final a in _apps) _appCard(l, lang, a, charitySide: true),
                    ],
                    if (me?.orgType == OrgType.volunteerProvider) ...[
                      if (_mine != null) _appCard(l, lang, _mine!, charitySide: false),
                      if (o.myApplicationId == null && o.status == OpportunityStatus.open && now.isBefore(o.start))
                        FilledButton.icon(key: const Key('opp-apply'), onPressed: () async {
                          await context.push('/opportunities/${o.id}/apply');
                          await _load();
                        }, icon: const Icon(Icons.how_to_reg_outlined), label: Text(l.appApply)),
                    ],
                  ]),
                ),
        ),
      ),
    );
  }
}

/// Provider: apply with participants, contact (prefilled from the profile) and the declaration (FR-USVR-06).
class ApplyScreen extends ConsumerStatefulWidget {
  const ApplyScreen({super.key, required this.opportunityId});

  final String opportunityId;

  @override
  ConsumerState<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends ConsumerState<ApplyScreen> {
  late final _count = TextEditingController(text: '${_me(ref)?.participantCount ?? ''}');
  final _note = TextEditingController();
  late final _name = TextEditingController(text: _me(ref)?.contactPersonName ?? '');
  late final _phone = TextEditingController(text: _me(ref)?.phone ?? '');
  bool _declared = false;
  bool _saving = false;
  final String _crid = newClientRequestId();
  Map<String, String> _errors = {};

  Future<void> _send() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _errors = {};
    });
    try {
      await ref.read(volunteerRepositoryProvider).apply(widget.opportunityId,
          ApplicationInput(participantCount: int.tryParse(_count.text.trim()), contactName: _name.text, contactPhone: normalizeDigits(_phone.text),
              declaration: _declared, note: _note.text),
          clientRequestId: _crid);
      if (!mounted) return;
      showToast(context, l.appSent);
      context.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {for (final f in e.fields) f.field: f.code == 'FIELD_REQUIRED' ? l.fieldRequired : l.fieldInvalidFormat});
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.appApply, key: const Key('apply-title'))),
      body: SafeArea(
        child: FormScroll(children: [
          TextField(key: const Key('apply-count'), controller: _count, keyboardType: TextInputType.number,
              inputFormatters: const [DigitNormalizingFormatter()], decoration: InputDecoration(labelText: l.appCount, errorText: _errors['participant_count'])),
          TextField(key: const Key('apply-note'), controller: _note, maxLength: 500, minLines: 1, maxLines: 3,
              decoration: InputDecoration(labelText: l.appNote, errorText: _errors['note'])),
          TextField(key: const Key('apply-name'), controller: _name, maxLength: 100,
              decoration: InputDecoration(labelText: l.appContactName, errorText: _errors['contact_name'])),
          TextField(key: const Key('apply-phone'), controller: _phone, keyboardType: TextInputType.phone,
              inputFormatters: [const DigitNormalizingFormatter(), FilteringTextInputFormatter.allow(RegExp(r'[0-9+]'))],
              decoration: InputDecoration(labelText: l.appContactPhone, errorText: _errors['contact_phone'])),
          CheckboxListTile(
            key: const Key('apply-declaration'),
            contentPadding: EdgeInsets.zero,
            value: _declared,
            onChanged: (v) => setState(() => _declared = v ?? false),
            title: Text(l.appDeclaration),
            subtitle: _errors['declaration_accepted'] == null ? null : Text(_errors['declaration_accepted']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
          BusyButton(key: const Key('apply-send'), label: l.appApply, busy: _saving, onPressed: _send, icon: Icons.send),
        ]),
      ),
    );
  }
}

/// Provider: browse Open future opportunities (FR-USVR-04): search, date range, distance from the profile pin.
class BrowseOpportunitiesScreen extends ConsumerStatefulWidget {
  const BrowseOpportunitiesScreen({super.key});

  @override
  ConsumerState<BrowseOpportunitiesScreen> createState() => _BrowseOpportunitiesScreenState();
}

class _BrowseOpportunitiesScreenState extends ConsumerState<BrowseOpportunitiesScreen> {
  final _q = TextEditingController();
  String _query = '';
  int? _km;
  DateTime? _from;
  DateTime? _to;

  Future<void> _dates() async {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final pick = ref.read(datePickerProvider);
    final from = await pick(context, initial: today, first: today, last: today.add(const Duration(days: 365)));
    if (from == null || !mounted) return;
    final to = await pick(context, initial: from, first: from, last: today.add(const Duration(days: 365)));
    setState(() {
      _from = from;
      _to = to;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final hasPin = _me(ref)?.latitude != null;
    return Scaffold(
      appBar: AppBar(title: Text(l.homeFindOpportunities, key: const Key('browse-opps-title'))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: TextField(
              key: const Key('opps-search'),
              controller: _q,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _query = v),
              decoration: InputDecoration(labelText: l.oppSearch, prefixIcon: const Icon(Icons.search)),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              ActionChip(key: const Key('opps-dates'), avatar: const Icon(Icons.date_range),
                  label: Text(_from == null ? l.oppDate : l.impactPeriod(formatShortDate(_from!, lang), formatShortDate(_to ?? _from!, lang))),
                  onPressed: _dates),
              if (hasPin)
                for (final km in [null, 5, 10, 25])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: ChoiceChip(key: Key('opps-km-${km ?? 'any'}'), label: Text(km == null ? l.oppAnyDistance : l.oppWithinKm('$km')),
                        selected: _km == km, onSelected: (_) => setState(() => _km = km)),
                  ),
            ]),
          ),
          Expanded(
            child: PagedList<Opportunity>(
              loadKey: (_query, _km, _from, _to),
              load: (ref, page) => ref.read(volunteerRepositoryProvider)
                  .browse(filters: BrowseFilters(q: _query, from: _from, to: _to, maxKm: _km), page: page),
              emptyText: l.oppBrowseEmpty,
              itemBuilder: (context, o, reload) => OpportunityTile(opportunity: o, onTap: () async {
                await context.push('/opportunities/${o.id}');
                await reload();
              }),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Provider: my applications with outcomes, attended counts and the charity contact after acceptance (FR-USVR-11/12).
class MyApplicationsScreen extends ConsumerWidget {
  const MyApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.homeMyApplications, key: const Key('my-apps-title'))),
      body: SafeArea(
        child: PagedList<Application>(
          load: (ref, page) => ref.read(volunteerRepositoryProvider).myApplications(page: page),
          emptyText: l.appNone,
          itemBuilder: (context, a, reload) => ListTile(
            key: Key('my-app-${a.id}'),
            title: Text(a.opportunityTitle ?? ''),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${appStatusName(l, a.status)} · ${l.appParticipants('${a.participantCount}')}'),
              if (a.contact != null) Text(l.appContact(a.contact!.name, a.contact!.phone)),
              if (a.attendedCount != null) Text(l.appAttendedLine('${a.attendedCount}')),
            ]),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await context.push('/opportunities/${a.opportunityId}');
              await reload();
            },
          ),
        ),
      ),
    );
  }
}
