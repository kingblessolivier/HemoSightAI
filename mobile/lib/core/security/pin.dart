// PINs are stored only as salted SHA-256 hashes. Five wrong tries lock entry for 30 s.
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PinKind { worker, supervisor }

class PinStore {
  PinStore(this._prefs);
  final SharedPreferences _prefs;

  static const maxTries = 5;
  static const lockout = Duration(seconds: 30);
  final _fails = <PinKind, int>{};
  final _lockedUntil = <PinKind, DateTime>{};

  String _key(PinKind k) => 'pin_${k.name}';

  bool isSet(PinKind k) => _prefs.getString(_key(k)) != null;

  Future<void> set(PinKind k, String pin) async {
    final rnd = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    await _prefs.setString(_key(k), '$salt:${_hash(salt, pin)}');
  }

  /// Seconds left before another try is allowed (0 = allowed).
  int waitSeconds(PinKind k) {
    final until = _lockedUntil[k];
    if (until == null) return 0;
    final s = until.difference(DateTime.now()).inSeconds;
    return s > 0 ? s + 1 : 0;
  }

  bool verify(PinKind k, String pin) {
    if (waitSeconds(k) > 0) return false;
    final stored = _prefs.getString(_key(k));
    if (stored == null) return false;
    final parts = stored.split(':');
    final ok = _hash(parts[0], pin) == parts[1];
    if (ok) {
      _fails[k] = 0;
    } else {
      _fails[k] = (_fails[k] ?? 0) + 1;
      if (_fails[k]! >= maxTries) {
        _fails[k] = 0;
        _lockedUntil[k] = DateTime.now().add(lockout);
      }
    }
    return ok;
  }

  bool matches(PinKind k, String pin) {
    final stored = _prefs.getString(_key(k));
    if (stored == null) return false;
    final parts = stored.split(':');
    return _hash(parts[0], pin) == parts[1];
  }

  static String _hash(String salt, String pin) => sha256.convert(utf8.encode('$salt|$pin')).toString();
}
