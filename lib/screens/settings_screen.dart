import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/player_data.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'splash_screen.dart' show appVersion;

/// Audio, controls, graphics, accessibility and data settings (PRD §8).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    void upd(void Function(GameSettings s) fn) => app.updateSettings(fn);
    return Scaffold(
      backgroundColor: T.cardAlt,
      appBar: AppBar(
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        title: Text('SETTINGS', style: T.h2(Colors.white)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 40), children: [
        _Section('AUDIO', Icons.volume_up_rounded, [
          _Slider('Music volume', s.musicVolume, (v) => upd((x) => x.musicVolume = v)),
          _Slider('Sound effects', s.sfxVolume, (v) => upd((x) => x.sfxVolume = v)),
          _Switch('Vibration', 'Haptic feedback for jumps, checkpoints and hits', s.vibration, (v) => upd((x) => x.vibration = v)),
        ]),
        _Section('CONTROLS', Icons.gamepad_rounded, [
          _Slider('Camera sensitivity', (s.cameraSensitivity - 0.4) / 2.1, (v) => upd((x) => x.cameraSensitivity = 0.4 + v * 2.1),
              valueLabel: '${s.cameraSensitivity.toStringAsFixed(1)}×'),
          _Slider('Control size', (s.controlScale - 0.75) / 0.65, (v) => upd((x) => x.controlScale = 0.75 + v * 0.65),
              valueLabel: '${(s.controlScale * 100).round()}%'),
          _Switch('Auto camera', 'Gently turns the camera to follow your run', s.autoCamera, (v) => upd((x) => x.autoCamera = v)),
          _Switch('Left-handed layout', 'Jump on the left, joystick on the right', s.leftHanded, (v) => upd((x) => x.leftHanded = v)),
        ]),
        _Section('GRAPHICS', Icons.auto_awesome_rounded, [
          _Switch('High quality', 'Outlines, glow edges, more particles, longer view distance', s.highGraphics, (v) => upd((x) => x.highGraphics = v)),
          _Switch('Smooth 60 FPS', 'Turn off to save battery (renders at 30 FPS)', s.smooth60, (v) => upd((x) => x.smooth60 = v)),
        ]),
        _Section('ACCESSIBILITY', Icons.accessibility_new_rounded, [
          _Switch('Hazard patterns', 'Stripes and symbols on hazards so they never rely on colour alone', s.hazardPatterns, (v) => upd((x) => x.hazardPatterns = v)),
          _Switch('Reduce motion', 'Turns off camera shake', s.reduceMotion, (v) => upd((x) => x.reduceMotion = v)),
          _Switch('Show hints', 'Tutorial tips inside levels', s.showHints, (v) => upd((x) => x.showHints = v)),
        ]),
        _Section('DATA & PRIVACY', Icons.lock_rounded, [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Mega Obby works fully offline. Progress, purchases of cosmetics and settings are stored only on this device. '
              'No account, location or personal data is collected.',
              style: T.bodyStyle(T.ink2, 13.5),
            ),
          ),
          const SizedBox(height: 6),
          ArcadeButton(
            label: 'RESET PROGRESS',
            icon: Icons.delete_forever_rounded,
            color: T.red,
            edge: T.redEdge,
            height: 46,
            fontSize: 17,
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
                  title: Text('Reset everything?', style: T.h2()),
                  content: Text('This deletes your levels, coins, cosmetics and achievements on this device. It cannot be undone.',
                      style: T.bodyStyle()),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: T.red),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await app.resetProgress();
                if (context.mounted) showToast(context, 'Progress reset. Fresh start!', icon: Icons.restart_alt_rounded);
              }
            },
          ),
        ]),
        _Section('ABOUT', Icons.info_rounded, [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Mega Obby Challenge', style: T.bodyStyle(T.ink, 15, FontWeight.w700)),
            subtitle: Text('Version $appVersion · Fonts: Lilita One & Fredoka (SIL OFL) · Music & sounds: original, generated in-house',
                style: T.bodyStyle(T.ink2, 12.5)),
          ),
          TextButton(
            onPressed: () => showLicensePage(context: context, applicationName: 'Mega Obby Challenge', applicationVersion: appVersion),
            child: const Text('Open-source licences'),
          ),
        ]),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  const _Section(this.title, this.icon, this.children);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: T.sky, size: 22),
              const SizedBox(width: 8),
              Text(title, style: T.h3()),
            ]),
            const SizedBox(height: 4),
            ...children,
          ]),
        ),
      );
}

class _Slider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? valueLabel;
  const _Slider(this.label, this.value, this.onChanged, {this.valueLabel});
  @override
  Widget build(BuildContext context) {
    final v = value < 0 ? 0.0 : (value > 1 ? 1.0 : value);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: T.bodyStyle(T.ink, 15, FontWeight.w600))),
          Text(valueLabel ?? '${(v * 100).round()}%', style: T.num(T.ink2, 14)),
        ]),
        Slider(value: v, onChanged: onChanged),
      ]),
    );
  }
}

class _Switch extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Switch(this.label, this.subtitle, this.value, this.onChanged);
  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: T.bodyStyle(T.ink, 15, FontWeight.w600)),
        subtitle: Text(subtitle, style: T.bodyStyle(T.ink2, 12.5)),
        value: value,
        onChanged: onChanged,
      );
}
