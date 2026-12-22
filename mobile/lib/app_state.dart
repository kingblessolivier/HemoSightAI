// App-wide state: settings, language, lock, database and model.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/data/db.dart';
import 'core/l10n/strings.dart';
import 'core/model/classifier.dart';
import 'core/model/eyelid_finder.dart';
import 'core/security/pin.dart';

class AppState extends ChangeNotifier {
  AppState._(this.prefs, this.db, this.meta) : pins = PinStore(prefs);

  final SharedPreferences prefs;
  final Db db;
  final ModelMeta meta;
  final PinStore pins;
  final Classifier classifier = Classifier();
  final EyelidFinder finder = EyelidFinder();

  bool unlocked = false;
  bool suppressLock = false; // while the camera app is open
  int revision = 0; // bumped when records change, so lists reload

  static Future<AppState> create() async {
    final prefs = await SharedPreferences.getInstance();
    final db = await Db.open();
    final meta = await ModelMeta.load();
    final s = AppState._(prefs, db, meta);
    s.classifier.load(); // warm up in the background
    s.finder.load();
    return s;
  }

  String get lang => prefs.getString('lang') ?? 'en';
  String get otherLang => lang == 'en' ? 'rw' : 'en';
  Future<void> setLang(String l) async {
    await prefs.setString('lang', l);
    notifyListeners();
  }

  bool get onboarded => prefs.getBool('onboarded') ?? false;
  Future<void> finishOnboarding() async {
    await prefs.setBool('onboarded', true);
    notifyListeners();
  }

  bool get setupDone => (prefs.getBool('setup_done') ?? false) && pins.isSet(PinKind.worker) && pins.isSet(PinKind.supervisor);
  Future<void> finishSetup() async {
    await prefs.setBool('setup_done', true);
    unlocked = true;
    notifyListeners();
  }

  String get province => prefs.getString('province') ?? '';
  String get district => prefs.getString('district') ?? '';
  String get sector => prefs.getString('sector') ?? '';
  String get cell => prefs.getString('cell') ?? '';
  List<String> get villages => prefs.getStringList('villages') ?? const [];
  Future<void> setArea({String province = '', String district = '', required String sector, required String cell, required List<String> villages}) async {
    await prefs.setString('province', province);
    await prefs.setString('district', district);
    await prefs.setString('sector', sector);
    await prefs.setString('cell', cell);
    await prefs.setStringList('villages', villages);
    notifyListeners();
  }

  /// 'District / Sector / Cell' of the worker's own area.
  String get areaPath => [district, sector, cell].where((e) => e.isNotEmpty).join(' / ');

  List<String> get healthCentres => prefs.getStringList('health_centres') ?? const [];
  Future<void> setHealthCentres(List<String> v) async {
    await prefs.setStringList('health_centres', v);
    notifyListeners();
  }

  String? get lastCentre => prefs.getString('last_centre');
  Future<void> setLastCentre(String v) => prefs.setString('last_centre', v);

  String? get lastVillage => prefs.getString('last_village');
  Future<void> setLastVillage(String v) => prefs.setString('last_village', v);

  void unlock() {
    unlocked = true;
    notifyListeners();
  }

  void lock() {
    if (suppressLock) return;
    unlocked = false;
    notifyListeners();
  }

  void changed() {
    revision++;
    notifyListeners();
  }

  Future<void> deleteEverything() async {
    await db.deleteAll();
    await prefs.clear();
    unlocked = false;
    revision++;
    notifyListeners();
  }

  /// Translate [key] into the current language (or [lang]); fills {n}, {d}, {s}.
  String t(String key, {String? lang, Map<String, Object>? args}) {
    var s = strings[key]?[lang ?? this.lang] ?? strings[key]?['en'] ?? key;
    args?.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  static String newId() {
    final r = Random.secure();
    String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
  }
}

/// Gives every widget below access to [AppState] and rebuilds on change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  AppState get app => AppScope.of(this);
  String t(String key, {Map<String, Object>? args}) => AppScope.of(this).t(key, args: args);
}
