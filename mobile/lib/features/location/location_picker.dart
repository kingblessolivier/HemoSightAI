import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/geo/rwanda.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

/// Opens the picker and returns the chosen path, from the province down.
/// [depth] 4 stops at the cell (setup); 5 goes down to the village (child's home).
Future<List<String>?> pickPlace(BuildContext context, {int depth = 5, List<String> start = const []}) =>
    Navigator.push<List<String>>(context, MaterialPageRoute(builder: (_) => LocationPicker(depth: depth, start: start)));

String placeName(BuildContext context, int level, String name) =>
    level == 0 && context.app.lang == 'rw' ? (provinceRw[name] ?? name) : name;

/// Province > District > Sector > Cell > Village, one level per list, with a search
/// across every village in Rwanda.
class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, this.depth = 5, this.start = const []});
  final int depth;
  final List<String> start;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  late final Future<RwandaGeo> _geo = RwandaGeo.load();
  late List<String> _path = widget.start.take(widget.depth - 1).toList();
  String _q = '';

  void _tap(String name) {
    final next = [..._path, name];
    if (next.length >= widget.depth) {
      Navigator.pop(context, next);
    } else {
      setState(() => _path = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return PopScope(
      canPop: _path.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _path = _path.sublist(0, _path.length - 1));
      },
      child: FutureBuilder(
        future: _geo,
        builder: (context, snap) {
          final geo = snap.data;
          final searching = _q.length >= 2 && widget.depth == 5;
          return BrandPage(
            title: context.t('pick_place'),
            header: widget.depth == 5 ? HeaderSearch(hint: context.t('search_village'), onChanged: (v) => setState(() => _q = v.trim())) : null,
            children: [
              if (geo == null)
                const Padding(padding: EdgeInsets.all(S.xxxl), child: Center(child: CircularProgressIndicator()))
              else if (searching)
                ..._results(context, geo.searchVillages(_q))
              else ...[
                if (_path.isNotEmpty)
                  PillRow(children: [
                    for (final (i, p) in _path.indexed)
                      PillChip(
                        label: placeName(context, i, p),
                        icon: i == 0 ? Icons.map_outlined : null,
                        selected: true,
                        onTap: () => setState(() => _path = _path.sublist(0, i)),
                      ),
                  ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(S.xs, S.lg, S.xs, S.sm),
                  child: Text(context.t(geoLevels[_path.length]).toUpperCase(), style: tt.labelSmall?.copyWith(color: C.text2)),
                ),
                AnimatedSwitcher(
                  duration: M.med,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0.05, 0), end: Offset.zero).animate(a), child: c),
                  ),
                  child: ListCard(
                    key: ValueKey(_path.join('/')),
                    children: [
                      for (final n in geo.childrenOf(_path))
                        ListRow(
                          icon: _path.length == 4 ? Icons.home_outlined : Icons.location_on_outlined,
                          title: placeName(context, _path.length, n.name),
                          onTap: () => _tap(n.name),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: S.lg),
                Text(context.t('locations_credit'), style: tt.bodySmall?.copyWith(color: C.muted), textAlign: TextAlign.center),
              ],
            ],
          );
        },
      ),
    );
  }

  List<Widget> _results(BuildContext context, List<VillageHit> hits) => [
        if (hits.isEmpty) Panel(child: EmptyState(icon: Icons.search_off_rounded, title: context.t('no_results'))),
        if (hits.isNotEmpty)
          ListCard(children: [
            for (final h in hits)
              ListRow(
                icon: Icons.home_outlined,
                title: h.village,
                sub: h.path,
                onTap: () => Navigator.pop(context, [h.province, h.district, h.sector, h.cell, h.village]),
              ),
          ]),
      ];
}
