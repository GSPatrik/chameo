// Hlavné heslo zapamätané LEN v pamäti (RAM), kým je appka otvorená.
// Nikam sa neukladá. Zabudne sa po nastavenom čase bez použitia,
// pri zatvorení appky alebo tlačidlom „Zabudnúť“.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'vault_crypto.dart';

class MasterPasswordVault extends ChangeNotifier {
  MasterPasswordVault({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;

  Uint8List? _bytes;
  Timer? _timer;
  DateTime? _deadline;
  bool _enabled = true;
  Duration? _forgetAfter = const Duration(minutes: 15);
  bool _disposed = false;

  bool get enabled => _enabled;
  bool get hasPassword => _bytes != null;

  /// Zmena z nastavení. Vypnutie heslo hneď zabudne.
  void configure({required bool enabled, required Duration? forgetAfter}) {
    _enabled = enabled;
    _forgetAfter = forgetAfter;
    if (!enabled) {
      forget();
    } else {
      _restartTimer();
    }
  }

  /// Zapamätá si KÓPIU bajtov hesla (svoje bajty si volajúci zmaže sám).
  void remember(Uint8List password) {
    if (!_enabled || password.isEmpty) return;
    _clear();
    _bytes = Uint8List.fromList(password);
    _restartTimer();
    _notify();
  }

  /// Kópia hesla na jedno použitie – volajúci ju po použití zmaže.
  /// Predĺži čas do zabudnutia. Ak čas vypršal, vráti null.
  Uint8List? take() {
    checkDeadline();
    final bytes = _bytes;
    if (bytes == null) return null;
    _restartTimer();
    return Uint8List.fromList(bytes);
  }

  /// Zavolaj pri návrate appky do popredia (iOS v pozadí časovače nespúšťa).
  void checkDeadline() {
    final deadline = _deadline;
    if (_bytes != null && deadline != null && !_now().isBefore(deadline)) {
      forget();
    }
  }

  void forget() {
    final had = _bytes != null;
    _clear();
    if (had) _notify();
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
    final bytes = _bytes;
    if (bytes != null) wipeBytes(bytes);
    _bytes = null;
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
    final after = _forgetAfter;
    if (_bytes == null || after == null) return;
    _deadline = _now().add(after);
    _timer = Timer(after, forget);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clear();
    super.dispose();
  }
}
