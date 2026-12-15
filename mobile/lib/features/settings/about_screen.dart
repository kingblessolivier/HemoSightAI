import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final v = app.meta.validation;
    Widget section(IconData icon, String title, Widget body) => Padding(
          padding: const EdgeInsets.only(bottom: S.lg),
          child: Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [IconBadge(icon, size: 36), const SizedBox(width: S.md), Text(title, style: tt.titleMedium)]),
              const SizedBox(height: S.md),
              body,
            ]),
          ),
        );
    Widget kv(String k, String val) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [Expanded(child: Text(k, style: tt.bodyMedium)), Text(val, style: tt.titleSmall)]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(context.t('about'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.xl, S.sm, S.xl, S.xxxl), children: [
        Center(
          child: Column(children: [
            const Logo(size: 72),
            const SizedBox(height: S.md),
            Text('HemoSight AI', style: tt.headlineSmall),
            Text(context.t('tagline'), style: tt.bodyMedium),
            const SizedBox(height: S.xxl),
          ]),
        ),
        section(Icons.remove_red_eye_rounded, context.t('about_what'), Text(context.t('about_what_body'), style: tt.bodyLarge)),
        section(
          Icons.dataset_rounded,
          context.t('about_data'),
          Text(app.meta.trainingData ?? (app.meta.standIn ? 'Development stand-in model (random weights)' : '-'), style: tt.bodyLarge),
        ),
        if (v != null)
          section(
            Icons.analytics_rounded,
            context.t('about_accuracy'),
            Column(children: [
              kv(context.t('recall'), pct((v['recall'] as num?)?.toDouble())),
              kv(context.t('specificity'), pct((v['specificity'] as num?)?.toDouble())),
              kv('AUROC', (v['auroc'] as num?)?.toStringAsFixed(2) ?? '–'),
              const SizedBox(height: S.sm),
              Text('Validation set, ${(v['n'] as num?)?.toInt() ?? '?'} photos (Ghana). See docs/03_model_report.md and 05_test_report.md.',
                  style: tt.bodySmall),
            ]),
          ),
        section(Icons.warning_amber_rounded, context.t('about_limits'), Text(context.t('about_limits_body'), style: tt.bodyLarge)),
        section(
          Icons.groups_rounded,
          context.t('about_team'),
          Text('NSENGIMANA Olivier · NIYONTEZE Alphonse · MUNEZERO Michel · NSHIMIYIMANA Thacien\nAdvanced Applied AI, PACE Institute',
              style: tt.bodyLarge),
        ),
        Panel(
          child: Column(children: [
            kv(context.t('model_in_use'), app.meta.name),
            kv(context.t('threshold'), app.meta.threshold.toStringAsFixed(3)),
            kv(context.t('version'), '1.0.0'),
          ]),
        ),
        const SizedBox(height: S.lg),
        Text('Font: Manrope (SIL Open Font License). Datasets: Ghana conjunctiva (Mendeley nt7r8hv2pz, CC BY 4.0), Eyes-defy-anemia (CC BY 4.0).',
            style: tt.bodySmall, textAlign: TextAlign.center),
      ]),
    );
  }
}
