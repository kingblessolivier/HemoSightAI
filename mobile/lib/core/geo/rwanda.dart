// Rwanda administrative locations, bundled offline (scripts/make_rwanda_locations.py,
// source jnkindi/rwanda-locations-json, MIT). Province > District > Sector > Cell > Village.
import 'dart:convert';

import 'package:flutter/services.dart';

class GeoNode {
  GeoNode(this.name, this.children);
  final String name;
  final List<GeoNode> children; // empty for villages
}

class VillageHit {
  VillageHit(this.province, this.district, this.sector, this.cell, this.village);
  final String province, district, sector, cell, village;
  String get path => '$district / $sector / $cell';
}

/// Levels in order. Index 0 = province ... 4 = village.
const geoLevels = ['province', 'district', 'sector', 'cell', 'village'];

/// Kinyarwanda names of the provinces (the list stores them in English).
const provinceRw = {
  'East': 'Iburasirazuba',
  'West': 'Iburengerazuba',
  'North': 'Amajyaruguru',
  'South': 'Amajyepfo',
  'Kigali': 'Umujyi wa Kigali',
};

class RwandaGeo {
  RwandaGeo._(this.provinces, this._villages);
  final List<GeoNode> provinces;
  final List<VillageHit> _villages;

  static RwandaGeo? _cache;

  static Future<RwandaGeo> load() async {
    if (_cache != null) return _cache!;
    final raw = jsonDecode(await rootBundle.loadString('assets/geo/rwanda_locations.json')) as Map<String, dynamic>;
    final villages = <VillageHit>[];
    GeoNode node(List<dynamic> e, int depth, List<String> path) {
      final name = e[0] as String;
      final kids = e[1] as List<dynamic>;
      if (depth == 3) {
        for (final v in kids.cast<String>()) {
          villages.add(VillageHit(path[0], path[1], path[2], name, v));
        }
        return GeoNode(name, [for (final v in kids.cast<String>()) GeoNode(v, const [])]);
      }
      return GeoNode(name, [for (final k in kids) node(k as List<dynamic>, depth + 1, [...path, name])]);
    }

    final provinces = [for (final p in raw['p'] as List<dynamic>) node(p as List<dynamic>, 0, const [])];
    return _cache = RwandaGeo._(provinces, villages);
  }

  /// Children of the node at [path] (list of names from the province down).
  List<GeoNode> childrenOf(List<String> path) {
    var level = provinces;
    for (final name in path) {
      final n = level.where((e) => e.name == name);
      if (n.isEmpty) return const [];
      level = n.first.children;
    }
    return level;
  }

  /// Villages anywhere in Rwanda whose name starts with (then contains) [q].
  List<VillageHit> searchVillages(String q, {int limit = 40}) {
    final s = q.trim().toLowerCase();
    if (s.length < 2) return const [];
    final starts = <VillageHit>[], contains = <VillageHit>[];
    for (final v in _villages) {
      final n = v.village.toLowerCase();
      if (n.startsWith(s)) {
        starts.add(v);
      } else if (n.contains(s)) {
        contains.add(v);
      }
      if (starts.length >= limit) break;
    }
    return [...starts, ...contains].take(limit).toList();
  }
}
