import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'area_form.dart';

/// First-run setup: work area, worker PIN, supervisor PIN.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _step = 0; // 0 area, 1 worker PIN, 2 supervisor PIN
  final _form = GlobalKey<AreaFormState>();
  String? _firstPin;
  String? _pinError;

  Future<void> _saveArea() async {
    if (await _form.currentState?.save() ?? false) setState(() => _step = 1);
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconBadge(Icons.verified_outlined, color: C.ok, bg: C.okBg, size: 84),
            const SizedBox(height: S.lg),
            Text(context.t('setup_done_title'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: S.xs),
            Text(context.t('setup_done_body'), style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: S.xxl),
            FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.t('get_started'))),
          ],
        ),
      ),
    );
    await app.finishSetup();
  }

  void _back() => setState(() {
    _step--;
    _firstPin = null;
    _pinError = null;
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnimatedSwitcher(
        duration: M.slow,
        switchInCurve: M.emphasized,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey('$_step-${_firstPin != null}'), child: _step == 0 ? _area(context) : _pinStep(context)),
      ),
    );
  }

  /// "Step n of 3" with a white progress bar, for the brand-coloured header.
  Widget _progress(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        context.t('setup_step', args: {'n': _step + 1}),
        style: const TextStyle(color: C.onDark2, fontWeight: FontWeight.w800, fontSize: 13),
      ),
      const SizedBox(height: S.sm),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: _step / 3, end: (_step + 1) / 3),
          duration: M.slow,
          curve: M.curve,
          builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: Colors.white.withValues(alpha: 0.2), color: Colors.white),
        ),
      ),
    ],
  );

  Widget _area(BuildContext context) {
    return BrandPage(
      title: context.t('setup_area_title'),
      showBack: false,
      header: _progress(context),
      bottom: FilledButton(onPressed: _saveArea, child: Text(context.t('continue'))),
      children: [AreaForm(key: _form)],
    );
  }

  Widget _pinStep(BuildContext context) {
    final sup = _step == 2;
    return BrandPinScaffold(
      onBack: _back,
      top: Padding(
        padding: const EdgeInsets.only(right: S.lg),
        child: _progress(context),
      ),
      icon: GlassIcon(sup ? Icons.admin_panel_settings_outlined : Icons.lock_outline_rounded),
      title: context.t(_firstPin != null ? 'confirm_pin' : (sup ? 'setup_sup_title' : 'setup_pin_title')),
      subtitle: sup && _firstPin == null ? context.t('setup_sup_body') : null,
      pad: PinPad(key: ValueKey('$_step-${_firstPin != null}'), onComplete: _pin, error: _pinError, onDark: true),
    );
  }
}
