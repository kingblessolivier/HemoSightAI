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
    Widget section(IconData icon, String title, Widget body, int i) => Reveal(
      index: i,
      child: Padding(
        padding: const EdgeInsets.only(bottom: S.md),
        child: Panel(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: C.brand, size: 28),
              const SizedBox(width: S.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tt.labelMedium),
                    const SizedBox(height: S.xs),
                    body,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    Widget kv(String k, String val) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(k, style: tt.bodyMedium)),
          Text(val, style: tt.titleSmall?.copyWith(color: C.brand)),
        ],
      ),
    );
    return BrandPage(
      title: context.t('about'),
      header: Row(
        children: [
          const Logo(size: 56, tile: false),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HemoSight AI',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                ),
                Text(
                  context.t('tagline'),
                  style: const TextStyle(color: C.onDark2, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Text(
            'v1.1.0',
            style: TextStyle(color: C.onDark2, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      children: [
        section(Icons.visibility_outlined, context.t('about_what'), Text(context.t('about_what_body'), style: tt.titleSmall), 0),
        if (v != null)
          section(
            Icons.analytics_outlined,
            context.t('about_accuracy'),
            Column(
              children: [
                kv(context.t('recall'), pct((v['recall'] as num?)?.toDouble())),
                kv(context.t('specificity'), pct((v['specificity'] as num?)?.toDouble())),
                kv('AUROC', (v['auroc'] as num?)?.toStringAsFixed(2) ?? '–'),
              ],
            ),
            1,
          ),
        section(
          Icons.dataset_outlined,
          context.t('about_data'),
          Text(app.meta.trainingData ?? (app.meta.standIn ? 'Development stand-in model' : '-'), style: tt.titleSmall),
          2,
        ),
        section(Icons.warning_amber_rounded, context.t('about_limits'), Text(context.t('about_limits_body'), style: tt.titleSmall), 3),
        section(
          Icons.groups_outlined,
          context.t('about_team'),
          Text('NSENGIMANA Olivier · NIYONTEZE Alphonse · MUNEZERO Michel · NSHIMIYIMANA Thacien', style: tt.titleSmall),
          4,
        ),
        const SizedBox(height: S.md),
        Text('Manrope (OFL) · CP-AnemiC (anemia model) · Eyes-defy-anemia, CC BY 4.0 (eyelid finder) · PACE Institute', style: tt.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: S.xs),
        Text(context.t('locations_credit'), style: tt.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }
}
