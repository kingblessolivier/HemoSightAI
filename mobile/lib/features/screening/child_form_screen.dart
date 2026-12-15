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
    return BrandPage(
      title: context.t('new_screening'),
      header: Text(
        context.t('child_title'),
        style: const TextStyle(color: C.onDark2, fontWeight: FontWeight.w700, fontSize: 15),
      ),
      bottom: FilledButton(
        onPressed: _go,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.photo_camera_rounded, size: 20),
            const SizedBox(width: S.sm),
            Text(context.t('continue_photo')),
          ],
        ),
      ),
      children: [
        Reveal(
          child: TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-/]')), LengthLimitingTextInputFormatter(20)],
            decoration: InputDecoration(
              labelText: context.t('child_code'),
              prefixIcon: const Icon(Icons.badge_rounded, color: C.brand),
            ),
          ),
        ),
        const SizedBox(height: S.xl),
        Reveal(
          index: 1,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.sm),
            child: Column(
              children: [
                Row(
                  children: [
                    _RoundBtn(icon: Icons.remove_rounded, onTap: _age > 6 ? () => setState(() => _age--) : null, label: '-1'),
                    Expanded(
                      child: Column(
                        children: [
                          AnimatedSwitcher(
                            duration: M.fast,
                            transitionBuilder: (c, a) => ScaleTransition(
                              scale: Tween(begin: 0.8, end: 1.0).animate(a),
                              child: FadeTransition(opacity: a, child: c),
                            ),
                            child: Text(
                              '$_age',
                              key: ValueKey(_age),
                              style: tt.displaySmall?.copyWith(color: C.brand, fontSize: 40),
                            ),
                          ),
                          Text('${context.t('age')} · ${context.t('months_long', args: {'n': ''}).trim()}', style: tt.labelMedium),
                        ],
                      ),
                    ),
                    _RoundBtn(icon: Icons.add_rounded, onTap: _age < 59 ? () => setState(() => _age++) : null, label: '+1'),
                  ],
                ),
                Slider(value: _age.toDouble(), min: 6, max: 59, divisions: 53, label: '$_age', onChanged: (v) => setState(() => _age = v.round())),
              ],
            ),
          ),
        ),
        const SizedBox(height: S.xl),
        Reveal(
          index: 2,
          child: Row(
            children: [
              Expanded(
                child: _Choice(
                  icon: Icons.face_3_rounded,
                  label: context.t('girl'),
                  selected: _sex == 'F',
                  onTap: () => setState(() {
                    _sex = 'F';
                    _sexError = false;
                  }),
                ),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: _Choice(
                  icon: Icons.face_rounded,
                  label: context.t('boy'),
                  selected: _sex == 'M',
                  onTap: () => setState(() {
                    _sex = 'M';
                    _sexError = false;
                  }),
                ),
              ),
            ],
          ),
        ),
        if (_sexError)
          Padding(
            padding: const EdgeInsets.only(top: S.sm),
            child: Text(
              context.t('choose_sex'),
              style: const TextStyle(color: C.refer, fontWeight: FontWeight.w700),
            ),
          ),
        if (app.villages.length > 1) ...[
          const SizedBox(height: S.xl),
          Reveal(
            index: 3,
            child: Wrap(
              spacing: S.sm,
              runSpacing: S.sm,
              children: [
                for (final v in app.villages)
                  ChoiceChip(
                    label: Text(v),
                    selected: _village == v,
                    side: BorderSide(color: _village == v ? C.brand : C.line),
                    labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _village == v ? Colors.white : C.ink),
                    avatar: Icon(Icons.location_on_rounded, color: _village == v ? Colors.white : C.brand),
                    onSelected: (_) => setState(() => _village = v),
                  ),
              ],
            ),
          ),
        ],
      ],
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
      child: SizedBox(
        width: 52,
        height: 52,
        child: Icon(icon, color: onTap == null ? C.muted : C.brand, semanticLabel: label),
      ),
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
        duration: M.fast,
        decoration: BoxDecoration(
          color: selected ? null : C.surface,
          gradient: selected ? C.heroGradient : null,
          borderRadius: R.cardR,
          boxShadow: selected ? Shadows.hero : Shadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: R.cardR,
          child: InkWell(
            borderRadius: R.cardR,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: S.xl),
              child: Column(
                children: [
                  Icon(icon, size: 34, color: selected ? Colors.white : C.brand),
                  const SizedBox(height: S.sm),
                  Text(
                    label,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: selected ? Colors.white : C.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
