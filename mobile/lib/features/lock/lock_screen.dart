import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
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
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(S.xl),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Align(alignment: Alignment.centerRight, child: LangToggle()),
                  Column(children: [
                    const Logo(size: 72),
                    const SizedBox(height: S.xl),
                    Text(context.t('lock_title'), style: tt.headlineSmall),
                    const SizedBox(height: S.xs),
                    Text(context.t('lock_body'), style: tt.bodyMedium),
                  ]),
                  PinPad(onComplete: _check, error: _error),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.wifi_off_rounded, size: 16, color: C.muted),
                    const SizedBox(width: 6),
                    Text(context.t('offline_badge'), style: tt.bodySmall),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
