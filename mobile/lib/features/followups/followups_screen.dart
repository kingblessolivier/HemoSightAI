import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

class FollowUpsScreen extends StatefulWidget {
  const FollowUpsScreen({super.key});

  @override
  State<FollowUpsScreen> createState() => _FollowUpsScreenState();
}

class _FollowUpsScreenState extends State<FollowUpsScreen> {
  int _tab = 0; // due, overdue, done

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    return FutureBuilder(
      key: ValueKey(app.revision),
      future: app.db.screenings(),
      builder: (context, snap) {
        final now = DateTime.now();
        final referred = (snap.data ?? const <Screening>[]).where((s) => s.referred).toList();
        final due = referred.where((s) => s.pending && !s.overdue(now)).toList();
        final overdue = referred.where((s) => s.overdue(now)).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        final done = referred.where((s) => !s.pending).toList();
        final list = [due, overdue, done][_tab];
        return BrandPage(
          title: context.t('fu_title'),
          large: true,
          header: Row(
            children: [
              for (final (i, (k, n)) in [('fu_due', due.length), ('fu_overdue', overdue.length), ('fu_done', done.length)].indexed) ...[
                if (i > 0) const SizedBox(width: S.sm),
                Expanded(
                  child: _TabCount(label: context.t(k), n: n, selected: _tab == i, onTap: () => setState(() => _tab = i)),
                ),
              ],
            ],
          ),
          children: [
            AnimatedSwitcher(
              duration: M.med,
              switchInCurve: M.emphasized,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
                  child: c,
                ),
              ),
              child: Column(
                key: ValueKey(_tab),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: list.isEmpty
                    ? [
                        Panel(
                          child: EmptyState(icon: Icons.assignment_turned_in_rounded, title: context.t('fu_empty')),
                        ),
                      ]
                    : [
                        for (final (i, s) in list.indexed)
                          Reveal(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: S.md),
                              child: Panel(
                                padding: const EdgeInsets.all(S.lg),
                                onTap: s.pending ? () => _record(context, s) : null,
                                child: Row(
                                  children: [
                                    IconBadge(
                                      s.sex == 'F' ? Icons.face_3_rounded : Icons.face_rounded,
                                      gradient: s.overdue(now) ? C.warnGradient : (s.pending ? C.heroGradient : C.okGradient),
                                    ),
                                    const SizedBox(width: S.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(s.childCode ?? context.t('slip_no_code'), style: tt.titleMedium),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${context.t('months_short', args: {'n': s.ageMonths})} · ${s.village} · ${fmtShortDate(context, s.createdAt)}',
                                            style: tt.bodySmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: S.sm),
                                          OutcomePill(s),
                                        ],
                                      ),
                                    ),
                                    if (s.pending)
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: const BoxDecoration(color: C.brand, shape: BoxShape.circle),
                                        child: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _record(BuildContext context, Screening s) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _OutcomeSheet(s: s),
    );
  }
}

class _OutcomeSheet extends StatefulWidget {
  const _OutcomeSheet({required this.s});
  final Screening s;

  @override
  State<_OutcomeSheet> createState() => _OutcomeSheetState();
}

class _OutcomeSheetState extends State<_OutcomeSheet> {
  final _hb = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _hb.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = double.tryParse(_hb.text.replaceAll(',', '.'));
    if (v == null || v < 3 || v > 20) {
      setState(() => _error = context.t('hb_invalid'));
      return;
    }
    final app = context.app;
    await app.db.recordOutcome(widget.s.id, hb: v, status: Referral.completed);
    app.changed();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _notDone() async {
    final app = context.app;
    await app.db.recordOutcome(widget.s.id, status: Referral.notDone);
    app.changed();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(S.xl, 0, S.xl, S.xl + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('enter_hb'), style: tt.headlineSmall),
          const SizedBox(height: S.xs),
          Text(widget.s.childCode ?? context.t('slip_no_code'), style: tt.bodyMedium),
          const SizedBox(height: S.xl),
          TextField(
            controller: _hb,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')), LengthLimitingTextInputFormatter(5)],
            style: tt.headlineSmall,
            decoration: InputDecoration(labelText: context.t('hb_label'), errorText: _error, suffixText: 'g/dL'),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: S.xl),
          FilledButton(onPressed: _save, child: Text(context.t('save_result'))),
          const SizedBox(height: S.sm),
          OutlinedButton.icon(onPressed: _notDone, icon: const Icon(Icons.person_off_outlined), label: Text(context.t('did_not_go'))),
        ],
      ),
    );
  }
}

/// One of the three counters in the header; doubles as the tab switch.
class _TabCount extends StatelessWidget {
  const _TabCount({required this.label, required this.n, required this.selected, required this.onTap});
  final String label;
  final int n;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: M.med,
          curve: M.curve,
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          decoration: BoxDecoration(color: selected ? Colors.white : Colors.white.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$n',
                style: TextStyle(color: selected ? C.brand : Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: selected ? C.ink : C.onDark2, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
