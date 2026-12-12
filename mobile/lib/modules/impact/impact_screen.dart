import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/theme.dart';
import '../offers/offers_screens.dart';
import '../../core/widgets.dart';
import 'impact_api.dart';

/// Impact for one organization: completed donations only, per unit,
/// verified figures vs estimates.
class ImpactScreen extends StatefulWidget {
  /// Business (donated) or charity (received) (FR-ITR-02).
  final bool donor;
  const ImpactScreen({super.key, this.donor = false});

  @override
  State<ImpactScreen> createState() => _ImpactScreenState();
}

class _ImpactScreenState extends State<ImpactScreen> with LiveLoad {
  int _period = 1;
  int _format = -1;
  DateTime? _from, _to;
  bool _tried = false;
  bool _working = false;
  Map<String, dynamic> _impact = const {};

  @override
  Future<void> fetch() async {
    final now = DateTime.now();
    _impact = await ImpactApi.mine(now.subtract(Duration(days: const [6, 29, 364][_period])), now);
  }

  double _sum(Iterable<Map> rows, String key) => rows.fold(0.0, (a, r) => a + num0(r[key]));
  Iterable<Map> get _totals => (_impact['verified_totals'] as List? ?? const []).cast<Map>();
  Iterable<Map> get _estimates => (_impact['estimates'] as List? ?? const []).cast<Map>();

  bool get _datesBad => _from == null || _to == null || _to!.isBefore(_from!);

  Future<void> _report(int format) async {
    if (_datesBad) {
      setState(() => _tried = true);
      return;
    }
    final f = format == 0 ? 'PDF' : 'CSV';
    setState(() {
      _working = true;
      _format = -1;
    });
    var ready = true;
    final ok = await attempt(context, () async {
      final id = await ImpactApi.generateReport(f, from: _from, to: _to);
      if (Backend.live) ready = await ImpactApi.saveReport(id, f);
    });
    if (!mounted) return;
    setState(() => _working = false);
    if (!ok) return;
    if (!ready) {
      snack(context, tr(context, 'The report is still being prepared. Try again in a moment.', 'ما زال التقرير قيد الإعداد. حاول بعد قليل.'));
      return;
    }
    setState(() => _format = format);
  }

  @override
  Widget build(BuildContext context) {
    // [confirmed, completed, cancelled, kg, pieces, boxes, litres, meals]
    const data = [
      ['2', '1', '0', '18', '40', '3', '0', '36'],
      ['9', '7', '1', '74', '160', '23', '12', '148'],
      ['61', '55', '4', '605', '1,240', '188', '96', '1,210'],
    ];
    final live = Backend.live;
    String unitSum(String u) => qty(_sum(_totals.where((r) => r['unit'] == u), 'quantity'));
    final meals = _estimates.where((e) => e['metric'] == 'MEALS');
    final d = live
        ? [
            '${_impact['donations_confirmed'] ?? 0}',
            '${_impact['donations_completed'] ?? 0}',
            '${_impact['donations_cancelled'] ?? 0}',
            unitSum('KG'), unitSum('PIECES'), unitSum('BOXES'), unitSum('LITRES'),
            meals.isEmpty ? '–' : qty(_sum(meals, 'value')),
          ]
        : data[_period];
    // Live: one line per category, each unit on its own (FR-ITR-01).
    final byCat = <(String, String)>[
      for (var i = 0; i < catCodes.length; i++)
        if (_totals.any((r) => r['category'] == catCodes[i]))
          (
            categories(context)[i],
            [
              for (var u = 0; u < unitCodes.length; u++)
                if (_totals.any((r) => r['category'] == catCodes[i] && r['unit'] == unitCodes[u]))
                  '${qty(_sum(_totals.where((r) => r['category'] == catCodes[i] && r['unit'] == unitCodes[u]), 'quantity'))} ${units(context)[u]}',
            ].join(' · ')
          ),
    ];
    final wait = busy(context);
    final verified = Pill(tr(context, 'Verified', 'موثّق'), tone: Tone.sky);
    return AppPage(
      center: true,
      title: tr(context, 'Impact', 'الأثر'),
      kicker: live ? Backend.myName : (widget.donor ? 'Al-Reef Bakery' : Demo.charityIn(context)),
      children: wait ?? [
        Seg(
          items: [tr(context, 'Week', 'أسبوع'), tr(context, 'Month', 'شهر'), tr(context, 'Year', 'سنة')],
          index: _period,
          onChanged: (i) {
            setState(() => _period = i);
            if (live) reload();
          },
        ),
        StatBand([
          (d[0], tr(context, 'confirmed', 'مؤكدة')),
          (d[1], tr(context, 'completed', 'مكتملة')),
          (d[2], tr(context, 'cancelled', 'ملغاة')),
        ]),
        Label(widget.donor ? tr(context, 'Donated', 'المتبرَّع به') : tr(context, 'Received', 'المستلم')),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final u in [
                (tr(context, 'kg', 'كغ'), d[3]),
                (tr(context, 'pieces', 'قطع'), d[4]),
                (tr(context, 'boxes', 'صناديق'), d[5]),
                (tr(context, 'litres', 'لتر'), d[6]),
              ])
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                  child: Row(
                    children: [
                      Expanded(child: Text(u.$1, style: F.body(context))),
                      Text(u.$2, style: F.number(context, size: 18)),
                      const SizedBox(width: 10),
                      verified,
                    ],
                  ),
                ),
            ],
          ),
        ),
        Text(tr(context, 'Units are never added together.', 'لا تُجمع الوحدات المختلفة.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        // Totals per category (FR-ITR-01), each in its own units.
        Label(tr(context, 'By category', 'حسب الفئة')),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            if (live && byCat.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(tr(context, 'No completed donations in this period', 'لا تبرعات مكتملة في هذه الفترة'),
                    style: F.body(context, size: 13, color: C.muted)),
              ),
            for (final r in live ? byCat : [
              (tr(context, 'Cooked food', 'طعام مطبوخ'), tr(context, '23 boxes · 12 litres', '23 صندوقاً · 12 لتراً')),
              (tr(context, 'Packaged food', 'طعام معلّب'), tr(context, '160 pieces', '160 قطعة')),
              (tr(context, 'Fresh produce', 'خضار وفواكه'), tr(context, '74 kg', '74 كغ')),
              (tr(context, 'Clothing', 'ملابس'), tr(context, '15 pieces', '15 قطعة')),
            ])
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(children: [
                  Expanded(child: Text(r.$1, style: F.body(context))),
                  Text(r.$2, style: F.body(context, w: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
        Label(tr(context, 'Estimated', 'تقديري')),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(tr(context, 'Meals', 'وجبات'), style: F.body(context))),
                Text(d[7], style: F.number(context, size: 18)),
                const SizedBox(width: 10),
                Pill(tr(context, 'Estimated', 'تقديري'), tone: Tone.gold),
              ]),
              const SizedBox(height: 4),
              Text(
                  live && meals.isNotEmpty && (meals.first['factors'] as List? ?? const []).isNotEmpty
                      ? tr(context, 'Food kg ÷ ${((meals.first['factors'] as List).first as Map)['value']}',
                          'كغ الطعام ÷ ${((meals.first['factors'] as List).first as Map)['value']}')
                      : tr(context, 'Food kg ÷ 0.5', 'كغ الطعام ÷ 0.5'),
                  style: F.body(context, size: 11.5, color: C.muted)),
            ],
          ),
        ),
        Label(tr(context, 'Report', 'تقرير')),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'From', 'من'), onPicked: (d) => setState(() => _from = d))),
          const SizedBox(width: 10),
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'To', 'إلى'), onPicked: (d) => setState(() => _to = d))),
        ]),
        if (_tried && _datesBad)
          Text(tr(context, 'Pick a start and an end on or after it', 'اختر بداية ونهاية في يومها أو بعده'),
              style: F.body(context, size: 12, color: C.alert)),
        BtnPair(
          Btn('PDF', onTap: () => _report(0)),
          Btn('CSV', kind: BtnKind.outline, onTap: () => _report(1)),
        ),
        if (_working) const Center(child: CircularProgressIndicator(color: C.gold)),
        if (_format >= 0)
          Notice(tr(context, 'Report ready to share.', 'التقرير جاهز للمشاركة.'),
              tone: Tone.sky, icon: Icons.ios_share_rounded),
      ],
    );
  }
}
