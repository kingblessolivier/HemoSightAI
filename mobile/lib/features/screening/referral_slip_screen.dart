import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/data/models.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';

/// Shown to the caregiver: large code and dates, in Kinyarwanda first.
class ReferralSlipScreen extends StatelessWidget {
  const ReferralSlipScreen({super.key, required this.screening});
  final Screening screening;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final s = screening;
    String both(String k) => app.lang == 'rw' ? app.t(k, lang: 'rw') : '${app.t(k, lang: 'rw')} · ${app.t(k, lang: 'en')}';
    return BrandPage(
      title: context.t('slip_title'),
      bottom: FilledButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: Text(context.t('finish'))),
      children: [
        Container(
          decoration: BoxDecoration(color: C.surface, borderRadius: R.heroR, border: Border.all(color: C.line)),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(S.xl),
                decoration: const BoxDecoration(
                  color: C.refer,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(R.hero)),
                ),
                child: Row(
                  children: [
                    const Logo(size: 44),
                    const SizedBox(width: S.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.t('slip_title', lang: 'rw'),
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            app.t('slip_title', lang: 'en'),
                            style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(S.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (s.childName?.isNotEmpty ?? false) ...[
                      Text(s.childName!, style: const TextStyle(color: C.ink, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                      const SizedBox(height: S.lg),
                    ],
                    Text(both('slip_code'), style: tt.labelSmall),
                    const SizedBox(height: S.xs),
                    Text(s.childCode ?? app.t('slip_no_code'), style: const TextStyle(color: C.ink, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 1)),
                    const SizedBox(height: S.xl),
                    Row(
                      children: [
                        Expanded(
                          child: _Field(label: both('slip_screened_on'), value: fmtDate(context, s.createdAt)),
                        ),
                        Expanded(
                          child: _Field(label: both('slip_go_before'), value: fmtDate(context, s.dueBy), highlight: true),
                        ),
                      ],
                    ),
                    if (s.healthCentre?.isNotEmpty ?? false) ...[
                      const SizedBox(height: S.lg),
                      _Field(label: both('health_centre'), value: s.healthCentre!),
                    ],
                    const SizedBox(height: S.lg),
                    _Field(
                      label: both('slip_reason'),
                      value: app.t('slip_reason_text', lang: 'rw'),
                    ),
                    const SizedBox(height: S.xl),
                    const Divider(),
                    const SizedBox(height: S.lg),
                    Text(app.t('slip_body', lang: 'rw'), style: tt.titleMedium),
                    const SizedBox(height: S.xs),
                    Text(app.t('slip_body', lang: 'en'), style: tt.bodyMedium),
                    const SizedBox(height: S.lg),
                    Text(
                      '${context.t('months_short', args: {'n': s.ageMonths})} · ${context.t(s.sex == 'F' ? 'girl' : 'boy')} · ${s.village}${s.isibo?.isNotEmpty ?? false ? ' · ${s.isibo}' : ''}',
                      style: tt.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.highlight = false});
  final String label, value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: tt.labelSmall),
        const SizedBox(height: 2),
        Text(value, style: tt.titleMedium?.copyWith(color: highlight ? C.refer : C.ink)),
      ],
    );
  }
}
