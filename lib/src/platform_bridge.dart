// Spojenie s natívnou časťou appky:
//   Android  – text zdieľaný z inej appky a dlaždica v rýchlych nastaveniach
//              (MainActivity.kt, GeneratorTileService.kt)
//   Windows  – ikona v lište pri hodinách (windows/runner/tray_icon.cpp)
// Na ostatných platformách (a v testoch) sa nič nedeje.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Čo má appka otvoriť: zdieľaný text alebo konkrétnu stránku.
@immutable
class IncomingRequest {
  const IncomingRequest({this.text, this.page});

  final String? text;

  /// Zatiaľ len 'generator'.
  final String? page;

  static IncomingRequest? fromPlatform(Object? value) {
    if (value is! Map) return null;
    final text = value['text'];
    final page = value['page'];
    final request = IncomingRequest(
      text: text is String && text.trim().isNotEmpty ? text : null,
      page: page is String ? page : null,
    );
    return request.text == null && request.page == null ? null : request;
  }
}

bool get _isAndroid => !kIsWeb && Platform.isAndroid;

abstract final class AndroidIncoming {
  static const _channel = MethodChannel('chameo/platform');

  /// Požiadavka, s ktorou sa appka spustila (zdieľanie, dlaždica).
  static Future<IncomingRequest?> take() async {
    if (!_isAndroid) return null;
    try {
      return IncomingRequest.fromPlatform(await _channel.invokeMethod<Object?>('takeIncoming'));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Požiadavky, ktoré prídu, keď už appka beží.
  static void listen(ValueChanged<IncomingRequest> onRequest) {
    if (!_isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incoming') {
        final request = IncomingRequest.fromPlatform(call.arguments);
        if (request != null) onRequest(request);
      }
      return null;
    });
  }
}

abstract final class WindowsTray {
  static const _channel = MethodChannel('chameo/tray');

  static bool get supported => !kIsWeb && Platform.isWindows;

  static void listen({
    required ValueChanged<String?> onOpen,
    required Future<void> Function() onQuit,
  }) {
    if (!supported) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'open':
          onOpen(call.arguments is String ? call.arguments as String : null);
        case 'quit':
          await onQuit();
      }
      return null;
    });
  }

  /// Zobrazí ikonu a nastaví texty menu v jazyku appky.
  static Future<void> configure({
    required String tooltip,
    required String open,
    required String generator,
    required String quit,
    required String notice,
  }) =>
      _call('configure', {
        'tooltip': tooltip,
        'open': open,
        'generator': generator,
        'quit': quit,
        'notice': notice,
      });

  /// Skryje okno do lišty. Vráti false, ak to nejde (napr. bez natívnej časti).
  static Future<bool> hideWindow({bool showNotice = false}) =>
      _call('hide', {'notice': showNotice});

  /// Odstráni ikonu a zatvorí okno (appka sa ukončí).
  static Future<void> quit() => _call('quit');

  /// Len odstráni ikonu (napr. pred spustením inštalátora aktualizácie).
  static Future<void> remove() => _call('remove');

  static Future<bool> _call(String method, [Object? arguments]) async {
    if (!supported) return false;
    try {
      await _channel.invokeMethod<void>(method, arguments);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
