// Indicators for the CHW and supervisor dashboards (docs/06_mobile_system_design.md,
// section 5). Pure Dart so they can be unit-tested.
import 'models.dart';

enum Period { thisMonth, lastMonth, threeMonths, all }

({DateTime? from, DateTime? to}) periodRange(Period p, DateTime now) {
  final monthStart = DateTime(now.year, now.month);
  return switch (p) {
    Period.thisMonth => (from: monthStart, to: null),
    Period.lastMonth => (from: DateTime(now.year, now.month - 1), to: monthStart),
    Period.threeMonths => (from: DateTime(now.year, now.month - 2), to: null),
    Period.all => (from: null, to: null),
  };
}

class GroupStat {
  GroupStat(this.screened, this.referred);
  final int screened;
  final int referred;
  double? get rate => screened == 0 ? null : referred / screened;
}

class Stats {
  Stats(this.items, this.quality, this.now);

  final List<Screening> items;
  final List<QualityEvent> quality;
  final DateTime now;

  int get screened => items.length;
  int get referred => items.where((s) => s.referred).length;
  double? get referralRate => screened == 0 ? null : referred / screened;

  Iterable<Screening> get _referredItems => items.where((s) => s.referred);
  int get pending => _referredItems.where((s) => s.pending).length;
  int get overdue => _referredItems.where((s) => s.overdue(now)).length;
  int get withOutcome => _referredItems.where((s) => !s.pending).length;
  double? get followUpCompletion => referred == 0 ? null : withOutcome / referred;

  Iterable<Screening> get _tested => items.where((s) => s.hb != null);
  int get tested => _tested.length;
  int get testedReferred => _referredItems.where((s) => s.hb != null).length;

  /// Positive predictive value: confirmed anemic among referred children with an Hb result.
  double? get ppv {
    final t = _referredItems.where((s) => s.hb != null).toList();
    return t.isEmpty ? null : t.where((s) => s.confirmedAnemic!).length / t.length;
  }

  double? get meanHb {
    final t = _tested.toList();
    return t.isEmpty ? null : t.map((s) => s.hb!).reduce((a, b) => a + b) / t.length;
  }

  int get retakes => quality.length;
  double? get retakeRate => (retakes + screened) == 0 ? null : retakes / (retakes + screened);

  Map<String, GroupStat> _by(String Function(Screening) key, List<String> order) {
    final out = {for (final k in order) k: GroupStat(0, 0)};
    for (final s in items) {
      final k = key(s);
      final g = out[k] ?? GroupStat(0, 0);
      out[k] = GroupStat(g.screened + 1, g.referred + (s.referred ? 1 : 0));
    }
    return out;
  }

  Map<String, GroupStat> get byAge => _by((s) => s.ageGroup, const ['6-11', '12-23', '24-59']);
  Map<String, GroupStat> get bySex => _by((s) => s.sex, const ['F', 'M']);
  Map<String, GroupStat> get byVillage {
    final m = _by((s) => s.village, const []);
    final keys = m.keys.toList()..sort((a, b) => m[b]!.screened.compareTo(m[a]!.screened));
    return {for (final k in keys) k: m[k]!};
  }

  Map<String, GroupStat> get byCentre {
    final m = _by((s) => (s.healthCentre?.isNotEmpty ?? false) ? s.healthCentre! : '-', const []);
    final keys = m.keys.toList()..sort((a, b) => m[b]!.screened.compareTo(m[a]!.screened));
    return {for (final k in keys) k: m[k]!};
  }

  /// For each risk sign: children with that sign answered yes, and how many were referred.
  Map<String, GroupStat> get byRisk => {
    for (final r in Risk.all)
      r: GroupStat(items.where((s) => s.risks.contains(r)).length, items.where((s) => s.risks.contains(r) && s.referred).length),
  };

  /// Referred children still waiting for a blood-test result, overdue first.
  List<Screening> get toFollow => _referredItems.where((s) => s.pending).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// Screenings and referrals per week, oldest first, for the last [weeks] weeks.
  List<({DateTime start, int screened, int referred})> weekly({int weeks = 8}) {
    final today = DateTime(now.year, now.month, now.day);
    final thisWeek = today.subtract(Duration(days: today.weekday - 1));
    return List.generate(weeks, (i) {
      final start = thisWeek.subtract(Duration(days: 7 * (weeks - 1 - i)));
      final end = start.add(const Duration(days: 7));
      final w = items.where((s) => !s.createdAt.isBefore(start) && s.createdAt.isBefore(end));
      return (start: start, screened: w.length, referred: w.where((s) => s.referred).length);
    });
  }
}
