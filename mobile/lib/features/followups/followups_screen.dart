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
    return Scaffold(
      appBar: AppBar(title: Text(context.t('fu_title'))),
      body: FutureBuilder(
        key: ValueKey(app.revision),
        future: app.db.screenings(),
        builder: (context, snap) {
          final now = DateTime.now();
          final referred = (snap.data ?? const <Screening>[]).where((s) => s.referred).toList();
          final due = referred.where((s) => s.pending && !s.overdue(now)).toList();
          final overdue = referred.where((s) => s.overdue(now)).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
          final done = referred.where((s) => !s.pending).toList();
          final list = [due, overdue, done][_tab];
          return ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xxxl), children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text('${context.t('fu_due')} ${due.length}')),
                ButtonSegment(value: 1, label: Text('${context.t('fu_overdue')} ${overdue.length}')),
                ButtonSegment(value: 2, label: Text('${context.t('fu_done')} ${done.length}')),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
            const SizedBox(height: S.lg),
            if (list.isEmpty)
              Panel(child: EmptyState(icon: Icons.assignment_turned_in_outlined, title: context.t('fu_empty'), body: context.t('fu_empty_body')))
            else
              for (final s in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: S.md),
                  child: Panel(
                    padding: const EdgeInsets.all(S.lg),
                    onTap: s.pending ? () => _record(context, s) : null,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(s.childCode ?? context.t('slip_no_code'), style: tt.titleMedium)),
                        OutcomePill(s),
                      ]),
                      const SizedBox(height: S.xs),
                      Text(
                        '${context.t('months_short', args: {'n': s.ageMonths})} · ${context.t(s.sex == 'F' ? 'girl' : 'boy')} · ${s.village}',
                        style: tt.bodySmall,
                      ),
                      const SizedBox(height: S.md),
                      Row(children: [
                        const Icon(Icons.event_rounded, size: 16, color: C.muted),
                        const SizedBox(width: 6),
                        Text(context.t('referred_on', args: {'d': fmtShortDate(context, s.createdAt)}), style: tt.labelMedium),
                        const Spacer(),
                        if (s.pending)
                          Text(context.t('record_outcome'), style: tt.labelMedium?.copyWith(color: C.brand))
                        else if (s.outcomeAt != null)
                          Text(fmtShortDate(context, s.outcomeAt!), style: tt.labelMedium),
                        if (s.pending) const Icon(Icons.chevron_right_rounded, color: C.brand, size: 20),
                      ]),
                    ]),
                  ),
                ),
          ]);
        },
      ),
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
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('enter_hb'), style: tt.headlineSmall),
        const SizedBox(height: S.xs),
        Text('${widget.s.childCode ?? context.t('slip_no_code')} · ${context.t('enter_hb_body')}', style: tt.bodyMedium),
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
        OutlinedButton.icon(
          onPressed: _notDone,
          icon: const Icon(Icons.person_off_outlined),
          label: Text(context.t('did_not_go')),
        ),
      ]),
    );
  }
}
