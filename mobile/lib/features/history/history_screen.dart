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

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return FutureBuilder(
      key: ValueKey(app.revision),
      future: app.db.screenings(),
      builder: (context, snap) {
        var items = snap.data ?? const <Screening>[];
        if (_q.isNotEmpty) items = items.where((s) => (s.childCode ?? '').contains(_q.toUpperCase())).toList();
        if (_filter == 1) items = items.where((s) => s.referred).toList();
        if (_filter == 2) items = items.where((s) => !s.referred).toList();
        // group by day
        final groups = <String, List<Screening>>{};
        for (final s in items) {
          groups.putIfAbsent(fmtDate(context, s.createdAt), () => []).add(s);
        }
        var n = 0;
        return BrandPage(
          title: context.t('history_title'),
          large: true,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink),
                decoration: InputDecoration(
                  hintText: context.t('search_code'),
                  prefixIcon: const Icon(Icons.search_rounded, color: C.brand),
                  enabledBorder: OutlineInputBorder(borderRadius: R.controlR, borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: R.controlR,
                    borderSide: const BorderSide(color: Colors.white, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: S.md),
              Wrap(
                spacing: S.sm,
                children: [
                  for (final (i, k) in ['filter_all', 'filter_refer', 'filter_ok'].indexed)
                    GlassChip(label: context.t(k), selected: _filter == i, onTap: () => setState(() => _filter = i)),
                ],
              ),
            ],
          ),
          children: [
            if (items.isEmpty)
              Panel(
                child: EmptyState(icon: Icons.manage_search_rounded, title: context.t(snap.data?.isEmpty ?? true ? 'no_screenings' : 'no_results')),
              )
            else
              for (final e in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: S.sm, bottom: S.sm, left: S.xs),
                  child: Text(
                    e.key.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: C.brand, fontWeight: FontWeight.w800),
                  ),
                ),
                Reveal(
                  index: n++,
                  child: Panel(
                    padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.xs),
                    child: Column(
                      children: [
                        for (final (i, s) in e.value.indexed) ...[
                          if (i > 0) const Divider(),
                          ChildRow(
                            s: s,
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(screening: s))),
                            trailing: s.referred ? OutcomePill(s) : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: S.sm),
              ],
          ],
        );
      },
    );
  }
}
