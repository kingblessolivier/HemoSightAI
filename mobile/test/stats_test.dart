import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/data/models.dart';
import 'package:hemosight/core/data/stats.dart';

Screening s(int daysAgo, {bool refer = false, String status = Referral.notNeeded, double? hb, int age = 30, String sex = 'F', String v = 'A'}) {
  final now = DateTime(2026, 12, 15, 12);
  return Screening(
    id: '$daysAgo-$refer-$hb',
    createdAt: now.subtract(Duration(days: daysAgo)),
    ageMonths: age,
    sex: sex,
    village: v,
    label: refer ? Label.anemic : Label.notAnemic,
    probability: refer ? 0.7 : 0.2,
    threshold: 0.463,
    modelVersion: 'test',
    retakes: 0,
    referralStatus: refer && status == Referral.notNeeded ? Referral.pending : status,
    hb: hb,
  );
}

void main() {
  final now = DateTime(2026, 12, 15, 12);

  test('referral, follow-up and confirmation numbers', () {
    final items = [
      s(1),
      s(2, refer: true), // pending, not overdue
      s(20, refer: true), // pending, overdue
      s(3, refer: true, status: Referral.completed, hb: 9.5), // confirmed anemic
      s(4, refer: true, status: Referral.completed, hb: 12.1), // not anemic
      s(5, refer: true, status: Referral.notDone),
    ];
    final st = Stats(items, [QualityEvent(now, ['blurry']), QualityEvent(now, ['too_dark'])], now);
    expect(st.screened, 6);
    expect(st.referred, 5);
    expect(st.pending, 2);
    expect(st.overdue, 1);
    expect(st.followUpCompletion, closeTo(3 / 5, 1e-9));
    expect(st.ppv, closeTo(0.5, 1e-9));
    expect(st.meanHb, closeTo((9.5 + 12.1) / 2, 1e-9));
    expect(st.retakeRate, closeTo(2 / 8, 1e-9));
  });

  test('groups and periods', () {
    final items = [s(1, age: 8), s(1, age: 20, sex: 'M', refer: true), s(1, age: 50, v: 'B')];
    final st = Stats(items, const [], now);
    expect(st.byAge['6-11']!.screened, 1);
    expect(st.byAge['12-23']!.referred, 1);
    expect(st.bySex['M']!.screened, 1);
    expect(st.byVillage.keys.first, 'A');
    final r = periodRange(Period.lastMonth, now);
    expect(r.from, DateTime(2026, 11));
    expect(r.to, DateTime(2026, 12));
    expect(st.weekly().length, 8);
    expect(Stats(const [], const [], now).referralRate, isNull);
  });
}
