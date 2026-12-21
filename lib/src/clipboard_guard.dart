import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Skopíruje text do schránky a po [clearAfter] ju vymaže (ak je [enabled]).
///
/// Odpočet sa ráta od pevného času, takže keď systém appku na chvíľu uspí
/// (iOS), schránka sa vymaže hneď po návrate.
class ClipboardGuard extends ChangeNotifier {
  ClipboardGuard({this.clearAfter = const Duration(seconds: 45), this.enabled = true});

  /// Za aký čas sa schránka vymaže (nastavenia).
  Duration clearAfter;

  /// Či sa schránka maže automaticky (nastavenia).
  bool enabled;

  /// Zmena z nastavení. Vypnutie zruší prebiehajúci odpočet (schránku nechá tak).
  void configure({required bool enabled, required Duration clearAfter}) {
    this.enabled = enabled;
    this.clearAfter = clearAfter;
    if (!enabled && isActive) {
      _ticker?.cancel();
      _ticker = null;
      _deadline = null;
      _copied = null;
      _secondsLeft = 0;
      if (!_disposed) notifyListeners();
    }
  }

  /// Na Androide ide kopírovanie cez MainActivity.kt, ktorá text označí ako
  /// citlivý (Android 13+ ho neukáže v náhľade a klávesnice ho neuložia
  /// do histórie schránky). Ak kanál chýba, použije sa bežná schránka.
  static const MethodChannel _androidChannel = MethodChannel('chameo/platform');

  Timer? _ticker;
  DateTime? _deadline;
  String? _copied;
  int _secondsLeft = 0;
  bool _disposed = false;

  bool get isActive => _deadline != null;
  int get secondsLeft => _secondsLeft;
  double get progress {
    final total = clearAfter.inSeconds;
    return (!isActive || total <= 0) ? 0 : _secondsLeft / total;
  }

  Future<void> copy(String text) async {
    await _write(text);
    if (!enabled) return;
    _copied = text;
    _deadline = DateTime.now().add(clearAfter);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => checkDeadline());
    _refresh();
  }

  /// Zavolaj aj pri návrate appky do popredia.
  void checkDeadline() {
    final deadline = _deadline;
    if (deadline == null) return;
    if (DateTime.now().isBefore(deadline)) {
      _refresh();
    } else {
      unawaited(clearNow());
    }
  }

  Future<void> clearNow() async {
    final copied = _copied;
    _ticker?.cancel();
    _ticker = null;
    _deadline = null;
    _copied = null;
    _secondsLeft = 0;
    if (!_disposed) notifyListeners();
    if (copied == null) return;

    // Na počítači schránku čítať smieme bez otravných hlášok, tak skontrolujeme,
    // či v nej je stále náš text – nech nezmažeme niečo, čo si skopíroval medzitým.
    // Na mobile čítanie schránky vyvolá systémové upozornenie, tam mažeme vždy.
    if (_isDesktop) {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        final text = current?.text;
        if (text != null && text.isNotEmpty && text != copied) return;
      } on PlatformException {
        // Nevieme prečítať – radšej vymažeme.
      }
    }
    await _clearSystemClipboard();
  }

  void _refresh() {
    final deadline = _deadline;
    if (deadline == null || _disposed) return;
    final ms = deadline.difference(DateTime.now()).inMilliseconds;
    _secondsLeft = math.min(math.max(0, (ms / 1000).ceil()), clearAfter.inSeconds);
    notifyListeners();
  }

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  static Future<void> _write(String text) async {
    if (_isAndroid) {
      try {
        await _androidChannel.invokeMethod<void>('copySensitive', {'text': text});
        return;
      } on MissingPluginException {
        // MainActivity.kt nie je na mieste – pokračuj bežnou cestou.
      } on PlatformException {
        // dtto
      }
    }
    await Clipboard.setData(ClipboardData(text: text));
  }

  static Future<void> _clearSystemClipboard() async {
    if (_isAndroid) {
      try {
        await _androidChannel.invokeMethod<void>('clear');
        return;
      } on MissingPluginException {
        // pokračuj bežnou cestou
      } on PlatformException {
        // dtto
      }
    }
    await Clipboard.setData(const ClipboardData(text: ''));
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
