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
          children: [
            PillRow(children: [
              for (final (i, (k, n)) in [('fu_due', due.length), ('fu_overdue', overdue.length), ('fu_done', done.length)].indexed)
                PillChip(label: '${context.t(k)}  $n', selected: _tab == i, onTap: () => setState(() => _tab = i)),
            ]),
            const SizedBox(height: S.lg),
            AnimatedSwitcher(
              duration: M.med,
              switchInCurve: M.emphasized,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: c),
              ),
              child: Column(
                key: ValueKey(_tab),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: list.isEmpty
                    ? [Panel(child: EmptyState(icon: Icons.assignment_turned_in_outlined, title: context.t('fu_empty')))]
                    : [
                        for (final (i, s) in list.indexed)
                          Reveal(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: S.md),
                              child: _FollowCard(s: s, now: now, onTap: s.pending ? () => _record(context, s) : null),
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
          Text(widget.s.displayName ?? context.t('slip_no_code'), style: tt.bodyMedium),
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

/// One referred child: who, where, which health centre, and the caregiver's phone.
class _FollowCard extends StatelessWidget {
  const _FollowCard({required this.s, required this.now, this.onTap});
  final Screening s;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final place = [s.village, if (s.isibo?.isNotEmpty ?? false) s.isibo!].join(' · ');
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(icon, size: 17, color: C.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        );
    return Panel(
      padding: const EdgeInsets.all(S.lg),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(s.sex == 'F' ? Icons.face_3_outlined : Icons.face_outlined),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.displayName ?? context.t('slip_no_code'), style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${context.t('months_short', args: {'n': s.ageMonths})} · ${context.t('referred_on', args: {'d': fmtShortDate(context, s.createdAt)})}',
                  style: tt.bodySmall),
            ]),
          ),
          if (s.caregiverPhone?.isNotEmpty ?? false)
            IconButton.outlined(
              tooltip: context.t('call'),
              onPressed: () => callPhone(s.caregiverPhone!),
              icon: const Icon(Icons.call_outlined, color: C.brand),
              style: IconButton.styleFrom(side: const BorderSide(color: C.line)),
            ),
        ]),
        const SizedBox(height: S.sm),
        line(Icons.location_on_outlined, place),
        if (s.healthCentre?.isNotEmpty ?? false) line(Icons.local_hospital_outlined, s.healthCentre!),
        const SizedBox(height: S.md),
        Row(children: [
          OutcomePill(s),
          const Spacer(),
          if (onTap != null) Text(context.t('record_outcome'), style: const TextStyle(color: C.brand, fontWeight: FontWeight.w700, fontSize: 15)),
          if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.brand),
        ]),
      ]),
    );
  }
}
