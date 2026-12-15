import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../supervisor/supervisor_screen.dart';
import 'about_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    Widget tile(IconData icon, String title, {String? sub, VoidCallback? onTap, Widget? trailing, Color color = C.brand, Color bg = C.brandSoft}) =>
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.xs),
          leading: IconBadge(icon, color: color, bg: bg, size: 40),
          title: Text(title, style: tt.titleSmall?.copyWith(color: color == C.refer ? C.refer : C.ink)),
          subtitle: sub == null ? null : Text(sub, style: tt.bodySmall),
          trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: C.muted)),
          onTap: onTap,
        );
    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xxxl), children: [
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            tile(Icons.translate_rounded, context.t('language'), trailing: const LangToggle()),
            const Divider(indent: 72),
            tile(Icons.location_on_rounded, context.t('work_area'),
                sub: [app.sector, app.cell, app.villages.join(', ')].where((e) => e.isNotEmpty).join(' · ')),
          ]),
        ),
        const SizedBox(height: S.lg),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            tile(Icons.admin_panel_settings_rounded, context.t('supervisor_area'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupervisorScreen()))),
            const Divider(indent: 72),
            tile(Icons.lock_reset_rounded, context.t('change_pin'), onTap: () => _changePin(context, PinKind.worker)),
            const Divider(indent: 72),
            tile(Icons.key_rounded, context.t('change_sup_pin'), onTap: () => _changePin(context, PinKind.supervisor)),
          ]),
        ),
        const SizedBox(height: S.lg),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            tile(Icons.info_outline_rounded, context.t('about'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
            const Divider(indent: 72),
            tile(Icons.shield_outlined, context.t('privacy'), sub: context.t('privacy_body'), color: C.ok, bg: C.okBg),
          ]),
        ),
        const SizedBox(height: S.lg),
        Panel(
          padding: EdgeInsets.zero,
          child: tile(Icons.delete_forever_rounded, context.t('delete_all'), color: C.refer, bg: C.referBg, onTap: () => _deleteAll(context)),
        ),
      ]),
    );
  }

  /// Ask for the current PIN of [kind], then the new one twice.
  Future<void> _changePin(BuildContext context, PinKind kind) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => _ChangePinScreen(kind: kind)));
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('pin_changed'))));
    }
  }

  Future<void> _deleteAll(BuildContext context) async {
    final app = context.app;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: C.refer, size: 36),
        title: Text(c.t('delete_all')),
        content: Text(c.t('delete_all_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.t('cancel'))),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: C.refer),
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.t('delete_confirm')),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    // second confirmation: the worker PIN
    final pinOk = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const _VerifyPinScreen()));
    if (pinOk != true || !context.mounted) return;
    Navigator.popUntil(context, (r) => r.isFirst);
    await app.deleteEverything();
  }
}

class _VerifyPinScreen extends StatefulWidget {
  const _VerifyPinScreen();

  @override
  State<_VerifyPinScreen> createState() => _VerifyPinScreenState();
}

class _VerifyPinScreenState extends State<_VerifyPinScreen> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('delete_all'))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(S.xl),
          child: Column(children: [
            Text(context.t('enter_current_pin'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: S.xxl),
            PinPad(
              error: _error,
              onComplete: (pin) async {
                if (app.pins.verify(PinKind.worker, pin)) {
                  Navigator.pop(context, true);
                  return true;
                }
                setState(() => _error = context.t('pin_wrong'));
                return false;
              },
            ),
          ]),
        ),
      ),
    );
  }
}

class _ChangePinScreen extends StatefulWidget {
  const _ChangePinScreen({required this.kind});
  final PinKind kind;

  @override
  State<_ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<_ChangePinScreen> {
  int _stage = 0; // 0 current, 1 new, 2 confirm
  String? _new;
  String? _error;

  Future<bool> _done(String pin) async {
    final app = context.app;
    switch (_stage) {
      case 0:
        if (!app.pins.verify(widget.kind, pin)) {
          setState(() => _error = context.t('pin_wrong'));
          return false;
        }
        setState(() {
          _stage = 1;
          _error = null;
        });
      case 1:
        final other = widget.kind == PinKind.worker ? PinKind.supervisor : PinKind.worker;
        if (app.pins.matches(other, pin)) {
          setState(() => _error = context.t('sup_pin_same'));
          return false;
        }
        setState(() {
          _new = pin;
          _stage = 2;
          _error = null;
        });
      default:
        if (pin != _new) {
          setState(() {
            _stage = 1;
            _error = context.t('pin_mismatch');
          });
          return false;
        }
        await app.pins.set(widget.kind, pin);
        if (mounted) Navigator.pop(context, true);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final title = context.t(widget.kind == PinKind.worker ? 'change_pin' : 'change_sup_pin');
    final prompt = context.t(['enter_current_pin', 'setup_pin_title', 'confirm_pin'][_stage]);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(S.xl),
          child: Column(children: [
            Text(prompt, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: S.xxl),
            PinPad(key: ValueKey(_stage), onComplete: _done, error: _error),
          ]),
        ),
      ),
    );
  }
}
