import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/geo/rwanda.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../location/location_picker.dart';

/// Work area: the cell (picked from the Rwanda list), the villages the worker covers,
/// and the health centres children are sent to. Used by setup and by settings.
/// Call [AreaFormState.save] from the page's button.
class AreaForm extends StatefulWidget {
  const AreaForm({super.key});

  @override
  State<AreaForm> createState() => AreaFormState();
}

class AreaFormState extends State<AreaForm> {
  late List<String> _path; // province, district, sector, cell
  late final Set<String> _villages;
  late final List<String> _centres;
  List<String> _cellVillages = const [];
  final _extra = TextEditingController();
  final _centre = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final app = context.app;
    _path = [app.province, app.district, app.sector, app.cell].every((e) => e.isNotEmpty) ? [app.province, app.district, app.sector, app.cell] : [];
    _villages = {...app.villages};
    _centres = [...app.healthCentres];
    _loadCell();
  }

  @override
  void dispose() {
    _extra.dispose();
    _centre.dispose();
    super.dispose();
  }

  Future<void> _loadCell() async {
    if (_path.length != 4) return;
    final geo = await RwandaGeo.load();
    if (!mounted) return;
    setState(() => _cellVillages = [for (final n in geo.childrenOf(_path)) n.name]);
  }

  Future<void> _pick() async {
    final p = await pickPlace(context, depth: 4, start: _path);
    if (p == null || !mounted) return;
    setState(() {
      if (p.join('/') != _path.join('/')) _villages.clear();
      _path = p;
      _error = null;
    });
    _loadCell();
  }

  void _addExtra() {
    final v = _extra.text.trim();
    if (v.isEmpty) return;
    setState(() {
      _villages.add(v);
      _extra.clear();
      _error = null;
    });
  }

  void _addCentre() {
    final v = _centre.text.trim();
    if (v.isEmpty || _centres.contains(v)) return;
    setState(() {
      _centres.add(v);
      _centre.clear();
    });
  }

  /// Saves and returns true, or shows what is missing and returns false.
  Future<bool> save() async {
    _addExtra();
    _addCentre();
    if (_villages.isEmpty) {
      setState(() => _error = context.t('add_village_first'));
      return false;
    }
    final app = context.app;
    final p = _path.length == 4 ? _path : ['', '', '', ''];
    await app.setArea(province: p[0], district: p[1], sector: p[2], cell: p[3], villages: _villages.toList());
    await app.setHealthCentres(_centres);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final extras = _villages.where((v) => !_cellVillages.contains(v)).toList();
    Widget addRow(TextEditingController c, String hint, VoidCallback onAdd, {String? error}) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: c,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(hintText: hint, errorText: error),
              ),
            ),
            const SizedBox(width: S.sm),
            IconButton.filled(
              style: IconButton.styleFrom(minimumSize: const Size(58, 58), shape: RoundedRectangleBorder(borderRadius: R.controlR)),
              onPressed: onAdd,
              icon: Icon(Icons.add_rounded, semanticLabel: context.t('add')),
            ),
          ],
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListCard(children: [
        ListRow(
          icon: Icons.map_outlined,
          title: _path.isEmpty ? context.t('pick_place') : _path[3],
          sub: _path.isEmpty ? null : '${placeName(context, 0, _path[0])} · ${_path[1]} · ${_path[2]}',
          onTap: _pick,
          trailing: _path.isEmpty ? null : Text(context.t('change'), style: const TextStyle(color: C.brand, fontWeight: FontWeight.w700, fontSize: 15)),
        ),
      ]),
      SectionTitle(context.t('choose_villages')),
      if (_cellVillages.isNotEmpty) ...[
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final v in _cellVillages)
            PillChip(
              label: v,
              icon: _villages.contains(v) ? Icons.check_rounded : null,
              selected: _villages.contains(v),
              onTap: () => setState(() {
                _villages.contains(v) ? _villages.remove(v) : _villages.add(v);
                _error = null;
              }),
            ),
        ]),
        const SizedBox(height: S.md),
      ],
      addRow(_extra, context.t('village_hint'), _addExtra, error: _error),
      if (extras.isNotEmpty) ...[
        const SizedBox(height: S.sm),
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final v in extras) InputChip(label: Text(v), onDeleted: () => setState(() => _villages.remove(v))),
        ]),
      ],
      SectionTitle(context.t('health_centres')),
      addRow(_centre, context.t('centre_hint'), _addCentre),
      if (_centres.isNotEmpty) ...[
        const SizedBox(height: S.sm),
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final c in _centres)
            InputChip(
              avatar: const Icon(Icons.local_hospital_outlined, size: 18, color: C.brand),
              label: Text(c),
              onDeleted: () => setState(() => _centres.remove(c)),
            ),
        ]),
      ],
      const SizedBox(height: S.sm),
      Text(context.t('locations_credit'), style: tt.bodySmall?.copyWith(color: C.muted)),
    ]);
  }
}
