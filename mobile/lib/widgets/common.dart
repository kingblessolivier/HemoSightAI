import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../core/data/models.dart';
import '../core/theme/tokens.dart';

// ---- formatting ----------------------------------------------------------------------

const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsRw = ['Mut', 'Gas', 'Wer', 'Mat', 'Gic', 'Kam', 'Nya', 'Kan', 'Nze', 'Ukw', 'Ugu', 'Uku'];

String fmtDate(BuildContext context, DateTime d) {
  final m = (context.app.lang == 'rw' ? _monthsRw : _monthsEn)[d.month - 1];
  return '${d.day} $m ${d.year}';
}

String fmtShortDate(BuildContext context, DateTime d) {
  final m = (context.app.lang == 'rw' ? _monthsRw : _monthsEn)[d.month - 1];
  return '${d.day} $m';
}

String fmtTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String fmtRelative(BuildContext context, DateTime d) {
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return '${context.t('today')}, ${fmtTime(d)}';
  if (days == 1) return context.t('yesterday');
  if (days < 7) return context.t('days_ago', args: {'n': days});
  return fmtDate(context, d);
}

String pct(double? v) => v == null ? '–' : '${(v * 100).round()}%';

// ---- brand ---------------------------------------------------------------------------

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(gradient: C.heroGradient, borderRadius: BorderRadius.circular(size * 0.3), boxShadow: Shadows.hero),
      child: Stack(alignment: Alignment.center, children: [
        Icon(Icons.remove_red_eye_rounded, color: Colors.white, size: size * 0.52),
        Positioned(
          right: size * 0.16,
          top: size * 0.14,
          child: Container(
            width: size * 0.2,
            height: size * 0.2,
            decoration: BoxDecoration(color: C.accent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: size * 0.04)),
          ),
        ),
      ]),
    );
  }
}

// ---- surfaces ------------------------------------------------------------------------

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(S.xl), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? C.surface,
        borderRadius: R.cardR,
        border: Border.all(color: C.line),
        boxShadow: Shadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: R.cardR,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: S.xxl, bottom: S.md),
      child: Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color = C.brand, this.bg = C.brandSoft, this.size = 44});
  final IconData icon;
  final Color color, bg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.32)),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

/// Result status shown with colour, icon and word (never colour alone).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.referred, this.small = false});
  final bool referred;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final fg = referred ? C.refer : C.ok, bg = referred ? C.referBg : C.okBg;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 4 : 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(40)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(referred ? Icons.bloodtype_rounded : Icons.check_circle_rounded, size: small ? 14 : 16, color: fg),
        const SizedBox(width: 4),
        Text(context.t(referred ? 'label_refer' : 'label_ok'),
            style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: small ? 12 : 13)),
      ]),
    );
  }
}

class OutcomePill extends StatelessWidget {
  const OutcomePill(this.s, {super.key});
  final Screening s;

  @override
  Widget build(BuildContext context) {
    final (key, fg, bg, icon) = switch (s.referralStatus) {
      Referral.completed when s.confirmedAnemic == true => ('outcome_anemic', C.refer, C.referBg, Icons.bloodtype_rounded),
      Referral.completed => ('outcome_not', C.ok, C.okBg, Icons.check_circle_rounded),
      Referral.notDone => ('outcome_not_done', C.text2, C.bg, Icons.remove_circle_outline_rounded),
      _ => s.overdue(DateTime.now())
          ? ('fu_overdue', C.warn, C.warnBg, Icons.schedule_rounded)
          : ('outcome_pending', C.brand, C.brandSoft, Icons.hourglass_top_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(40)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(context.t(key) + (s.hb != null ? ' · ${s.hb!.toStringAsFixed(1)} g/dL' : ''),
            style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12)),
      ]),
    );
  }
}

class Kpi extends StatelessWidget {
  const Kpi({super.key, required this.label, required this.value, this.sub, this.icon, this.tone = C.brand, this.toneBg = C.brandSoft});
  final String label, value;
  final String? sub;
  final IconData? icon;
  final Color tone, toneBg;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.all(S.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[IconBadge(icon!, color: tone, bg: toneBg, size: 36), const SizedBox(height: S.md)],
        Text(value, style: tt.headlineSmall),
        const SizedBox(height: 2),
        Text(label, style: tt.labelMedium, maxLines: 2),
        if (sub != null) ...[const SizedBox(height: 2), Text(sub!, style: tt.bodySmall, maxLines: 2)],
      ]),
    );
  }
}

class ChildRow extends StatelessWidget {
  const ChildRow({super.key, required this.s, this.onTap, this.trailing});
  final Screening s;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: R.controlR,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: S.md),
        child: Row(children: [
          IconBadge(s.sex == 'F' ? Icons.face_3_rounded : Icons.face_rounded,
              color: s.referred ? C.refer : C.ok, bg: s.referred ? C.referBg : C.okBg),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.childCode?.isNotEmpty == true ? s.childCode! : context.t('slip_no_code'),
                  style: tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('${context.t('months_short', args: {'n': s.ageMonths})} · ${s.village} · ${fmtRelative(context, s.createdAt)}',
                  style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: S.sm),
          trailing ?? StatusPill(referred: s.referred, small: true),
        ]),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: S.xxxl, horizontal: S.xxl),
      child: Column(children: [
        IconBadge(icon, size: 64),
        const SizedBox(height: S.lg),
        Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: S.xs),
        Text(body, style: tt.bodyMedium, textAlign: TextAlign.center),
      ]),
    );
  }
}

// ---- PIN -----------------------------------------------------------------------------

/// Four dots plus a large keypad. Calls [onComplete] with the 4 digits.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.onComplete, this.error});
  final Future<bool> Function(String pin) onComplete; // return false to shake and clear
  final String? error;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  String _pin = '';
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  Future<void> _tap(String d) async {
    if (_pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += d);
    if (_pin.length == 4) {
      final ok = await widget.onComplete(_pin);
      if (!mounted) return;
      if (!ok) {
        HapticFeedback.heavyImpact();
        await _shake.forward(from: 0);
      }
      setState(() => _pin = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AnimatedBuilder(
        animation: _shake,
        builder: (_, child) {
          final t = _shake.value;
          final dx = t == 0 ? 0.0 : 12 * (1 - t) * (((t * 8).floor().isEven) ? 1 : -1);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: Semantics(
          label: '${_pin.length} of 4',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) {
              final filled = i < _pin.length;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled ? C.brand : Colors.transparent,
                  border: Border.all(color: filled ? C.brand : C.muted, width: 2),
                ),
              );
            }),
          ),
        ),
      ),
      SizedBox(
        height: 40,
        child: Center(
          child: widget.error == null
              ? null
              : Text(widget.error!, style: const TextStyle(color: C.refer, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
        ),
      ),
      for (final row in const [
        ['1', '2', '3'],
        ['4', '5', '6'],
        ['7', '8', '9'],
        ['', '0', '<'],
      ])
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final k in row)
              Padding(
                padding: const EdgeInsets.all(6),
                child: SizedBox(
                  width: 84,
                  height: 64,
                  child: k.isEmpty
                      ? null
                      : Material(
                          color: k == '<' ? Colors.transparent : C.surface,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () {
                              if (k == '<') {
                                if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
                              } else {
                                _tap(k);
                              }
                            },
                            child: Center(
                              child: k == '<'
                                  ? const Icon(Icons.backspace_outlined, color: C.ink, semanticLabel: 'Delete')
                                  : Text(k, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: C.ink)),
                            ),
                          ),
                        ),
                ),
              ),
          ],
        ),
    ]);
  }
}

/// Language switch used on onboarding and settings.
class LangToggle extends StatelessWidget {
  const LangToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'en', label: Text('EN')),
        ButtonSegment(value: 'rw', label: Text('RW')),
      ],
      selected: {app.lang},
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      onSelectionChanged: (v) => app.setLang(v.first),
    );
  }
}
