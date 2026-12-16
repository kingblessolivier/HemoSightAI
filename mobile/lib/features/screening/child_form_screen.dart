import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../location/location_picker.dart';
import 'photo_guide_screen.dart';

/// What we know about the child during one screening (nothing is saved until the result).
class ScreeningDraft {
  ScreeningDraft({
    this.childCode,
    this.childName,
    this.isibo,
    this.location,
    this.caregiverPhone,
    this.healthCentre,
    this.risks = const [],
    required this.ageMonths,
    required this.sex,
    required this.village,
  });
  final String? childCode, childName, isibo, location, caregiverPhone, healthCentre;
  final List<String> risks;
  final int ageMonths;
  final String sex;
  final String village;
  int retakes = 0;
}

class ChildFormScreen extends StatefulWidget {
  const ChildFormScreen({super.key});

  @override
  State<ChildFormScreen> createState() => _ChildFormScreenState();
}

class _ChildFormScreenState extends State<ChildFormScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _isibo = TextEditingController();
  final _phone = TextEditingController();
  int _age = 24;
  String? _sex;
  String? _village;
  List<String>? _otherPlace; // province .. village, when the child lives outside the worker's villages
  String? _centre;
  final _risks = <String>{};
  bool _sexError = false;
  String? _phoneError;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final app = context.app;
    _village = app.villages.contains(app.lastVillage) ? app.lastVillage : (app.villages.isEmpty ? null : app.villages.first);
    _centre = app.healthCentres.contains(app.lastCentre) ? app.lastCentre : (app.healthCentres.isEmpty ? null : app.healthCentres.first);
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _isibo, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickOther() async {
    final p = await pickPlace(context, start: _otherPlace ?? const []);
    if (p != null && mounted) setState(() => _otherPlace = p);
  }

  Future<void> _addCentre() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('add_centre')),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: ctx.t('centre_hint')),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(ctx.t('add')),
          ),
        ],
      ),
    );
    c.dispose();
    if (v == null || v.isEmpty || !mounted) return;
    final app = context.app;
    if (!app.healthCentres.contains(v)) await app.setHealthCentres([...app.healthCentres, v]);
    setState(() => _centre = v);
  }

  void _go() {
    final phone = _phone.text.replaceAll(RegExp(r'\s'), '');
    final phoneBad = phone.isNotEmpty && !RegExp(r'^(\+?250)?0?7\d{8}$').hasMatch(phone);
    setState(() {
      _sexError = _sex == null;
      _phoneError = phoneBad ? context.t('phone_invalid') : null;
    });
    if (_sex == null || phoneBad) return;
    final app = context.app;
    final other = _otherPlace;
    if (other == null && _village != null) app.setLastVillage(_village!);
    if (_centre != null) app.setLastCentre(_centre!);
    final draft = ScreeningDraft(
      childName: _t(_name),
      childCode: _t(_code)?.toUpperCase(),
      isibo: _t(_isibo),
      caregiverPhone: phone.isEmpty ? null : phone,
      healthCentre: _centre,
      risks: [for (final r in Risk.all) if (_risks.contains(r)) r],
      location: other != null ? '${other[1]} / ${other[2]} / ${other[3]}' : (app.areaPath.isEmpty ? null : app.areaPath),
      ageMonths: _age,
      sex: _sex!,
      village: other?[4] ?? _village ?? '-',
    );
    Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoGuideScreen(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final app = context.app;
    final other = _otherPlace;
    String opt(String k) => '${context.t(k)} (${context.t('optional')})';
    return BrandPage(
      title: context.t('new_screening'),
      bottom: FilledButton.icon(
        onPressed: _go,
        icon: const Icon(Icons.photo_camera_outlined),
        label: Text(context.t('continue_photo')),
      ),
      children: [
        // ---- child
        Reveal(child: _Head(Icons.child_care_outlined, context.t('section_child'))),
        Reveal(
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(labelText: opt('child_name'), prefixIcon: const Icon(Icons.person_outline_rounded)),
          ),
        ),
        const SizedBox(height: S.md),
        Reveal(
          index: 1,
          child: TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-/]')), LengthLimitingTextInputFormatter(20)],
            decoration: InputDecoration(labelText: context.t('child_code'), prefixIcon: const Icon(Icons.badge_outlined)),
          ),
        ),
        const SizedBox(height: S.md),
        Reveal(
          index: 2,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.sm),
            child: Column(children: [
              Row(children: [
                _RoundBtn(icon: Icons.remove_rounded, onTap: _age > 6 ? () => setState(() => _age--) : null, label: '-1'),
                Expanded(
                  child: Column(children: [
                    AnimatedSwitcher(
                      duration: M.fast,
                      transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
                      child: Text('$_age', key: ValueKey(_age), style: const TextStyle(color: C.ink, fontSize: 40, fontWeight: FontWeight.w800)),
                    ),
                    Text('${context.t('age')} · ${context.t('months_long', args: {'n': ''}).trim()}', style: tt.bodySmall),
                  ]),
                ),
                _RoundBtn(icon: Icons.add_rounded, onTap: _age < 59 ? () => setState(() => _age++) : null, label: '+1'),
              ]),
              Slider(value: _age.toDouble(), min: 6, max: 59, divisions: 53, label: '$_age', onChanged: (v) => setState(() => _age = v.round())),
            ]),
          ),
        ),
        const SizedBox(height: S.md),
        Reveal(
          index: 3,
          child: Row(children: [
            for (final (i, (sex, icon, k)) in [('F', Icons.face_3_outlined, 'girl'), ('M', Icons.face_outlined, 'boy')].indexed) ...[
              if (i > 0) const SizedBox(width: S.md),
              Expanded(
                child: _Choice(
                  icon: icon,
                  label: context.t(k),
                  selected: _sex == sex,
                  error: _sexError,
                  onTap: () => setState(() {
                    _sex = sex;
                    _sexError = false;
                  }),
                ),
              ),
            ],
          ]),
        ),
        if (_sexError)
          Padding(
            padding: const EdgeInsets.only(top: S.sm, left: S.xs),
            child: Text(context.t('choose_sex'), style: const TextStyle(color: C.refer, fontWeight: FontWeight.w700, fontSize: 15)),
          ),

        // ---- home
        _Head(Icons.home_outlined, context.t('section_home')),
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final v in app.villages)
            PillChip(
              label: v,
              icon: Icons.location_on_outlined,
              selected: other == null && _village == v,
              onTap: () => setState(() {
                _village = v;
                _otherPlace = null;
              }),
            ),
          PillChip(
            label: other == null ? context.t('other_place') : other[4],
            icon: Icons.travel_explore_rounded,
            selected: other != null,
            onTap: _pickOther,
          ),
        ]),
        if (other != null)
          Padding(
            padding: const EdgeInsets.only(top: S.sm, left: S.xs),
            child: Text('${other[1]} · ${other[2]} · ${other[3]}', style: tt.bodySmall),
          ),
        const SizedBox(height: S.md),
        TextField(
          controller: _isibo,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: InputDecoration(labelText: opt('isibo'), prefixIcon: const Icon(Icons.signpost_outlined)),
        ),
        const SizedBox(height: S.md),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')), LengthLimitingTextInputFormatter(16)],
          decoration: InputDecoration(
            labelText: opt('caregiver_phone'),
            prefixIcon: const Icon(Icons.call_outlined),
            helperText: context.t('phone_private'),
            errorText: _phoneError,
          ),
        ),

        // ---- health centre
        _Head(Icons.local_hospital_outlined, context.t('section_centre')),
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final c in app.healthCentres)
            PillChip(label: c, selected: _centre == c, onTap: () => setState(() => _centre = _centre == c ? null : c)),
          PillChip(label: context.t('add'), icon: Icons.add_rounded, onTap: _addCentre),
        ]),

        // ---- signs today
        _Head(Icons.checklist_rounded, context.t('section_risk')),
        ListCard(children: [
          for (final r in Risk.all)
            ListRow(
              icon: _risks.contains(r) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              color: _risks.contains(r) ? C.brand : C.muted,
              title: context.t('r_$r'),
              onTap: () => setState(() => _risks.contains(r) ? _risks.remove(r) : _risks.add(r)),
              trailing: const SizedBox.shrink(),
            ),
        ]),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(S.xs, S.xl, S.xs, S.md),
        child: Row(children: [
          Icon(icon, color: C.brand, size: 24),
          const SizedBox(width: S.sm),
          Text(text, style: Theme.of(context).textTheme.titleLarge),
        ]),
      );
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap, required this.label});
  final IconData icon;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Material(
    color: onTap == null ? C.bg : C.brandSoft,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Icon(icon, color: onTap == null ? C.muted : C.brand, semanticLabel: label),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.label, required this.selected, required this.onTap, this.error = false});
  final IconData icon;
  final String label;
  final bool selected, error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: M.fast,
        decoration: BoxDecoration(
          color: selected ? C.brandSoft : C.surface,
          borderRadius: R.cardR,
          border: Border.all(color: selected ? C.brand : (error ? C.refer : C.line), width: selected ? 2 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: R.cardR,
          child: InkWell(
            borderRadius: R.cardR,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: S.lg),
              child: Column(children: [
                Icon(icon, size: 32, color: C.brand),
                const SizedBox(height: S.xs),
                Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: selected ? C.brand : C.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
