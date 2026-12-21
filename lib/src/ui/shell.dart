import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../changelog.dart';
import '../clipboard_guard.dart';
import '../l10n.dart';
import '../master_vault.dart';
import '../platform_bridge.dart';
import '../settings.dart';
import '../updater.dart';
import '../vault_crypto.dart';
import 'about.dart';
import 'components.dart';
import 'decrypt_page.dart';
import 'encrypt_page.dart';
import 'generator_page.dart';
import 'logo.dart';
import 'settings_page.dart';
import 'theme.dart';

typedef _Destination = ({IconData icon, IconData selectedIcon, String label, String shortcut});

List<_Destination> _destinations(S s) => [
      (
        icon: Icons.lock_outline_rounded,
        selectedIcon: Icons.lock_rounded,
        label: s.navEncrypt,
        shortcut: 'E',
      ),
      (
        icon: Icons.lock_open_outlined,
        selectedIcon: Icons.lock_open_rounded,
        label: s.navDecrypt,
        shortcut: 'D',
      ),
      (
        icon: Icons.casino_outlined,
        selectedIcon: Icons.casino_rounded,
        label: s.navGenerator,
        shortcut: 'G',
      ),
    ];

/// Ctrl na Windows/Linuxe, Cmd na Macu.
bool get _isMac => !kIsWeb && Platform.isMacOS;
bool get _isDesktop => !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

/// Rozloženie aplikácie: na širokej obrazovke bočný panel (a od 1240 px aj
/// pravý stĺpec), na mobile horná lišta s logom a spodná navigácia.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.clipboard,
    required this.vault,
    required this.incoming,
  });

  final ClipboardGuard clipboard;
  final MasterPasswordVault vault;

  /// Zdieľaný text (Android), dlaždica alebo menu v lište (Windows).
  final ValueNotifier<IncomingRequest?> incoming;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

/// Index stránky Nastavenia (na počítači súčasť menu).
const _settingsIndex = 3;

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _encryptSecret = TextEditingController();
  final _decryptInput = TextEditingController();

  /// Nastavenia otvorené ako samostatná obrazovka (mobil, úzke okno).
  Route<void>? _settingsRoute;
  S? _trayLanguage;

  void _select(int index) => setState(() => _index = index);

  void _encryptGenerated(String password) {
    _encryptSecret.text = password;
    setState(() => _index = 0);
  }

  @override
  void initState() {
    super.initState();
    widget.incoming.addListener(_onIncoming);
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onIncoming();
      _maybeShowWhatsNew();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Texty menu v lište v jazyku appky (aj po zmene jazyka).
    final s = S.of(context);
    if (WindowsTray.supported && !identical(s, _trayLanguage)) {
      _trayLanguage = s;
      WindowsTray.configure(
        tooltip: 'Chameo',
        open: s.trayOpen,
        generator: s.generatorTitle,
        quit: s.trayQuit,
        notice: s.trayNotice,
      );
    }
  }

  @override
  void dispose() {
    widget.incoming.removeListener(_onIncoming);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _encryptSecret.clear();
    _encryptSecret.dispose();
    _decryptInput.dispose();
    super.dispose();
  }

  /// Zavrie samostatnú obrazovku nastavení, ak je otvorená navrchu.
  /// Vráti false, ak je navrchu niečo iné (napr. dialóg).
  bool _closeSettingsRoute() {
    final route = _settingsRoute;
    if (route == null || !route.isActive) return ModalRoute.of(context)?.isCurrent ?? true;
    if (!route.isCurrent) return false;
    Navigator.of(context).removeRoute(route);
    _settingsRoute = null;
    return true;
  }

  void _onIncoming() {
    final request = widget.incoming.value;
    if (request == null || !mounted) return;
    widget.incoming.value = null;
    _closeSettingsRoute();
    if (request.page == 'generator') _select(2);
    final text = request.text?.trim();
    if (text == null || text.isEmpty) return;
    if (VaultCrypto.looksEncrypted(text)) {
      _decryptInput.text = text;
      _select(1);
    } else {
      _encryptSecret.text = text;
      _select(0);
    }
    showAppSnack(context, S.of(context).fromShare);
  }

  /// Ctrl+E / D / G = stránky, Ctrl+, = nastavenia (na Macu Cmd).
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final keyboard = HardwareKeyboard.instance;
    final modifier = _isMac ? keyboard.isMetaPressed : keyboard.isControlPressed;
    if (!modifier || keyboard.isAltPressed || keyboard.isShiftPressed) return false;
    final target = switch (event.logicalKey) {
      LogicalKeyboardKey.keyE => 0,
      LogicalKeyboardKey.keyD => 1,
      LogicalKeyboardKey.keyG => 2,
      LogicalKeyboardKey.comma => _settingsIndex,
      _ => null,
    };
    if (target == null) return false;
    // Nad appkou je dialóg – skratky nechaj tak.
    if (!_closeSettingsRoute()) return false;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.wide;
    if (target == _settingsIndex && !wide) {
      _openSettings();
    } else {
      _select(target);
    }
    return true;
  }

  /// Po aktualizácii raz ukáže, čo je nové. Pri prvom spustení nič.
  void _maybeShowWhatsNew() {
    final controller = SettingsScope.of(context);
    final last = controller.value.lastSeenVersion;
    if (last == appVersion) return;
    controller.update(controller.value.copyWith(lastSeenVersion: appVersion));
    if (last == null) return;
    final entries = changesSince(last, appVersion);
    if (entries.isNotEmpty) showWhatsNew(context, entries);
  }

  /// Na mobile sa nastavenia otvoria ako samostatná obrazovka.
  void _openSettings() {
    if (_settingsRoute?.isActive ?? false) return;
    final route = MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(
          backgroundColor: context.colors.background,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: overlayStyleFor(context.colors),
        ),
        body: SettingsPage(vault: widget.vault, clipboard: widget.clipboard),
      ),
    );
    _settingsRoute = route;
    Navigator.of(context).push(route).whenComplete(() {
      if (identical(_settingsRoute, route)) _settingsRoute = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    final destinations = _destinations(s);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.wide;
    // Pri zúžení okna z nastavení späť na prvú stránku.
    final index = !wide && _index == _settingsIndex ? 0 : _index;
    final pages = IndexedStack(
      index: index,
      children: [
        EncryptPage(
          clipboard: widget.clipboard,
          vault: widget.vault,
          secretController: _encryptSecret,
        ),
        DecryptPage(
          clipboard: widget.clipboard,
          vault: widget.vault,
          inputController: _decryptInput,
        ),
        GeneratorPage(clipboard: widget.clipboard, onEncrypt: _encryptGenerated),
        if (wide) SettingsPage(vault: widget.vault, clipboard: widget.clipboard),
      ],
    );

    if (wide) {
      final showPanel = width >= Breakpoints.extraWide;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyleFor(c),
        child: Scaffold(
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Sidebar(selected: index, onSelect: _select, destinations: destinations),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: pages),
                      if (!showPanel)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 12,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: ClipboardBanner(clipboard: widget.clipboard),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (showPanel) _SidePanel(clipboard: widget.clipboard),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: overlayStyleFor(c),
        titleSpacing: 16,
        title: const ChameoLockup(markSize: 30, fontSize: 21),
        actions: [
          IconButton(
            tooltip: s.navSettings,
            color: c.textMuted,
            icon: const Icon(Icons.settings_rounded),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: pages,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipboardBanner(clipboard: widget.clipboard),
          NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  fontFamily: kFont,
                  fontSize: 12.5,
                  fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
                  color: states.contains(WidgetState.selected) ? c.text : c.textMuted,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected) ? Colors.white : c.textMuted,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: _select,
              backgroundColor: c.sidebar,
              surfaceTintColor: Colors.transparent,
              indicatorColor: c.primary,
              height: 70,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.onSelect, required this.destinations});

  final int selected;
  final ValueChanged<int> onSelect;
  final List<_Destination> destinations;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return Container(
      width: 252,
      decoration: BoxDecoration(
        color: c.sidebar,
        border: c.isDark ? null : Border(right: BorderSide(color: c.outline)),
      ),
      // Pri nízkom okne sa panel dá posúvať, inak drží kartu dole.
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
            sliver: SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Align(alignment: Alignment.centerLeft, child: ChameoLockup()),
                  ),
                  const SizedBox(height: 44),
                  for (var i = 0; i < destinations.length; i++)
                    _NavItem(
                      icon: selected == i ? destinations[i].selectedIcon : destinations[i].icon,
                      label: destinations[i].label,
                      shortcut: _isDesktop ? shortcutLabel(destinations[i].shortcut) : null,
                      selected: selected == i,
                      onTap: () => onSelect(i),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: c.outline),
                  ),
                  _NavItem(
                    icon: selected == _settingsIndex ? Icons.settings_rounded : Icons.settings_outlined,
                    label: s.navSettings,
                    shortcut: _isDesktop ? shortcutLabel(',') : null,
                    selected: selected == _settingsIndex,
                    onTap: () => onSelect(_settingsIndex),
                  ),
                  const Spacer(),
                  const _OfflineCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.shortcut,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Klávesová skratka zobrazená vpravo (len na počítači).
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? Colors.white : c.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? c.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 21, color: fg),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                if (shortcut != null)
                  Text(
                    shortcut!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white70 : c.textFaint,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineCard extends StatelessWidget {
  const _OfflineCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.isDark ? c.card : c.background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon: Icons.cloud_off_rounded, color: c.success, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.offlineMode,
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.offlineText,
            style: TextStyle(color: c.textMuted, fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => showAboutChameo(context),
            style: TextButton.styleFrom(
              foregroundColor: c.accentText,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
            ),
            child: Text(s.howItWorks),
          ),
        ],
      ),
    );
  }
}

/// Pravý stĺpec na veľmi širokých oknách – karty v štýle predlohy.
class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.clipboard});

  final ClipboardGuard clipboard;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return SizedBox(
      width: 300,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 36, 32, 24),
        children: [
          ListenableBuilder(
            listenable: clipboard,
            builder: (context, _) => _InfoCard(
              title: s.clipboard,
              subtitle: clipboard.isActive ? s.clearsIn(clipboard.secondsLeft) : s.nothingToClear,
              icon: Icons.content_paste_rounded,
              color: c.coral,
              progress: clipboard.isActive ? clipboard.progress : 0,
              action: clipboard.isActive
                  ? TextButton(
                      onPressed: clipboard.clearNow,
                      style: TextButton.styleFrom(
                        foregroundColor: c.coral,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(s.clearNow),
                    )
                  : null,
            ),
          ),
          _InfoCard(
            title: s.cipher,
            subtitle: s.cipherText,
            icon: Icons.lock_rounded,
            color: c.primary,
          ),
          _InfoCard(
            title: s.key,
            subtitle: s.keyText,
            icon: Icons.key_rounded,
            color: c.pink,
          ),
          _InfoCard(
            title: s.storage,
            subtitle: s.storageText,
            icon: Icons.cloud_off_rounded,
            color: c.success,
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.progress,
    this.action,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final double? progress;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: c.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: c.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(color: c.textMuted, fontSize: 13, height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IconTile(icon: icon, color: color),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 16),
            AppProgressBar(value: progress!, color: color),
          ],
          if (action != null) ...[
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerLeft, child: action!),
          ],
        ],
      ),
    );
  }
}
