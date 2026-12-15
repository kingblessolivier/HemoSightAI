import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'photo_guide_screen.dart';

/// What we know about the child during one screening (nothing is saved until the result).
class ScreeningDraft {
  ScreeningDraft({this.childCode, required this.ageMonths, required this.sex, required this.village});
  final String? childCode;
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
  final _code = TextEditingController();
  int _age = 24;
  String? _sex;
  String? _village;
  bool _sexError = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.app;
    _village ??= app.villages.contains(app.lastVillage) ? app.lastVillage : (app.villages.isEmpty ? null : app.villages.first);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _go() {
    if (_sex == null) {
      setState(() => _sexError = true);
      return;
    }
    final app = context.app;
    if (_village != null) app.setLastVillage(_village!);
    final draft = ScreeningDraft(
      childCode: _code.text.trim().isEmpty ? null : _code.text.trim().toUpperCase(),
      ageMonths: _age,
      sex: _sex!,
      village: _village ?? '-',
    );
    Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoGuideScreen(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('new_screening'))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xl), children: [
              Text(context.t('child_title'), style: tt.headlineSmall),
              const SizedBox(height: S.xs),
              Text(context.t('child_body'), style: tt.bodyMedium),
              const SizedBox(height: S.xxl),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-/]')), LengthLimitingTextInputFormatter(20)],
                decoration: InputDecoration(
                  labelText: context.t('child_code'),
                  hintText: context.t('child_code_hint'),
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: S.xxl),
              Text(context.t('age'), style: tt.titleSmall),
              const SizedBox(height: S.sm),
              Panel(
                padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.sm),
                child: Column(children: [
                  Row(children: [
                    _RoundBtn(icon: Icons.remove_rounded, onTap: _age > 6 ? () => setState(() => _age--) : null, label: '-1'),
                    Expanded(
                      child: Column(children: [
                        Text('$_age', style: tt.displaySmall),
                        Text(context.t('months_long', args: {'n': ''}).trim(), style: tt.labelMedium),
                      ]),
                    ),
                    _RoundBtn(icon: Icons.add_rounded, onTap: _age < 59 ? () => setState(() => _age++) : null, label: '+1'),
                  ]),
                  Slider(
                    value: _age.toDouble(),
                    min: 6,
                    max: 59,
                    divisions: 53,
                    label: '$_age',
                    onChanged: (v) => setState(() => _age = v.round()),
                  ),
                  Text(context.t('age_range'), style: tt.bodySmall),
                ]),
              ),
              const SizedBox(height: S.xxl),
              Text(context.t('sex'), style: tt.titleSmall),
              const SizedBox(height: S.sm),
              Row(children: [
                Expanded(child: _Choice(icon: Icons.face_3_rounded, label: context.t('girl'), selected: _sex == 'F', onTap: () => setState(() {
                      _sex = 'F';
                      _sexError = false;
                    }))),
                const SizedBox(width: S.md),
                Expanded(child: _Choice(icon: Icons.face_rounded, label: context.t('boy'), selected: _sex == 'M', onTap: () => setState(() {
                      _sex = 'M';
                      _sexError = false;
                    }))),
              ]),
              if (_sexError)
                Padding(
                  padding: const EdgeInsets.only(top: S.sm),
                  child: Text(context.t('choose_sex'), style: const TextStyle(color: C.refer, fontWeight: FontWeight.w700)),
                ),
              if (app.villages.isNotEmpty) ...[
                const SizedBox(height: S.xxl),
                Text(context.t('village'), style: tt.titleSmall),
                const SizedBox(height: S.sm),
                Wrap(spacing: S.sm, runSpacing: S.sm, children: [
                  for (final v in app.villages)
                    ChoiceChip(
                      label: Text(v),
                      selected: _village == v,
                      avatar: Icon(Icons.location_on_rounded, size: 18, color: _village == v ? C.brand : C.muted),
                      onSelected: (_) => setState(() => _village = v),
                    ),
                ]),
              ],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.lg),
            child: FilledButton(
              onPressed: _go,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.photo_camera_rounded, size: 20),
                const SizedBox(width: S.sm),
                Text(context.t('continue_photo')),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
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
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: onTap == null ? C.muted : C.brand, semanticLabel: label)),
        ),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? C.brandSoft : C.surface,
          borderRadius: R.cardR,
          border: Border.all(color: selected ? C.brand : C.line, width: selected ? 2 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: R.cardR,
          child: InkWell(
            borderRadius: R.cardR,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: S.xl),
              child: Column(children: [
                Icon(icon, size: 32, color: selected ? C.brand : C.text2),
                const SizedBox(height: S.sm),
                Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? C.brand : C.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
