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

/// The HemoSight eye. [tile]: on a brand-gradient rounded square (like the app icon);
/// otherwise the white symbol alone, for use on brand-coloured surfaces.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 56, this.tile = true});
  final double size;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset('assets/brand/symbol_white.png', width: tile ? size * 0.68 : size, filterQuality: FilterQuality.medium);
    if (!tile) return mark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: C.heroGradient, borderRadius: BorderRadius.circular(size * 0.3), boxShadow: Shadows.hero),
      child: mark,
    );
  }
}

/// Full-colour "HemoSight" lock-up, for light surfaces.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.height = 28});
  final double height;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/wordmark.png', height: height, filterQuality: FilterQuality.medium, semanticLabel: 'HemoSight');
}

// ---- page scaffold -------------------------------------------------------------------

/// Every screen uses this: a brand-gradient header with rounded bottom corners, white
/// title and actions, an optional [header] block inside the colour, then the content.
class BrandPage extends StatelessWidget {
  const BrandPage({
    super.key,
    required this.title,
    this.children = const [],
    this.header,
    this.actions = const [],
    this.gradient = C.heroGradient,
    this.bottom,
    this.large = false,
    this.leading,
    this.showBack = true,
  });

  final String title;
  final List<Widget> children;
  final Widget? header;
  final List<Widget> actions;
  final Gradient gradient;
  final Widget? bottom;
  final bool large;
  final Widget? leading;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && (ModalRoute.of(context)?.canPop ?? false);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: C.bg,
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: GradientHeader(
                gradient: gradient,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          if (leading != null)
                            leading!
                          else if (canPop)
                            IconButton(tooltip: context.t('back'), onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded))
                          else
                            const SizedBox(width: S.md),
                          const SizedBox(width: S.xs),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: large ? 26 : 20, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                    if (header != null) Padding(padding: const EdgeInsets.fromLTRB(S.xl, S.md, S.xl, 0), child: header!),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.xl, S.xl, S.xxxl),
              sliver: SliverList(delegate: SliverChildListDelegate(children)),
            ),
          ],
        ),
        bottomNavigationBar: bottom == null
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  color: C.surface,
                  border: Border(top: BorderSide(color: C.line)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(padding: const EdgeInsets.fromLTRB(S.xl, S.md, S.xl, S.md), child: bottom),
                ),
              ),
      ),
    );
  }
}

/// Full-screen brand gradient for PIN entry (lock, setup, supervisor, PIN changes).
class BrandPinScaffold extends StatelessWidget {
  const BrandPinScaffold({super.key, this.top, required this.icon, required this.title, this.subtitle, required this.pad, this.showBack = false, this.onBack});
  final Widget? top;
  final Widget icon;
  final String title;
  final String? subtitle;
  final Widget pad;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: C.heroGradient),
          child: Stack(
            children: [
              Positioned(right: -80, top: -60, child: GradientHeader._glow(260, 0.08)),
              Positioned(left: -70, bottom: 120, child: GradientHeader._glow(200, 0.05)),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, c) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: c.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.xl),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SizedBox(
                              height: 48,
                              child: Row(
                                children: [
                                  if (showBack || onBack != null)
                                    IconButton(
                                      color: Colors.white,
                                      tooltip: context.t('back'),
                                      onPressed: onBack ?? () => Navigator.maybePop(context),
                                      icon: const Icon(Icons.arrow_back_rounded),
                                    ),
                                  Expanded(child: top ?? const SizedBox.shrink()),
                                ],
                              ),
                            ),
                            Reveal(
                              child: Column(
                                children: [
                                  icon,
                                  const SizedBox(height: S.xl),
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                                  ),
                                  if (subtitle != null) ...[
                                    const SizedBox(height: S.xs),
                                    Text(
                                      subtitle!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: C.onDark2, fontSize: 15, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: S.xl),
                            Reveal(index: 2, child: pad),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Glass circle with a white icon, for [BrandPinScaffold.icon].
class GlassIcon extends StatelessWidget {
  const GlassIcon(this.icon, {super.key, this.size = 84});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.5),
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.46),
  );
}

/// The coloured block at the top of a page, with two soft light circles for depth.
class GradientHeader extends StatelessWidget {
  const GradientHeader({super.key, required this.child, this.gradient = C.heroGradient, this.bottomPadding = S.xxl});
  final Widget child;
  final Gradient gradient;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(R.hero)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(right: -60, top: -50, child: _glow(200, 0.10)),
          Positioned(left: -40, bottom: -90, child: _glow(180, 0.06)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(top: S.xs, right: S.xs, bottom: bottomPadding),
              child: IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _glow(double d, double a) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: a),
    ),
  );
}

/// Small translucent chip for use inside a gradient header.
class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.label, this.icon, this.selected = false, this.onTap});
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(40),
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: AnimatedPadding(
          duration: M.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? C.brand : Colors.white), const SizedBox(width: 6)],
              Text(
                label,
                style: TextStyle(color: selected ? C.brand : Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- motion --------------------------------------------------------------------------

/// Fades and lifts its child into place once, [index] steps after the first frame.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: M.slow);
  late final _a = CurvedAnimation(parent: _c, curve: M.emphasized);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: 45 * widget.index.clamp(0, 10)), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    child: widget.child,
    builder: (_, child) => Opacity(
      opacity: _a.value,
      child: Transform.translate(offset: Offset(0, 22 * (1 - _a.value)), child: child),
    ),
  );
}

/// A whole number that counts up from 0 when first shown.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style, this.suffix = ''});
  final int value;
  final TextStyle? style;
  final String suffix;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: const Duration(milliseconds: 900),
    curve: M.curve,
    builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
  );
}

/// Percentage that counts up; shows "–" when there is no value.
class CountPct extends StatelessWidget {
  const CountPct(this.value, {super.key, this.style});
  final double? value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => value == null ? Text('–', style: style) : CountUp((value! * 100).round(), style: style, suffix: '%');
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
      decoration: BoxDecoration(color: color ?? C.surface, borderRadius: R.cardR, boxShadow: Shadows.card),
      child: Material(
        color: Colors.transparent,
        borderRadius: R.cardR,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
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
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(color: C.brand, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: S.sm),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// Rounded square with an icon. With [gradient] it is filled and the icon is white.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color = C.brand, this.bg = C.brandSoft, this.size = 44, this.gradient});
  final IconData icon;
  final Color color, bg;
  final double size;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: gradient == null ? bg : null, gradient: gradient, borderRadius: BorderRadius.circular(size * 0.32)),
    child: Icon(icon, color: gradient == null ? color : Colors.white, size: size * 0.5),
  );
}

/// Result status shown with colour, icon and word (never colour alone).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.referred, this.small = false});
  final bool referred;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 9 : 11, vertical: small ? 5 : 7),
      decoration: BoxDecoration(gradient: referred ? C.referGradient : C.okGradient, borderRadius: BorderRadius.circular(40)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(referred ? Icons.bloodtype_rounded : Icons.check_circle_rounded, size: small ? 14 : 16, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            context.t(referred ? 'label_refer' : 'label_ok'),
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: small ? 12 : 13),
          ),
        ],
      ),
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
      _ =>
        s.overdue(DateTime.now())
            ? ('fu_overdue', C.warn, C.warnBg, Icons.schedule_rounded)
            : ('outcome_pending', C.brand, C.brandSoft, Icons.hourglass_top_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(40)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            context.t(key) + (s.hb != null ? ' · ${s.hb!.toStringAsFixed(1)}' : ''),
            style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Colour-filled number tile.
class Kpi extends StatelessWidget {
  const Kpi({super.key, required this.label, required this.value, this.sub, this.icon, this.gradient = C.heroGradient});
  final String label;
  final Widget value;
  final String? sub;
  final IconData? icon;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(gradient: gradient, borderRadius: R.cardR, boxShadow: Shadows.card),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -34,
            top: -34,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.12)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (icon != null)
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, color: Colors.white, size: 18),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.1),
                    child: value,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(color: C.onDark2, fontSize: 13, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (sub != null)
                    Text(
                      sub!,
                      style: const TextStyle(color: C.onDark2, fontSize: 12, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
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
        child: Row(
          children: [
            IconBadge(s.sex == 'F' ? Icons.face_3_rounded : Icons.face_rounded, color: s.referred ? C.refer : C.ok, bg: s.referred ? C.referBg : C.okBg),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.childCode?.isNotEmpty == true ? s.childCode! : context.t('slip_no_code'),
                    style: tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${context.t('months_short', args: {'n': s.ageMonths})} · ${s.village} · ${fmtRelative(context, s.createdAt)}',
                    style: tt.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: S.sm),
            trailing ?? StatusPill(referred: s.referred, small: true),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body});
  final IconData icon;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: S.xxxl, horizontal: S.xxl),
      child: Column(
        children: [
          IconBadge(icon, size: 64, gradient: C.heroGradient),
          const SizedBox(height: S.lg),
          Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
          if (body != null) ...[const SizedBox(height: S.xs), Text(body!, style: tt.bodyMedium, textAlign: TextAlign.center)],
        ],
      ),
    );
  }
}

// ---- PIN -----------------------------------------------------------------------------

/// Four dots plus a large keypad. Calls [onComplete] with the 4 digits.
/// [onDark]: white style for brand-coloured backgrounds.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.onComplete, this.error, this.onDark = false});
  final Future<bool> Function(String pin) onComplete; // return false to shake and clear
  final String? error;
  final bool onDark;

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
    final dark = widget.onDark;
    final dotOn = dark ? Colors.white : C.brand;
    final dotOff = dark ? Colors.white54 : C.muted;
    final keyBg = dark ? Colors.white.withValues(alpha: 0.12) : C.surface;
    final keyFg = dark ? Colors.white : C.ink;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
                  duration: M.fast,
                  curve: Curves.easeOutBack,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  width: filled ? 18 : 16,
                  height: filled ? 18 : 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? dotOn : Colors.transparent,
                    border: Border.all(color: filled ? dotOn : dotOff, width: 2),
                  ),
                );
              }),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: Center(
            child: AnimatedSwitcher(
              duration: M.fast,
              child: widget.error == null
                  ? const SizedBox.shrink()
                  : Text(
                      widget.error!,
                      key: ValueKey(widget.error),
                      style: TextStyle(color: dark ? const Color(0xFFFFC2CA) : C.refer, fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
            ),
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
                    height: 62,
                    child: k.isEmpty
                        ? null
                        : Material(
                            color: k == '<' ? Colors.transparent : keyBg,
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                if (k == '<') {
                                  if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
                                } else {
                                  _tap(k);
                                }
                              },
                              child: Center(
                                child: k == '<'
                                    ? Icon(Icons.backspace_outlined, color: keyFg, semanticLabel: 'Delete')
                                    : Text(
                                        k,
                                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: keyFg),
                                      ),
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// EN / RW switch. [onDark] for brand-coloured backgrounds.
class LangToggle extends StatelessWidget {
  const LangToggle({super.key, this.onDark = false});
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    Widget seg(String code) {
      final on = app.lang == code;
      return GestureDetector(
        onTap: () => app.setLang(code),
        child: AnimatedContainer(
          duration: M.fast,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: on ? (onDark ? Colors.white : C.brand) : Colors.transparent, borderRadius: BorderRadius.circular(40)),
          child: Text(
            code.toUpperCase(),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? (onDark ? C.brand : Colors.white) : (onDark ? Colors.white : C.text2)),
          ),
        ),
      );
    }

    return Semantics(
      label: context.t('language'),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: onDark ? Colors.white.withValues(alpha: 0.16) : C.brandSoft, borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [seg('en'), seg('rw')]),
      ),
    );
  }
}
