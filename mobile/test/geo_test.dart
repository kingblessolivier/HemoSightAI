import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/geo/rwanda.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Rwanda location list loads with every level', () async {
    final geo = await RwandaGeo.load();
    expect(geo.provinces.map((p) => p.name).toSet(), {'East', 'Kigali', 'North', 'South', 'West'});
    final districts = geo.provinces.expand((p) => p.children).toList();
    expect(districts.length, 30);
    expect(provinceRw.keys.toSet(), geo.provinces.map((p) => p.name).toSet());

    // walk one branch down to the villages
    final path = <String>[];
    var level = geo.childrenOf(path);
    while (level.isNotEmpty && path.length < 4) {
      path.add(level.first.name);
      level = geo.childrenOf(path);
    }
    expect(path.length, 4);
    expect(level, isNotEmpty);
    expect(level.first.children, isEmpty);
  });

  test('village search finds names and gives their place', () async {
    final geo = await RwandaGeo.load();
    expect(geo.searchVillages('a'), isEmpty); // too short
    final hits = geo.searchVillages('ki');
    expect(hits, isNotEmpty);
    expect(hits.length, lessThanOrEqualTo(40));
    expect(hits.first.village.toLowerCase(), startsWith('ki'));
    expect(hits.first.path.split(' / ').length, 3);
  });
}
