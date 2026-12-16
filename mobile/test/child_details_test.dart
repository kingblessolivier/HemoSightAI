import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/data/models.dart';
import 'package:hemosight/core/data/stats.dart';
import 'package:hemosight/core/export/export.dart';

Screening child({String id = 'a', bool refer = true, String? name, String? centre, List<String> risks = const [], String? phone}) => Screening(
      id: id,
      createdAt: DateTime(2026, 12, 10, 9),
      childCode: 'K-12',
      childName: name,
      isibo: 'Isibo Ubumwe',
      location: 'Bugesera / Ngeruka / Gihembe',
      caregiverPhone: phone,
      healthCentre: centre,
      risks: risks,
      ageMonths: 20,
      sex: 'F',
      village: 'Kagasa',
      label: refer ? Label.anemic : Label.notAnemic,
      probability: refer ? 0.7 : 0.2,
      threshold: 0.463,
      modelVersion: 'test',
      retakes: 0,
      referralStatus: refer ? Referral.pending : Referral.notNeeded,
    );

void main() {
  test('child details survive a save and load (D25)', () {
    final a = child(name: 'Uwase Aline', centre: 'Gahanga HC', risks: [Risk.palePalms, Risk.fever], phone: '0788123456');
    final b = Screening.fromMap(a.toMap());
    expect(b.childName, 'Uwase Aline');
    expect(b.isibo, 'Isibo Ubumwe');
    expect(b.location, 'Bugesera / Ngeruka / Gihembe');
    expect(b.caregiverPhone, '0788123456');
    expect(b.healthCentre, 'Gahanga HC');
    expect(b.risks, [Risk.palePalms, Risk.fever]);
    expect(b.displayName, 'Uwase Aline');
    expect(Screening.fromMap(child().toMap()).risks, isEmpty);
    expect(child().displayName, 'K-12');
  });

  test('centre, sign and follow-up numbers', () {
    final now = DateTime(2026, 12, 15);
    final st = Stats([
      child(id: '1', centre: 'Gahanga HC', risks: [Risk.palePalms]),
      child(id: '2', centre: 'Gahanga HC', refer: false),
      child(id: '3', risks: [Risk.palePalms, Risk.iron], refer: false),
    ], const [], now);
    expect(st.byCentre['Gahanga HC']!.screened, 2);
    expect(st.byCentre['Gahanga HC']!.referred, 1);
    expect(st.byCentre['-']!.screened, 1);
    expect(st.byRisk[Risk.palePalms]!.screened, 2);
    expect(st.byRisk[Risk.palePalms]!.referred, 1);
    expect(st.toFollow.map((s) => s.id), ['1']);
  });

  test('CSV never holds the phone; names only when asked (D25)', () {
    final items = [child(name: 'Uwase Aline', centre: 'Gahanga HC', risks: [Risk.fever], phone: '0788123456')];
    final plain = screeningsCsv(items);
    expect(plain, isNot(contains('0788123456')));
    expect(plain, isNot(contains('Uwase')));
    expect(plain, isNot(contains('Isibo Ubumwe')));
    expect(plain, contains('Gahanga HC'));
    expect(plain, contains('fever'));
    final named = screeningsCsv(items, names: true);
    expect(named, contains('Uwase Aline'));
    expect(named, contains('Isibo Ubumwe'));
    expect(named, isNot(contains('0788123456')));
    expect(named.split('\n').first.split(',').length, named.split('\n')[1].split(',').length);
  });
}
