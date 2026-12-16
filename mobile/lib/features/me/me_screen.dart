import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/security/pin.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import '../insights/insights_screen.dart';
import '../supervisor/supervisor_screen.dart';
import '../setup/area_form.dart';
import '../settings/about_screen.dart';

/// "Me" tab: the health worker's profile, settings, reports and privacy, as grouped
/// list cards under a tall brand header with an avatar (reference layout, D28).
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final area = [app.cell, app.sector].where((e) => e.isNotEmpty).join(', ');
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: BrandHeader(
              bottomPadding: S.xxl,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(S.xxl, S.xxl, S.xxl, 0),
                child: Row(children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.person_outline_rounded, color: Colors.white, size: 44),
                  ),
                  const SizedBox(width: S.lg),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('me_role'),
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                      if (area.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(area, style: const TextStyle(color: C.onDark2, fontSize: 16, fontWeight: FontWeight.w600)),
                      ],
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.xxxl),
            sliver: SliverList.list(children: [
              Reveal(
                child: ListCard(children: [
                  ListRow(
                    icon: Icons.map_outlined,
                    title: context.t('work_area'),
                    sub: app.villages.join(', '),
                    onTap: () => open(const _WorkAreaScreen()),
                  ),
                  ListRow(icon: Icons.translate_rounded, title: context.t('language'), trailing: const LangToggle()),
                  ListRow(icon: Icons.lock_reset_rounded, title: context.t('change_pin'), onTap: () => _changePin(context, PinKind.worker)),
                ]),
              ),
              const SizedBox(height: S.lg),
              Reveal(
                index: 1,
                child: ListCard(children: [
                  ListRow(icon: Icons.insights_outlined, title: context.t('nav_insights'), onTap: () => open(const InsightsScreen())),
                  ListRow(icon: Icons.description_outlined, title: context.t('supervisor_area'), onTap: () => open(const SupervisorScreen())),
                  ListRow(icon: Icons.key_outlined, title: context.t('change_sup_pin'), onTap: () => _changePin(context, PinKind.supervisor)),
                ]),
              ),
              const SizedBox(height: S.lg),
              Reveal(
                index: 2,
                child: ListCard(children: [
                  ListRow(icon: Icons.info_outline_rounded, title: context.t('about'), onTap: () => open(const AboutScreen())),
                  ListRow(icon: Icons.shield_outlined, title: context.t('privacy'), sub: context.t('privacy_body')),
                  ListRow(
                    icon: Icons.delete_outline_rounded,
                    title: context.t('delete_all'),
                    color: C.refer,
                    titleColor: C.refer,
                    onTap: () => _deleteAll(context),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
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
    return BrandPinScaffold(
      showBack: true,
      icon: const GlassIcon(Icons.delete_forever_rounded),
      title: context.t('delete_all'),
      subtitle: context.t('enter_current_pin'),
      pad: PinPad(
        onDark: true,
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
    return BrandPinScaffold(
      showBack: true,
      icon: GlassIcon(widget.kind == PinKind.worker ? Icons.lock_reset_rounded : Icons.key_rounded),
      title: title,
      subtitle: prompt,
      pad: PinPad(key: ValueKey(_stage), onComplete: _done, error: _error, onDark: true),
    );
  }
}

/// Edit the cell, villages and health centres after setup.
class _WorkAreaScreen extends StatefulWidget {
  const _WorkAreaScreen();

  @override
  State<_WorkAreaScreen> createState() => _WorkAreaScreenState();
}

class _WorkAreaScreenState extends State<_WorkAreaScreen> {
  final _form = GlobalKey<AreaFormState>();

  @override
  Widget build(BuildContext context) => BrandPage(
        title: context.t('work_area'),
        bottom: FilledButton(
          onPressed: () async {
            if (await _form.currentState?.save() ?? false) {
              if (context.mounted) Navigator.pop(context);
            }
          },
          child: Text(context.t('save')),
        ),
        children: [AreaForm(key: _form)],
      );
}
