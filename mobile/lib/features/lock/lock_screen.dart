import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../widgets/common.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _error;

  Future<bool> _check(String pin) async {
    final app = context.app;
    final wait = app.pins.waitSeconds(PinKind.worker);
    if (wait > 0) {
      setState(() => _error = context.t('locked_wait', args: {'s': wait}));
      return false;
    }
    if (app.pins.verify(PinKind.worker, pin)) {
      app.unlock();
      return true;
    }
    final w = app.pins.waitSeconds(PinKind.worker);
    setState(() => _error = w > 0 ? context.t('locked_wait', args: {'s': w}) : context.t('pin_wrong'));
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BrandPinScaffold(
      top: const Align(alignment: Alignment.centerRight, child: LangToggle(onDark: true)),
      icon: const Logo(size: 88, tile: false),
      title: context.t('lock_title'),
      subtitle: context.t('lock_body'),
      pad: PinPad(onComplete: _check, error: _error, onDark: true),
    );
  }
}
