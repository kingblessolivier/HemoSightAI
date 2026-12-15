import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

/// First-run setup: work area, worker PIN, supervisor PIN.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _step = 0; // 0 area, 1 worker PIN, 2 supervisor PIN
  final _sector = TextEditingController();
  final _cell = TextEditingController();
  final _village = TextEditingController();
  final _villages = <String>[];
  String? _areaError;

  String? _firstPin;
  String? _pinError;

  @override
  void dispose() {
    _sector.dispose();
    _cell.dispose();
    _village.dispose();
    super.dispose();
  }

  void _addVillage() {
    final v = _village.text.trim();
    if (v.isEmpty || _villages.contains(v)) return;
    setState(() {
      _villages.add(v);
      _village.clear();
      _areaError = null;
    });
  }

  Future<void> _saveArea() async {
    _addVillage();
    if (_villages.isEmpty) {
      setState(() => _areaError = context.t('add_village_first'));
      return;
    }
    await context.app.setArea(sector: _sector.text.trim(), cell: _cell.text.trim(), villages: List.of(_villages));
    setState(() => _step = 1);
  }

  Future<bool> _pin(String pin) async {
    final app = context.app;
    final kind = _step == 1 ? PinKind.worker : PinKind.supervisor;
    if (_firstPin == null) {
      if (kind == PinKind.supervisor && app.pins.matches(PinKind.worker, pin)) {
        setState(() => _pinError = context.t('sup_pin_same'));
        return false;
      }
      setState(() {
        _firstPin = pin;
        _pinError = null;
      });
      return true;
    }
    if (pin != _firstPin) {
      setState(() {
        _firstPin = null;
        _pinError = context.t('pin_mismatch');
      });
      return false;
    }
    await app.pins.set(kind, pin);
    if (kind == PinKind.worker) {
      setState(() {
        _step = 2;
        _firstPin = null;
        _pinError = null;
      });
    } else {
      if (!mounted) return true;
      await _done();
    }
    return true;
  }

  Future<void> _done() async {
    final app = context.app;
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(S.xxl, S.sm, S.xxl, S.xxl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const IconBadge(Icons.verified_rounded, color: C.ok, bg: C.okBg, size: 72),
          const SizedBox(height: S.lg),
          Text(context.t('setup_done_title'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: S.sm),
          Text(context.t('setup_done_body'), style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: S.xxl),
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.t('get_started'))),
        ]),
      ),
    );
    await app.finishSetup();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          setState(() {
            _step--;
            _firstPin = null;
            _pinError = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == 0
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: context.t('back'),
                  onPressed: () => setState(() {
                    _step--;
                    _firstPin = null;
                    _pinError = null;
                  }),
                ),
          title: Text(context.t('setup_step', args: {'n': _step + 1}), style: tt.labelMedium),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: Padding(
              padding: S.page,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (_step + 1) / 3),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: C.line, color: C.brand),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(child: _step == 0 ? _area(context) : _pinStep(context)),
      ),
    );
  }

  Widget _area(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(S.xl), children: [
      Text(context.t('setup_area_title'), style: tt.headlineSmall),
      const SizedBox(height: S.sm),
      Text(context.t('setup_area_body'), style: tt.bodyMedium),
      const SizedBox(height: S.xxl),
      TextField(controller: _sector, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: context.t('sector'))),
      const SizedBox(height: S.md),
      TextField(controller: _cell, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: context.t('cell'))),
      const SizedBox(height: S.xxl),
      Text(context.t('villages'), style: tt.titleSmall),
      const SizedBox(height: S.sm),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _village,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addVillage(),
            decoration: InputDecoration(hintText: context.t('village_hint'), errorText: _areaError),
          ),
        ),
        const SizedBox(width: S.sm),
        SizedBox(
          height: 56,
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(56, 56), shape: RoundedRectangleBorder(borderRadius: R.controlR)),
            onPressed: _addVillage,
            child: const Icon(Icons.add_rounded, semanticLabel: 'Add'),
          ),
        ),
      ]),
      const SizedBox(height: S.md),
      Wrap(spacing: S.sm, runSpacing: S.sm, children: [
        for (final v in _villages)
          InputChip(
            label: Text(v),
            avatar: const Icon(Icons.location_on_rounded, size: 18, color: C.brand),
            onDeleted: () => setState(() => _villages.remove(v)),
          ),
      ]),
      const SizedBox(height: S.xxxl),
      FilledButton(onPressed: _saveArea, child: Text(context.t('continue'))),
    ]);
  }

  Widget _pinStep(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final sup = _step == 2;
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(S.xl),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(children: [
                IconBadge(sup ? Icons.admin_panel_settings_rounded : Icons.lock_rounded, size: 64),
                const SizedBox(height: S.lg),
                Text(context.t(sup ? 'setup_sup_title' : 'setup_pin_title'), style: tt.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: S.sm),
                Text(_firstPin == null ? context.t(sup ? 'setup_sup_body' : 'setup_pin_body') : context.t('confirm_pin'),
                    style: tt.bodyMedium, textAlign: TextAlign.center),
              ]),
              const SizedBox(height: S.xxl),
              PinPad(key: ValueKey('$_step-${_firstPin != null}'), onComplete: _pin, error: _pinError),
            ]),
          ),
        ),
      ),
    );
  }
}
