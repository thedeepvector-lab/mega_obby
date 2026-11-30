import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/audio_service.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../avatar/avatar_screen.dart';
import '../leaderboard_screen.dart';
import '../shop/shop_screen.dart';
import '../worlds/worlds_screen.dart';
import 'home_tab.dart';

/// Main hub with the bottom navigation bar.
class HomeShell extends StatefulWidget {
  final int initialTab;
  const HomeShell({super.key, this.initialTab = 0});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late int _tab = widget.initialTab;
  int? _focusWorld;
  late final AppState _app;

  void go(int tab, {int? world}) {
    AudioService.instance.haptic(HapticStrength.select);
    setState(() {
      _tab = tab;
      if (world != null) _focusWorld = world;
    });
  }

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>()..addListener(_celebrate);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Silence menu music in the background (the game screen pauses itself too).
    if (state == AppLifecycleState.resumed) {
      AudioService.instance.resume();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      AudioService.instance.suspend();
    }
  }

  @override
  void dispose() {
    _app.removeListener(_celebrate);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _celebrate() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    final c = _app.takeCelebration();
    if (c == null) return;
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 3),
        content: Row(children: [
          Icon(c.icon, color: T.yellow, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.title, style: T.num(Colors.white, 16)),
              Text(c.subtitle, style: T.bodyStyle(Colors.white70, 13)),
            ]),
          ),
        ]),
      ));
  }

  @override
  Widget build(BuildContext context) {
    // Show queued celebrations when returning from a level.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _celebrate();
    });
    final tabs = <Widget>[
      HomeTab(onNavigate: go),
      WorldsScreen(focusWorld: _focusWorld),
      const AvatarScreen(),
      const ShopScreen(),
      const LeaderboardScreen(),
    ];
    return Scaffold(
      backgroundColor: T.bg,
      body: IndexedStack(index: _tab, children: [
        for (var i = 0; i < tabs.length; i++) TickerMode(enabled: i == _tab, child: tabs[i]),
      ]),
      bottomNavigationBar: _NavBar(index: _tab, onTap: go),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _NavBar({required this.index, required this.onTap});

  static const _items = [
    (Icons.home_rounded, 'HOME'),
    (Icons.public_rounded, 'WORLDS'),
    (Icons.checkroom_rounded, 'AVATAR'),
    (Icons.storefront_rounded, 'SHOP'),
    (Icons.emoji_events_rounded, 'RANKS'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: T.navy,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == index,
                  label: _items[i].$2,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: i == index ? T.sky : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: i == index ? Border.all(color: Colors.white.withOpacity(0.35), width: 2) : null,
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_items[i].$1, color: Colors.white, size: 27),
                        const SizedBox(height: 2),
                        FittedBox(child: Text(_items[i].$2, style: T.num(Colors.white, 11.5))),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
