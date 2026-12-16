import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../core/data/models.dart';
import '../core/theme/tokens.dart';

// ---- formatting ----------------------------------------------------------------------

const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsRw = ['Mut', 'Gas', 'Wer', 'Mat', 'Gic', 'Kam', 'Nya', 'Kan', 'Nze', 'Ukw', 'Ugu', 'Uku'];
const _daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _daysRw = ['Kwa 1', 'Kwa 2', 'Kwa 3', 'Kwa 4', 'Kwa 5', 'Kwa 6', 'Cyu'];

String fmtDate(BuildContext context, DateTime d) => fmtDateIn(context.app.lang, d);

/// Date in [lang], for text that does not follow the app language (e.g. a slip).
String fmtDateIn(String lang, DateTime d) {
  final m = (lang == 'rw' ? _monthsRw : _monthsEn)[d.month - 1];
  return '${d.day} $m ${d.year}';
}

String fmtShortDate(BuildContext context, DateTime d) {
  final m = (context.app.lang == 'rw' ? _monthsRw : _monthsEn)[d.month - 1];
  return '${d.day} $m';
}

String fmtDay(BuildContext context, DateTime d) {
  final rw = context.app.lang == 'rw';
  return '${(rw ? _daysRw : _daysEn)[d.weekday - 1]} ${fmtShortDate(context, d)}';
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

/// Opens the phone's dialer with [phone]; the call itself is the worker's choice.
Future<void> callPhone(String phone) => launchUrl(Uri(scheme: 'tel', path: phone));

String pct(double? v) => v == null ? '–' : '${(v * 100).round()}%';

// ---- brand ---------------------------------------------------------------------------

/// The HemoSight eye. [tile]: on a brand-gradient rounded square (like the app icon);
/// otherwise the white symbol alone, for brand-coloured surfaces.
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

// ---- brand header --------------------------------------------------------------------

const _curve = 34.0;

/// Bottom edge that bows downward: lowest in the middle.
class _CurveClipper extends CustomClipper<Path> {
  const _CurveClipper(this.depth);
  final double depth;

  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - depth)
    ..quadraticBezierTo(s.width / 2, s.height + depth, s.width, s.height - depth)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant _CurveClipper old) => old.depth != depth;
}

/// Faint rows of chevrons, like a woven texture.
class _PatternPainter extends CustomPainter {
  const _PatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.miter;
    const w = 26.0, h = 9.0, row = 24.0;
    for (var y = 6.0; y < size.height + row; y += row) {
      final path = Path()..moveTo(-w, y);
      for (var x = -w; x < size.width + w; x += w) {
        path
          ..lineTo(x + w / 2, y - h)
          ..lineTo(x + w, y);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Solid brand colour with the chevron texture and a curved bottom edge.
class BrandBackground extends StatelessWidget {
  const BrandBackground({super.key, this.color = C.brandDeep, this.curved = true, this.child});
  final Color color;
  final bool curved;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      color: color,
      child: CustomPaint(painter: const _PatternPainter(), child: child ?? const SizedBox.expand()),
    );
    return curved ? ClipPath(clipper: const _CurveClipper(_curve), child: body) : body;
  }
}

/// Header block: brand background sized to its [child].
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.child, this.color = C.brandDeep, this.bottomPadding = S.xl});
  final Widget child;
  final Color color;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return BrandBackground(
      color: color,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomPadding + _curve),
          child: IconTheme(
            data: const IconThemeData(color: Colors.white),
            child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child),
          ),
        ),
      ),
    );
  }
}

/// Every screen uses this: a brand header with a large white title, an optional block
/// inside the header ([header], e.g. a search field), then the page content.
class BrandPage extends StatelessWidget {
  const BrandPage({
    super.key,
    required this.title,
    this.children = const [],
    this.header,
    this.actions = const [],
    this.color = C.brandDeep,
    this.bottom,
    this.leading,
    this.showBack = true,
  });

  final String title;
  final List<Widget> children;
  final Widget? header;
  final List<Widget> actions;
  final Color color;
  final Widget? bottom;
  final Widget? leading;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && (ModalRoute.of(context)?.canPop ?? false);
    final back = leading ??
        (canPop
            ? IconButton(tooltip: context.t('back'), onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded))
            : null);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: C.bg,
        body: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: BrandHeader(
              color: color,
              bottomPadding: header == null ? S.md : S.lg,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(back == null ? S.xxl : S.xs, S.md, S.sm, 0),
                  child: Row(children: [
                    ?back,
                    if (back != null) const SizedBox(width: S.xs),
                    Expanded(
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white, fontSize: back == null ? 32 : 24, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
                    ),
                    ...actions,
                  ]),
                ),
                if (header != null) Padding(padding: const EdgeInsets.fromLTRB(S.lg, S.xl, S.lg, 0), child: header!),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.xxxl),
            sliver: SliverList(delegate: SliverChildListDelegate(children)),
          ),
        ]),
        bottomNavigationBar: bottom == null
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
                child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.md), child: bottom)),
              ),
      ),
    );
  }
}

/// Full-screen brand colour for PIN entry (lock, setup, supervisor, PIN changes).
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
        body: BrandBackground(
          curved: false,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.xl),
                    child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      SizedBox(
                        height: 48,
                        child: Row(children: [
                          if (showBack || onBack != null)
                            IconButton(
                              color: Colors.white,
                              tooltip: context.t('back'),
                              onPressed: onBack ?? () => Navigator.maybePop(context),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                          Expanded(child: top ?? const SizedBox.shrink()),
                        ]),
                      ),
                      Reveal(
                        child: Column(children: [
                          icon,
                          const SizedBox(height: S.xl),
                          Text(title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                          if (subtitle != null) ...[
                            const SizedBox(height: S.xs),
                            Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: C.onDark2, fontSize: 16, fontWeight: FontWeight.w500)),
                          ],
                        ]),
                      ),
                      const SizedBox(height: S.xl),
                      Reveal(index: 2, child: pad),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Translucent circle with a white outline icon, for [BrandPinScaffold.icon].
class GlassIcon extends StatelessWidget {
  const GlassIcon(this.icon, {super.key, this.size = 84});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: size * 0.46),
      );
}

/// White search/text field for use inside a brand header.
class HeaderSearch extends StatelessWidget {
  const HeaderSearch({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: C.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 17, color: C.muted, fontWeight: FontWeight.w500),
          prefixIcon: const Padding(padding: EdgeInsets.only(left: 8, right: 4), child: Icon(Icons.search_rounded, color: C.text2, size: 26)),
          contentPadding: const EdgeInsets.symmetric(vertical: 20),
          enabledBorder: OutlineInputBorder(borderRadius: R.controlR, borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: R.controlR, borderSide: BorderSide.none),
        ),
      );
}

/// White bordered pill; selected = soft brand tint with brand text.
class PillChip extends StatelessWidget {
  const PillChip({super.key, required this.label, this.icon, this.selected = false, this.onTap});
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? C.brand : C.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? C.brandSoft : C.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? C.brand.withValues(alpha: 0.35) : C.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 20, color: selected ? C.brand : C.text2), const SizedBox(width: 8)],
              Text(label, style: TextStyle(color: fg, fontWeight: selected ? FontWeight.w700 : FontWeight.w600, fontSize: 16)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of [PillChip]s that scrolls past the screen edge.
class PillRow extends StatelessWidget {
  const PillRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: S.sm), c],
        ]),
      );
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
          child: Transform.translate(offset: Offset(0, 18 * (1 - _a.value)), child: child),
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
  Widget build(BuildContext context) =>
      value == null ? Text('–', style: style) : CountUp((value! * 100).round(), style: style, suffix: '%');
}

// ---- surfaces ------------------------------------------------------------------------

/// White card with a hairline border.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(S.xl), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? C.surface,
      shape: RoundedRectangleBorder(borderRadius: R.cardR, side: const BorderSide(color: C.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// One row of a list card: outline icon, title, optional subtitle, chevron.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.icon, required this.title, this.sub, this.onTap, this.trailing, this.color = C.brand, this.titleColor});
  final IconData icon;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.xl, vertical: S.lg + 2),
        child: Row(children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: S.xl),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: tt.titleMedium?.copyWith(color: titleColor)),
              if (sub != null && sub!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(sub!, style: tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ]),
          ),
          if (trailing != null) trailing! else if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.text2, size: 28),
        ]),
      ),
    );
  }
}

/// [Panel] holding [ListRow]s with dividers that start after the icon.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(indent: 68), c],
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: S.xxl, bottom: S.md, left: S.xs),
      child: Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(action!, style: const TextStyle(fontSize: 17)),
              const Icon(Icons.chevron_right_rounded, size: 22),
            ]),
          ),
      ]),
    );
  }
}

/// Soft circle with an outline icon.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color = C.brand, this.bg = C.brandSoft, this.size = 44});
  final IconData icon;
  final Color color, bg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: size * 0.52),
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
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 12, vertical: small ? 5 : 7),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(40)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(referred ? Icons.bloodtype_outlined : Icons.check_circle_outline_rounded, size: small ? 15 : 17, color: fg),
        const SizedBox(width: 4),
        Text(context.t(referred ? 'label_refer' : 'label_ok'), style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: small ? 13 : 14)),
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
      Referral.completed when s.confirmedAnemic == true => ('outcome_anemic', C.refer, C.referBg, Icons.bloodtype_outlined),
      Referral.completed => ('outcome_not', C.ok, C.okBg, Icons.check_circle_outline_rounded),
      Referral.notDone => ('outcome_not_done', C.text2, C.bg, Icons.remove_circle_outline_rounded),
      _ => s.overdue(DateTime.now())
          ? ('fu_overdue', C.warn, C.warnBg, Icons.schedule_rounded)
          : ('outcome_pending', C.brand, C.brandSoft, Icons.hourglass_empty_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(40)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: fg),
        const SizedBox(width: 4),
        Text(context.t(key) + (s.hb != null ? ' · ${s.hb!.toStringAsFixed(1)}' : ''),
            style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
      ]),
    );
  }
}

/// White number tile: outline icon, big number, label.
class Kpi extends StatelessWidget {
  const Kpi({super.key, required this.label, required this.value, this.sub, this.icon, this.color = C.brand});
  final String label;
  final Widget value;
  final String? sub;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(S.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        if (icon != null) Icon(icon, color: color, size: 28),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DefaultTextStyle.merge(
            style: const TextStyle(color: C.ink, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.1),
            child: value,
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: C.text2, fontSize: 15, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          if (sub != null) Text(sub!, style: const TextStyle(color: C.muted, fontSize: 13, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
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
    final code = (s.childName?.isNotEmpty ?? false) && (s.childCode?.isNotEmpty ?? false) ? '${s.childCode} · ' : '';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md + 2),
        child: Row(children: [
          IconBadge(s.sex == 'F' ? Icons.face_3_outlined : Icons.face_outlined),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.displayName ?? context.t('slip_no_code'), style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('$code${context.t('months_short', args: {'n': s.ageMonths})} · ${s.village} · ${fmtRelative(context, s.createdAt)}',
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
  const EmptyState({super.key, required this.icon, required this.title, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: S.xxxl, horizontal: S.xxxl),
      child: Column(children: [
        Container(
          width: 112,
          height: 112,
          decoration: const BoxDecoration(color: C.brandSoft, shape: BoxShape.circle),
          child: Icon(icon, color: C.brand, size: 48),
        ),
        const SizedBox(height: S.xl),
        Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        if (action != null) ...[
          const SizedBox(height: S.xl),
          SizedBox(width: 240, child: FilledButton(onPressed: onAction, child: Text(action!))),
        ],
      ]),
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
    final keyBg = dark ? Colors.white.withValues(alpha: 0.10) : C.surface;
    final keyFg = dark ? Colors.white : C.ink;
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
                : Text(widget.error!,
                    key: ValueKey(widget.error),
                    style: TextStyle(color: dark ? const Color(0xFFFFC2CA) : C.refer, fontWeight: FontWeight.w700, fontSize: 15),
                    textAlign: TextAlign.center),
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
                                  : Text(k, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: keyFg)),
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? (onDark ? Colors.white : C.surface) : Colors.transparent,
            borderRadius: BorderRadius.circular(40),
            boxShadow: on && !onDark ? Shadows.card : null,
          ),
          child: Text(code.toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: on ? C.brand : (onDark ? Colors.white : C.text2))),
        ),
      );
    }

    return Semantics(
      label: context.t('language'),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: onDark ? Colors.white.withValues(alpha: 0.14) : C.bg, borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [seg('en'), seg('rw')]),
      ),
    );
  }
}
