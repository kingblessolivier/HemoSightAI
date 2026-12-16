// The supervisor report and the referral slip build in both languages, and every text
// they ask for exists in both (D29: the user's chosen language everywhere).
import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/data/models.dart';
import 'package:hemosight/core/data/stats.dart';
import 'package:hemosight/core/export/export.dart';
import 'package:hemosight/core/l10n/strings.dart';

import 'child_details_test.dart' show child;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final lang in ['en', 'rw']) {
    final asked = <String>{};
    String tr(String k, {Map<String, Object>? args}) {
      asked.add(k);
      var s = strings[k]?[lang] ?? k;
      args?.forEach((n, v) => s = s.replaceAll('{$n}', '$v'));
      return s;
    }

    String date(DateTime d) => '${d.day}/${d.month}/${d.year}';

    test('report and slip build in $lang', () async {
      final items = [
        child(id: '1', name: 'Uwase Aline', centre: 'Gahanga HC', risks: [Risk.palePalms]),
        child(id: '2', refer: false),
      ];
      final st = Stats(items, const [], DateTime(2026, 12, 30));
      final report = await buildReportPdf(
          stats: st, periodLabel: 'x', area: 'Kagasa', model: 'm', threshold: 0.463, tr: tr, date: date, names: true);
      expect((await report.save()).length, greaterThan(2000));
      final slip = await buildReferralSlipPdf(items.first, tr: tr, date: date);
      expect((await slip.save()).length, greaterThan(2000));
      final missing = asked.where((k) => strings[k]?[lang] == null).toList();
      expect(missing, isEmpty, reason: 'texts missing in $lang');
    });
  }
}
