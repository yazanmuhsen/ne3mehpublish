import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';

import 'backend.dart';
import 'demo.dart';
import 'pickers.dart';
import 'theme.dart';

// ---------------------------------------------------------------------------
// Page layout
// ---------------------------------------------------------------------------

/// A page: back button, small gold kicker, big title, gold rule, then content.
/// The title stays at the top; the gold line grows as you scroll down the page.
class AppPage extends StatefulWidget {
  final String title;
  final String? kicker;
  final List<Widget> children;
  final bool back;
  final Widget? trailing;
  final double gap;
  final bool center; // title centered (back and trailing stay at the sides)

  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.kicker,
    this.back = true,
    this.trailing,
    this.gap = 14,
    this.center = false,
  });

  @override
  State<AppPage> createState() => _AppPageState();
}

class _AppPageState extends State<AppPage> {
  final _progress = ValueNotifier<double>(0);

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollMetrics m) {
    if (m.axis != Axis.vertical) return false;
    final v = m.maxScrollExtent <= 0 ? 0.0 : (m.pixels / m.maxScrollExtent).clamp(0.0, 1.0);
    // The list can report new sizes while the page is being laid out; a
    // rebuild may not start then, so the bar moves right after the frame.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _progress.value = v;
      });
    } else {
      _progress.value = v;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final back = widget.back, kicker = widget.kicker, trailing = widget.trailing;
    final items = <Widget>[];
    for (var i = 0; i < widget.children.length; i++) {
      if (i > 0) items.add(SizedBox(height: widget.gap));
      items.add(widget.children[i]);
    }
    return Scaffold(
      backgroundColor: C.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              child: widget.center
                  ? Stack(alignment: Alignment.center, children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: back ? 52 : 0),
                        child: Column(children: [
                          if (kicker != null) ...[
                            Text(kicker.toUpperCase(), style: F.caps(context)),
                            const SizedBox(height: 4),
                          ],
                          Text(widget.title,
                              textAlign: TextAlign.center, style: F.display(context, size: 32)),
                        ]),
                      ),
                      if (back)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: RoundIcon(
                            icon: Icons.arrow_back_ios_new_rounded,
                            label: tr(context, 'Back', 'رجوع'),
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                      if (trailing != null) Align(alignment: AlignmentDirectional.centerEnd, child: trailing),
                    ])
                  : Row(
              children: [
                if (back) ...[
                  RoundIcon(
                    icon: Icons.arrow_back_ios_new_rounded,
                    label: tr(context, 'Back', 'رجوع'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kicker != null) ...[
                        Text(kicker.toUpperCase(), style: F.caps(context)),
                        const SizedBox(height: 4),
                      ],
                      Text(widget.title, style: F.display(context, size: back ? 28 : 34)),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
              child: ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, p, _) => GoldRule(progress: p),
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (n) => n.depth == 0 && _onScroll(n.metrics),
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) => n.depth == 0 && _onScroll(n.metrics),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 36),
                    children: items,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A gold line over a thin hairline, used under titles. It starts short and
/// grows to the full width as [progress] goes from 0 to 1 (page scroll).
class GoldRule extends StatelessWidget {
  final double progress;
  const GoldRule({super.key, this.progress = 0});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = 36 + (box.maxWidth - 36) * progress;
      return SizedBox(
        height: 2,
        child: Stack(children: [
          Positioned(left: 0, right: 0, top: 0.5, child: Container(height: 1, color: C.line)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: w,
            height: 2,
            color: C.gold,
          ),
        ]),
      );
    });
  }
}

/// Small gold capitals above a group, like a ledger heading.
class Label extends StatelessWidget {
  final String text;
  const Label(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: F.caps(context));
  }
}

class RoundIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool dot;

  const RoundIcon({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.dot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: C.white,
        shape: const CircleBorder(side: BorderSide(color: C.line)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 19, color: C.navy),
                if (dot)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: C.gold, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color border;
  final double borderWidth;
  /// Navy and gold frame: only for things that need your attention now.
  final bool attention;
  final VoidCallback? onTap;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = C.white,
    this.border = C.goldLine,
    this.borderWidth = 1.2,
    this.attention = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inner = Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(attention ? 13 : 16),
        side: BorderSide(color: attention ? C.gold : border, width: attention ? 1 : borderWidth),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    return attention ? NavyGoldFrame(child: inner) : inner;
  }
}

/// The house frame: a thick navy border with a thin gold line inside it.
class NavyGoldFrame extends StatelessWidget {
  final Widget child;
  const NavyGoldFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: C.navy, width: 2.5),
      ),
      child: child,
    );
  }
}

/// A list card: title, subtitle, optional pill and chevron.
class RowCard extends StatelessWidget {
  final String title;
  final String? sub;
  final String? note;
  final Widget? pill;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool attention;

  const RowCard({
    super.key,
    required this.title,
    this.sub,
    this.note,
    this.pill,
    this.leading,
    this.onTap,
    this.attention = false,
  });

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: onTap,
      attention: attention,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: F.body(context, size: 15, w: FontWeight.w600)),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(sub!, style: F.body(context, size: 12.5, color: C.muted)),
                ],
                if (note != null) ...[
                  const SizedBox(height: 3),
                  Text(note!,
                      style: F.body(context, size: 12.5, color: C.goldInk, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          if (pill != null) ...[const SizedBox(width: 8), pill!],
          if (onTap != null)
            const Icon(Icons.chevron_right_rounded, color: C.line2, size: 22),
        ],
      ),
    );
  }
}

/// Coloured box for short messages.
class Notice extends StatelessWidget {
  final String text;
  final Tone tone;
  final IconData? icon;
  final Widget? action;

  const Notice(this.text, {super.key, this.tone = Tone.gold, this.icon, this.action});

  @override
  Widget build(BuildContext context) {
    final t = toneColors(tone);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: t.$1, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: t.$2),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(text, style: F.body(context, size: 13, color: t.$2))),
            ],
          ),
          if (action != null) ...[const SizedBox(height: 10), action!],
        ],
      ),
    );
  }
}

/// Big success / result block.
class Done extends StatelessWidget {
  final String title;
  final String? sub;
  final bool dark;

  const Done(this.title, {super.key, this.sub, this.dark = false});

  @override
  Widget build(BuildContext context) {
    const fg = C.navy; // success blocks are always light (no dark navy)
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
      decoration: BoxDecoration(
        color: C.greenSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: C.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: C.green),
          ),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: F.display(context, size: 26, color: fg)),
          if (sub != null) ...[
            const SizedBox(height: 6),
            Text(sub!,
                textAlign: TextAlign.center,
                style: F.body(context, size: 13, color: C.muted)),
          ],
        ],
      ),
    );
  }
}

class EmptyBox extends StatelessWidget {
  final String text;
  const EmptyBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line2),
      ),
      child: Text(text,
          textAlign: TextAlign.center, style: F.body(context, size: 13, color: C.muted)),
    );
  }
}

// ---------------------------------------------------------------------------
// Pills and tones
// ---------------------------------------------------------------------------

enum Tone { navy, gold, sky, alert, mist, green }

(Color, Color) toneColors(Tone t) {
  return switch (t) {
    Tone.navy => (C.navy, C.paper),
    Tone.gold => (C.goldSoft, C.goldInk),
    Tone.sky => (C.sky, C.skyInk),
    Tone.alert => (C.alertSoft, C.alert),
    Tone.mist => (C.mist, C.muted),
    Tone.green => (C.greenSoft, C.green),
  };
}

class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  final IconData? icon;

  const Pill(this.text, {super.key, this.tone = Tone.sky, this.icon});

  @override
  Widget build(BuildContext context) {
    final t = toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: t.$1, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: t.$2), const SizedBox(width: 4)],
          Text(text, style: F.body(context, size: 11, color: t.$2, w: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

enum BtnKind { primary, gold, outline, danger, ghost }

class Btn extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final BtnKind kind;
  final IconData? icon;
  /// Thick gold border, for the one main "create" action on a page.
  final bool strong;

  const Btn(this.text, {super.key, this.onTap, this.kind = BtnKind.primary, this.icon, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    Color bg = C.blue;
    Color fg = C.white;
    BorderSide side = BorderSide.none;
    switch (kind) {
      case BtnKind.primary:
        // main action: white with a navy outline
        bg = C.white;
        fg = C.navy;
        side = const BorderSide(color: C.navy, width: 1.8);
        break;
      case BtnKind.gold:
        bg = C.gold;
        fg = C.white;
        break;
      case BtnKind.outline:
        bg = Colors.transparent;
        fg = C.navy;
        side = const BorderSide(color: C.goldLine, width: 1.4);
        break;
      case BtnKind.danger:
        bg = Colors.transparent;
        fg = C.alert;
        side = const BorderSide(color: C.alert);
        break;
      case BtnKind.ghost:
        bg = Colors.transparent;
        fg = C.goldInk;
        break;
    }
    if (disabled && kind != BtnKind.ghost) {
      bg = C.mist;
      fg = C.muted;
      side = BorderSide.none;
    }
    if (strong && !disabled) side = const BorderSide(color: C.gold, width: 3);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: side);
    final button = SizedBox(
      width: double.infinity,
      height: kind == BtnKind.ghost ? 44 : 52,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
                Flexible(
                  child: Text(text,
                      overflow: TextOverflow.ellipsis, style: F.button(context, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return button;
  }
}

/// Two buttons side by side.
class BtnPair extends StatelessWidget {
  final Widget left;
  final Widget right;
  const BtnPair(this.left, this.right, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 10),
        Expanded(child: right),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------

InputDecoration fieldDeco({String? hint, String? error, Widget? suffix}) {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    errorText: error,
    filled: true,
    fillColor: C.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    suffixIcon: suffix,
    hintStyle: const TextStyle(color: Color(0xFF9A9C9F)),
    border: b(C.line2),
    enabledBorder: b(C.line2),
    disabledBorder: b(C.line),
    focusedBorder: b(C.gold, 1.6),
    errorBorder: b(C.alert),
    focusedErrorBorder: b(C.alert, 1.6),
  );
}

/// Whether a form field must be filled. Shown inside the empty field as its
/// placeholder ("Required" / "Optional"), or next to the title of a choice group.
enum Need { required, optional }

String needText(BuildContext c, Need n) =>
    n == Need.required ? tr(c, 'Required', 'مطلوب') : tr(c, 'Optional', 'اختياري');

/// Title above a group of choices, with "Required" / "Optional" beside it.
class FieldTitle extends StatelessWidget {
  final String text;
  final Need? need;
  const FieldTitle(this.text, {super.key, this.need});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(text, style: F.body(context, size: 13, w: FontWeight.w500)),
      if (need != null) ...[
        const SizedBox(width: 8),
        Text(needText(context, need!),
            style: F.body(context, size: 11.5, color: need == Need.required ? C.goldInk : C.muted)),
      ],
    ]);
  }
}

class Field extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController? controller;
  final String? initial;
  final TextInputType? keyboard;
  final int maxLines;
  final int? maxLength;
  final String? error;
  final ValueChanged<String>? onChanged;
  final bool obscure;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;
  final String? help;
  final Need? need;

  const Field({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.initial,
    this.keyboard,
    this.maxLines = 1,
    this.maxLength,
    this.error,
    this.onChanged,
    this.obscure = false,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.suffix,
    this.help,
    this.need,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: F.body(context, size: 13, w: FontWeight.w500)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          initialValue: controller == null ? initial : null,
          keyboardType: keyboard,
          maxLines: obscure ? 1 : maxLines,
          maxLength: maxLength,
          obscureText: obscure,
          enabled: enabled,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          style: F.body(context, size: 15),
          decoration: fieldDeco(
              hint: hint ?? (need == null ? null : needText(context, need!)), error: error, suffix: suffix),
        ),
        if (help != null) ...[
          const SizedBox(height: 4),
          Text(help!, style: F.body(context, size: 11.5, color: C.muted)),
        ],
      ],
    );
  }
}

/// A date field that opens the calendar.
class DateField extends StatefulWidget {
  final String label;
  final String? error;
  final ValueChanged<DateTime>? onPicked;
  final String? help;
  final Need? need;
  final DateTime? initial;
  /// Latest date that can be picked (e.g. the needed-by date).
  final DateTime? last;
  /// Past dates allowed (reports and filters); forms never allow them.
  final bool pastOk;

  const DateField(
      {super.key,
      required this.label,
      this.error,
      this.onPicked,
      this.help,
      this.need,
      this.initial,
      this.last,
      this.pastOk = false});

  @override
  State<DateField> createState() => _DateFieldState();
}

class _DateFieldState extends State<DateField> {
  late final _ctl = TextEditingController(text: widget.initial == null ? '' : fmtDate(widget.initial!));

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final first = widget.pastOk ? DateTime(2025) : DateTime(now.year, now.month, now.day);
    final last = widget.last ?? (widget.pastOk ? DateTime(now.year, now.month, now.day) : DateTime(now.year + 2));
    final d = await showDatePicker(
      context: context,
      initialDate: widget.initial != null && !widget.initial!.isBefore(first) && !widget.initial!.isAfter(last)
          ? widget.initial!
          : (last.isBefore(first) ? first : (now.isAfter(last) ? last : now)),
      firstDate: first,
      lastDate: last.isBefore(first) ? first : last,
    );
    if (d == null) return;
    setState(() => _ctl.text = fmtDate(d));
    widget.onPicked?.call(d);
  }

  @override
  Widget build(BuildContext context) {
    return Field(
      label: widget.label,
      controller: _ctl,
      readOnly: true,
      onTap: _pick,
      error: widget.error,
      help: widget.help,
      hint: widget.need == null ? tr(context, 'Pick a date', 'اختر التاريخ') : needText(context, widget.need!),
      suffix: const Icon(Icons.calendar_today_outlined, size: 18, color: C.goldInk),
    );
  }
}

/// Segmented switch, e.g. Offers | Drafts | Attention.
class Seg extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;

  const Seg({super.key, required this.items, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Material(
                color: i == index ? C.white : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(i),
                  child: SizedBox(
                    height: 40,
                    child: Center(
                      child: Text(
                        items[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.body(context,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: i == index ? C.navy : C.muted),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pills you can choose from (one or many).
class Choices extends StatelessWidget {
  final List<String> items;
  final Set<int> selected;
  final ValueChanged<int> onTap;

  const Choices({super.key, required this.items, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < items.length; i++)
          _ChoicePill(text: items[i], on: selected.contains(i), onTap: () => onTap(i)),
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onTap;

  const _ChoicePill({required this.text, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(side: BorderSide(color: on ? C.blue : C.line2));
    return Material(
      color: on ? C.blue : C.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(text,
              style: F.body(context,
                  size: 13, w: FontWeight.w600, color: on ? C.white : C.navy)),
        ),
      ),
    );
  }
}

/// Yes / No toggle on one line.
class YesNo extends StatelessWidget {
  final String label;
  final bool? value;
  final ValueChanged<bool> onChanged;

  const YesNo({super.key, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: F.body(context))),
        SizedBox(
          width: 150,
          child: Seg(
            items: [tr(context, 'Yes', 'نعم'), tr(context, 'No', 'لا')],
            index: value == null ? -1 : (value! ? 0 : 1),
            onChanged: (i) => onChanged(i == 0),
          ),
        ),
      ],
    );
  }
}

class Stars extends StatelessWidget {
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  const Stars({super.key, required this.value, this.onChanged, this.size = 26});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          InkResponse(
            onTap: onChanged == null ? null : () => onChanged!(i),
            radius: 20,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.star_rounded,
                  size: size, color: i <= value ? C.gold : C.line2),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Data display
// ---------------------------------------------------------------------------

/// Label / value rows inside a card.
class KvList extends StatelessWidget {
  final List<(String, String)> rows;
  const KvList(this.rows, {super.key});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : const Border(bottom: BorderSide(color: C.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(rows[i].$1, style: F.body(context, size: 13, color: C.muted)),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(rows[i].$2,
                        textAlign: TextAlign.end,
                        style: F.body(context, size: 13, w: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Navy band of big numbers.
class StatBand extends StatelessWidget {
  final List<(String, String)> items;
  final String? caption;
  const StatBand(this.items, {super.key, this.caption});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (caption != null) ...[
            Text(caption!.toUpperCase(), style: F.caps(context)),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              for (final it in items)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.$1, style: F.number(context, size: 30, color: C.gold)),
                      const SizedBox(height: 6),
                      Text(it.$2,
                          style: F.body(context, size: 11.5, color: C.muted)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small number tile (taps to somewhere).
class Tile extends StatelessWidget {
  final String number;
  final String label;
  final bool highlight;
  final VoidCallback? onTap;

  const Tile(this.number, this.label, {super.key, this.highlight = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: onTap,
      color: highlight ? C.goldSoft : C.white,
      border: highlight ? const Color(0xFFE9D3A8) : C.goldLine,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(number, style: F.number(context, size: 26)),
          const SizedBox(height: 6),
          Text(label,
              maxLines: 2,
              style: F.body(context, size: 12, w: FontWeight.w600, height: 1.25)),
        ],
      ),
    );
  }
}

class Tiles extends StatelessWidget {
  final List<Widget> tiles;
  const Tiles(this.tiles, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

class Bar extends StatelessWidget {
  final double value;
  final Color color;
  final Color back;
  final double height;

  const Bar(this.value,
      {super.key, this.color = C.gold, this.back = C.mist, this.height = 6});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: back,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

/// Vertical timeline of (title, when).
class Timeline extends StatelessWidget {
  final List<(String, String)> items;
  const Timeline(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: i == items.length - 1 ? C.gold : C.navy,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (i < items.length - 1) Container(width: 2, height: 36, color: C.line),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].$1, style: F.body(context, size: 13.5, w: FontWeight.w600)),
                      Text(items[i].$2, style: F.body(context, size: 12, color: C.muted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Logos
// ---------------------------------------------------------------------------

class Wordmark extends StatelessWidget {
  final double height;
  const Wordmark({super.key, this.height = 28});

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/ne3meh_word.png', height: height, fit: BoxFit.contain);
  }
}

/// Organization logo inside the gold and navy ring.
/// An organization's logo as a rounded square. Uploaded logos (only Tkiyet Um Ali
/// in the demo) show the image; others show their initials on their own colour.
class LogoRing extends StatelessWidget {
  final double size;
  final String? initials;
  final bool charityLogo;

  const LogoRing({super.key, this.size = 104, this.initials, this.charityLogo = false});

  // Sample organizations' logo colours.
  static const _colors = {
    'AR': Color(0xFFC56A1C), // Al-Reef Bakery
    'SR': Color(0xFF9A3B1B), // Sahtain Restaurant
    'GB': Color(0xFF2E7D4F), // Green Basket Market
    'DA': Color(0xFF6A3F8A), // Dar Al-Hanan
    'AA': Color(0xFF8A6D1F), // Al-Amal Society
    'AV': Color(0xFF14254A), // Amman Valley University
    'OT': Color(0xFF5E7A33), // Olive Tree Café
    'ZK': Color(0xFF7A5520), // Zaytoun Kitchen
    'BH': Color(0xFFA0482E), // Bab Al-Hara Sweets
    'FF': Color(0xFF3F7A5A), // Fresh Fields Grocery
    'AW': Color(0xFF4A5E8A), // Al-Wadi Dairy
    'NP': Color(0xFF8A4A6A), // Nour Pastry
    'JC': Color(0xFF5B606B), // Jabal Café
    'WT': Color(0xFF7A3E12), // Waqf Thareed (demo)
  };

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.24);
    if (charityLogo && !Demo.thareed) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: C.white, borderRadius: radius, border: Border.all(color: C.line)),
        padding: EdgeInsets.all(size * 0.12),
        child: Image.asset('assets/tkiyet.png', fit: BoxFit.contain),
      );
    }
    final ini = (charityLogo ? 'WT' : initials ?? '').toUpperCase();
    final color = _colors[ini] ?? C.blue;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: radius),
      child: Text(ini,
          style: F.body(context, size: size * 0.36, w: FontWeight.w700, color: C.white, height: 1)),
    );
  }
}

/// Tags shown under an organization's name.
List<Widget> tagPills(BuildContext c, List<String> tags) {
  return [
    for (final t in tags)
      Pill(
        t == 'Verified'
            ? tr(c, 'Verified', 'موثّق')
            : t == 'Highly Rated'
                ? tr(c, 'Highly Rated', 'تقييم عالٍ')
                : t == 'Premium'
                    ? tr(c, 'Premium', 'مميّز')
                    : tr(c, 'Top Contributor', 'من أكبر المتبرعين'),
        tone: t == 'Verified'
            ? Tone.sky
            : t == 'Premium'
                ? Tone.navy
                : Tone.gold,
        icon: t == 'Verified'
            ? Icons.verified_rounded
            : t == 'Top Contributor'
                ? Icons.emoji_events_outlined
                : Icons.star_rounded,
      ),
  ];
}

// ---------------------------------------------------------------------------
// Sheets (confirm / reason)
// ---------------------------------------------------------------------------

Future<bool> confirmSheet(BuildContext c,
    {required String title, String? body, required String ok, String? back, bool danger = false}) async {
  final r = await showModalBottomSheet<bool>(
    context: c,
    backgroundColor: C.paper,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (s) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: F.display(s, size: 26)),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(body, style: F.body(s, color: C.muted)),
            ],
            const SizedBox(height: 18),
            Btn(ok,
                kind: danger ? BtnKind.danger : BtnKind.primary,
                onTap: () => Navigator.pop(s, true)),
            const SizedBox(height: 6),
            Btn(back ?? tr(s, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => Navigator.pop(s, false)),
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}

/// Asks for a reason. Returns null if cancelled.
Future<String?> reasonSheet(BuildContext c,
    {required String title,
    String? body,
    required String ok,
    String? back,
    bool required = true,
    bool danger = true}) {
  final ctl = TextEditingController();
  String? err;
  return showModalBottomSheet<String>(
    context: c,
    isScrollControlled: true,
    backgroundColor: C.paper,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (s) => StatefulBuilder(
      builder: (s, setS) => Padding(
        padding: EdgeInsets.fromLTRB(22, 24, 22, 16 + MediaQuery.of(s).viewInsets.bottom),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: F.display(s, size: 26)),
              if (body != null) ...[
                const SizedBox(height: 8),
                Text(body, style: F.body(s, color: C.muted)),
              ],
              const SizedBox(height: 16),
              Field(
                label: tr(s, 'Reason', 'السبب'),
                need: required ? Need.required : Need.optional,
                controller: ctl,
                maxLines: 3,
                maxLength: 500,
                error: err,
              ),
              const SizedBox(height: 10),
              Btn(ok,
                  kind: danger ? BtnKind.danger : BtnKind.primary,
                  onTap: () {
                    if (required && ctl.text.trim().isEmpty) {
                      setS(() => err = tr(s, 'Required', 'مطلوب'));
                      return;
                    }
                    Navigator.pop(s, ctl.text.trim());
                  }),
              const SizedBox(height: 6),
              Btn(back ?? tr(s, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => Navigator.pop(s)),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Role tabs
// ---------------------------------------------------------------------------

class TabItem {
  final IconData icon;
  final String en;
  final String ar;
  final Widget page;
  const TabItem(this.icon, this.en, this.ar, this.page);
}

/// Lets a page switch the bottom tab, e.g. Shell.of(context)?.call(2).
class ShellScope extends InheritedWidget {
  final void Function(int) switchTo;
  const ShellScope({super.key, required this.switchTo, required super.child});

  static void tab(BuildContext c, int i) {
    c.getInheritedWidgetOfExactType<ShellScope>()?.switchTo(i);
  }

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}

class RoleShell extends StatefulWidget {
  final List<TabItem> tabs;
  final bool dark;
  const RoleShell({super.key, required this.tabs, this.dark = false});

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    return ShellScope(
      switchTo: (i) => setState(() => _i = i),
      child: Scaffold(
        body: IndexedStack(index: _i, children: [for (final t in widget.tabs) t.page]),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final on = states.contains(WidgetState.selected);
              return F.body(context,
                  size: 11.5,
                  w: on ? FontWeight.w600 : FontWeight.w500,
                  color: dark ? (on ? C.white : const Color(0xFFAEB8CB)) : (on ? C.navy : C.muted));
            }),
          ),
          child: NavigationBar(
            selectedIndex: _i,
            onDestinationSelected: (i) => setState(() => _i = i),
            backgroundColor: dark ? C.navy : C.white,
            indicatorColor: dark ? C.gold : C.goldSoft,
            surfaceTintColor: Colors.transparent,
            height: 68,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              for (final t in widget.tabs)
                NavigationDestination(
                  icon: Icon(t.icon, color: dark ? const Color(0xFFAEB8CB) : C.muted),
                  selectedIcon: Icon(t.icon, color: dark ? C.white : C.blue),
                  label: tr(context, t.en, t.ar),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which kind of organization is using the app.
enum Role { charity, donor, provider }

/// The demo provider account is a university (institutional). An independent
/// account returns true here: it edits its own name and participant count,
/// and applies with at least 5 participants, up to that count (FR-OVAM-05,
/// FR-USVR-06). TODO(backend): read both from GET /me.
bool demoProviderIndependent() => false;
int demoProviderParticipants() => 12;


// ---------------------------------------------------------------------------
// Numbered stages: big, clear numbers, centered. The chosen one grows and turns
// gold; a gold line underneath grows with the stage. index -1 = none chosen
// (the "Past" view), and the line empties.
// ---------------------------------------------------------------------------

class StageScroller extends StatelessWidget {
  final List<(String, int)> stages; // name, count
  final int index;
  final ValueChanged<int> onChanged;
  const StageScroller({super.key, required this.stages, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final n = stages.length;
    const curve = Curves.easeOutBack;
    const dur = Duration(milliseconds: 420);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: Column(children: [
                    SizedBox(
                      height: 92,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: AnimatedScale(
                          scale: i == index ? 1 : 0.7,
                          duration: dur,
                          curve: curve,
                          alignment: Alignment.bottomCenter,
                          child: AnimatedOpacity(
                            opacity: i == index ? 1 : 0.4,
                            duration: dur,
                            child: Text('${i + 1}',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 86,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  color: i == index ? C.gold : C.navy,
                                  fontFeatures: const [ui.FontFeature.liningFigures()],
                                )),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 34,
                      child: Text(stages[i].$1,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: F.body(context,
                              size: 12.5,
                              height: 1.25,
                              w: i == index ? FontWeight.w600 : FontWeight.w400,
                              color: i == index ? C.navy : C.muted)),
                    ),
                    Text('${stages[i].$2}',
                        style: F.body(context, size: 12, w: FontWeight.w600, color: i == index ? C.gold : C.muted)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) => Container(
            height: 4,
            decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(4)),
            alignment: AlignmentDirectional.centerStart,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOutCubic,
              width: index < 0 ? 0 : box.maxWidth * (index + 1) / n,
              decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Past" button for a page's top-right corner: shows ended items when on.
class PastButton extends StatelessWidget {
  final bool on;
  final int count;
  final VoidCallback onTap;
  const PastButton({super.key, required this.on, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? C.navy : C.white,
      shape: StadiumBorder(side: BorderSide(color: on ? C.navy : C.line2)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.history_rounded, size: 17, color: on ? C.white : C.goldInk),
            const SizedBox(width: 6),
            Text('${tr(context, 'Past', 'السابقة')} · $count',
                style: F.body(context, size: 13, w: FontWeight.w600, color: on ? C.white : C.navy)),
          ]),
        ),
      ),
    );
  }
}

/// The one main action on a home page: a solid gold card with white text.
class GoldAction extends StatelessWidget {
  final String title;
  final String sub;
  final IconData icon;
  final VoidCallback onTap;
  const GoldAction({super.key, required this.title, required this.sub, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.gold,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: C.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: C.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: F.display(context, size: 24, color: C.white)),
                    Text(sub, style: F.body(context, size: 12.5, color: const Color(0xFFFBF3E3))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.white),
            ],
          ),
        ),
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// Shared form helpers (Part I §5)
// ---------------------------------------------------------------------------

/// Day/month/year, Western digits in both languages (BR-BIA-01).
String fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

String fmtTime(TimeOfDay t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

/// Eastern Arabic digits typed by the user become Western digits (BR-BIA-01).
String normalizeDigits(String v) {
  const east = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in v.split('')) {
    final i = east.indexOf(ch);
    b.write(i >= 0 ? '$i' : (ch == '٫' ? '.' : ch));
  }
  return b.toString();
}

/// Quantity rule (Part I §5): more than 0, at most 100000; whole numbers for
/// pieces and boxes; up to 2 decimals for kg and litres.
/// [unit]: 0 kg, 1 pieces, 2 boxes, 3 litres. Returns an error or null.
String? qtyError(BuildContext c, String text, int unit, {double? max}) {
  final v = normalizeDigits(text.trim());
  final q = double.tryParse(v);
  if (q == null || q <= 0) return tr(c, 'Enter a number above 0', 'أدخل رقماً أكبر من 0');
  if (q > (max ?? 100000)) {
    return max == null
        ? tr(c, 'Up to 100,000', 'حتى 100,000')
        : tr(c, 'Up to ${max % 1 == 0 ? max.toInt() : max}', 'حتى ${max % 1 == 0 ? max.toInt() : max}');
  }
  final whole = unit == 1 || unit == 2;
  if (whole && v.contains('.')) return tr(c, 'Whole numbers only', 'أرقام صحيحة فقط');
  if (!whole && v.contains('.') && v.split('.').last.length > 2) {
    return tr(c, 'Up to 2 decimals', 'حتى منزلتين عشريتين');
  }
  return null;
}

/// A time field that opens the clock.
class TimeField extends StatefulWidget {
  final String label;
  final TimeOfDay? initial;
  final ValueChanged<TimeOfDay>? onPicked;
  final String? error;
  final Need? need;
  const TimeField({super.key, required this.label, this.initial, this.onPicked, this.error, this.need});

  @override
  State<TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<TimeField> {
  late final _ctl = TextEditingController(text: widget.initial == null ? '' : fmtTime(widget.initial!));

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final t = await showTimePicker(context: context, initialTime: widget.initial ?? const TimeOfDay(hour: 9, minute: 0));
    if (t == null) return;
    setState(() => _ctl.text = fmtTime(t));
    widget.onPicked?.call(t);
  }

  @override
  Widget build(BuildContext context) {
    return Field(
      label: widget.label,
      controller: _ctl,
      readOnly: true,
      onTap: _pick,
      error: widget.error,
      hint: widget.need == null ? tr(context, 'Pick a time', 'اختر الوقت') : needText(context, widget.need!),
      suffix: const Icon(Icons.schedule_rounded, size: 18, color: C.goldInk),
    );
  }
}

/// One collection window: a date with a start and end time (Part I §5).
class TimeWindow {
  DateTime? date;
  TimeOfDay? start, end;
  TimeWindow({this.date, this.start, this.end});

  int? get _s => start == null ? null : start!.hour * 60 + start!.minute;
  int? get _e => end == null ? null : end!.hour * 60 + end!.minute;
  bool get complete => date != null && start != null && end != null;
  bool get endAfterStart => _s != null && _e != null && _e! > _s!;

  /// A new or changed window must not have ended already (one in progress is fine).
  bool get ended {
    if (!complete) return false;
    final now = DateTime.now();
    final endAt = DateTime(date!.year, date!.month, date!.day, end!.hour, end!.minute);
    return !endAt.isAfter(now);
  }

  bool overlaps(TimeWindow o) =>
      complete &&
      o.complete &&
      date!.year == o.date!.year &&
      date!.month == o.date!.month &&
      date!.day == o.date!.day &&
      _s! < o._e! &&
      o._s! < _e!; // touching is allowed
}

/// Checks a list of windows; returns one error per window (null = fine).
List<String?> windowErrors(BuildContext c, List<TimeWindow> ws, {DateTime? last}) {
  return [
    for (var i = 0; i < ws.length; i++)
      !ws[i].complete
          ? tr(c, 'Pick a date, a start and an end', 'اختر التاريخ والبداية والنهاية')
          : !ws[i].endAfterStart
              ? tr(c, 'End must be after start', 'يجب أن تكون النهاية بعد البداية')
              : ws[i].ended
                  ? tr(c, 'This time has already ended', 'انتهى هذا الوقت بالفعل')
              : (last != null && ws[i].date!.isAfter(last))
                  ? tr(c, 'Must be on or before ${fmtDate(last)}', 'يجب أن يكون في ${fmtDate(last)} أو قبله')
                  : [for (var j = 0; j < ws.length; j++) if (j != i && ws[i].overlaps(ws[j])) j].isNotEmpty
                      ? tr(c, 'Overlaps another time', 'يتداخل مع وقت آخر')
                      : null,
  ];
}

/// Editor for 1–10 collection windows (Part I §5).
class WindowsEditor extends StatefulWidget {
  final List<TimeWindow> windows;
  final bool showErrors;
  final DateTime? last;
  final VoidCallback? onChanged;
  const WindowsEditor({super.key, required this.windows, this.showErrors = false, this.last, this.onChanged});

  @override
  State<WindowsEditor> createState() => _WindowsEditorState();
}

class _WindowsEditorState extends State<WindowsEditor> {
  int _gen = 0; // rebuilds the fields after a removal

  void _changed() {
    setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ws = widget.windows;
    final errs = windowErrors(context, ws, last: widget.last);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < ws.length; i++) ...[
          Panel(
            key: ValueKey('w$_gen-$i'),
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(tr(context, 'Time ${i + 1}', 'الوقت ${i + 1}'),
                        style: F.body(context, size: 13, w: FontWeight.w600)),
                  ),
                  if (ws.length > 1)
                    IconButton(
                      tooltip: tr(context, 'Remove', 'إزالة'),
                      onPressed: () {
                        ws.removeAt(i);
                        _gen++;
                        _changed();
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ]),
                DateField(
                  label: tr(context, 'Date', 'التاريخ'),
                  need: Need.required,
                  initial: ws[i].date,
                  last: widget.last,
                  onPicked: (d) {
                    ws[i].date = d;
                    _changed();
                  },
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TimeField(
                      label: tr(context, 'From', 'من'),
                      need: Need.required,
                      initial: ws[i].start,
                      onPicked: (t) {
                        ws[i].start = t;
                        _changed();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TimeField(
                      label: tr(context, 'To', 'إلى'),
                      need: Need.required,
                      initial: ws[i].end,
                      onPicked: (t) {
                        ws[i].end = t;
                        _changed();
                      },
                    ),
                  ),
                ]),
                if (widget.showErrors && errs[i] != null) ...[
                  const SizedBox(height: 6),
                  Text(errs[i]!, style: F.body(context, size: 12, color: C.alert)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (ws.length < 10)
          Btn(tr(context, 'Add time', 'أضف وقتاً'), kind: BtnKind.outline, icon: Icons.add_rounded, onTap: () {
            ws.add(TimeWindow());
            _changed();
          }),
        Text(tr(context, '1 to 10 times. Times on the same day can touch but not overlap.',
                'من 1 إلى 10 أوقات. يمكن أن تتلاصق أوقات اليوم نفسه دون أن تتداخل.'),
            style: F.body(context, size: 11.5, color: C.muted)),
      ],
    );
  }
}

/// An address with its map pin, as a form holds it.
class Place {
  final TextEditingController address;
  double? lat, lng;
  Place({String? address, this.lat, this.lng}) : address = TextEditingController(text: address ?? '');

  /// The signed-in organization's own address (the default for a new post).
  factory Place.mine() => Place.of(Backend.me ?? const {});

  /// From server fields; [prefix] is "pickup_" on offers.
  factory Place.of(Map j, {String prefix = ''}) => Place(
        address: j['${prefix}address_text'] as String?,
        lat: (j['${prefix}latitude'] as num?)?.toDouble(),
        lng: (j['${prefix}longitude'] as num?)?.toDouble(),
      );

  bool get complete => address.text.trim().isNotEmpty && lat != null && lng != null;

  Map<String, Object?> json({String prefix = ''}) => {
        '${prefix}address_text': address.text.trim(),
        '${prefix}latitude': lat,
        '${prefix}longitude': lng,
      };
}

/// Address and map pin, filled in from the profile; a change applies only to
/// this one post (Part I §5).
class LocationField extends StatefulWidget {
  final String label;
  final String? help;
  /// Live: the address and pin this field edits.
  final Place? place;
  final bool showErrors;
  const LocationField({super.key, required this.label, this.help, this.place, this.showErrors = false});

  @override
  State<LocationField> createState() => _LocationFieldState();
}

class _LocationFieldState extends State<LocationField> {
  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final help = widget.help ??
        tr(context, 'From your profile. A change here applies only to this post.', 'من ملفك. التغيير هنا يخص هذا المنشور فقط.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (place == null)
          Field(
            label: widget.label,
            need: Need.required,
            initial: tr(context, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان'),
            maxLength: 200,
            help: help,
          )
        else
          Field(
            label: widget.label,
            need: Need.required,
            controller: place.address,
            maxLength: 200,
            help: help,
            onChanged: (_) => setState(() {}),
            error: widget.showErrors && place.address.text.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null,
          ),
        const SizedBox(height: 8),
        Btn(
            place == null || place.lat == null
                ? tr(context, 'Move map pin', 'حرّك الموقع على الخريطة')
                : '${tr(context, 'Move map pin', 'حرّك الموقع على الخريطة')} · ${place.lat!.toStringAsFixed(4)}, ${place.lng!.toStringAsFixed(4)}',
            kind: BtnKind.outline,
            icon: Icons.place_outlined,
            onTap: () async {
              if (place == null) {
                snack(context, tr(context, 'Pin saved', 'تم حفظ الموقع'));
                return;
              }
              final pin = await pickPin(context, initial: place.lat == null ? null : (place.lat!, place.lng!));
              if (pin == null || !mounted) return;
              setState(() {
                place.lat = pin.$1;
                place.lng = pin.$2;
              });
            }),
        if (widget.showErrors && place != null && place.lat == null)
          Text(tr(context, 'Put the pin on the map', 'ضع الموقع على الخريطة'), style: F.body(context, size: 12, color: C.alert)),
      ],
    );
  }
}

/// Collection windows as the server takes them.
List<Map<String, String>> windowsJson(List<TimeWindow> ws) => [
      for (final w in ws)
        if (w.complete) {'date': isoDate(w.date!), 'start_time': hhmm(w.start!), 'end_time': hhmm(w.end!)},
    ];

/// Collection windows from the server, for the editor (one empty when none).
List<TimeWindow> windowsOf(Object? list) {
  final out = [
    for (final w in (list as List? ?? const []))
      TimeWindow(date: parseDate((w as Map)['date']), start: parseTime(w['start_time']), end: parseTime(w['end_time'])),
  ];
  return out.isEmpty ? [TimeWindow()] : out;
}
