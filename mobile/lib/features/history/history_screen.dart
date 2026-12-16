import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../screening/result_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _q = '';
  int _filter = 0; // all, referred, not anemic

  bool _match(Screening s) {
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return [s.childCode, s.childName, s.village, s.isibo].any((f) => (f ?? '').toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return FutureBuilder(
      key: ValueKey(app.revision),
      future: app.db.screenings(),
      builder: (context, snap) {
        var items = (snap.data ?? const <Screening>[]).where(_match).toList();
        if (_filter == 1) items = items.where((s) => s.referred).toList();
        if (_filter == 2) items = items.where((s) => !s.referred).toList();
        final groups = <String, List<Screening>>{};
        for (final s in items) {
          groups.putIfAbsent(fmtDate(context, s.createdAt), () => []).add(s);
        }
        var n = 0;
        return BrandPage(
          title: context.t('history_title'),
          header: HeaderSearch(hint: context.t('search_code'), onChanged: (v) => setState(() => _q = v.trim())),
          children: [
            PillRow(children: [
              for (final (i, k) in ['filter_all', 'filter_refer', 'filter_ok'].indexed)
                PillChip(label: context.t(k), selected: _filter == i, onTap: () => setState(() => _filter = i)),
            ]),
            const SizedBox(height: S.sm),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: S.lg),
                child: Panel(
                  child: EmptyState(
                    icon: Icons.manage_search_rounded,
                    title: context.t(snap.data?.isEmpty ?? true ? 'no_screenings' : 'no_results'),
                  ),
                ),
              ),
            for (final e in groups.entries)
              Reveal(
                index: n++,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(S.xs, S.xl, S.xs, S.sm),
                    child: Text(e.key.toUpperCase(), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: C.text2)),
                  ),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final (i, s) in e.value.indexed) ...[
                        if (i > 0) const Divider(indent: 72),
                        ChildRow(
                          s: s,
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(screening: s))),
                          trailing: s.referred ? OutcomePill(s) : null,
                        ),
                      ],
                    ]),
                  ),
                ]),
              ),
          ],
        );
      },
    );
  }
}
