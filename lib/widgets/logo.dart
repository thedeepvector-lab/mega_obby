import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// "MEGA OBBY / CHALLENGE" logo built from tilted letter blocks.
/// [t] (0..1) drives the drop-in animation.
class GameLogo extends StatelessWidget {
  final double t;
  final double size;
  const GameLogo({super.key, this.t = 1, this.size = 1});

  static const _colors = [T.red, T.orange, T.yellow, T.green, T.sky, T.purple, T.pink, T.teal];

  Widget _word(String w, int offset) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < w.length; i++) _letter(w[i], offset + i),
    ]);
  }

  Widget _letter(String ch, int i) {
    final start = i * 0.07;
    final local = ((t - start) / 0.45).clamp(0.0, 1.0).toDouble();
    final k = Curves.elasticOut.transform(local);
    final c = _colors[i % _colors.length];
    final tilt = (i.isEven ? -1 : 1) * 0.06;
    final s = 54.0 * size;
    return Transform.translate(
      offset: Offset(0, (1 - k) * -120 * size),
      child: Opacity(
        opacity: local > 0 ? 1 : 0,
        child: Transform.rotate(
          angle: tilt,
          child: Container(
            width: s,
            height: s * 1.08,
            margin: EdgeInsets.symmetric(horizontal: 2.5 * size),
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(s * 0.2),
              border: Border.all(color: Colors.white, width: 3.5 * size),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.28), offset: Offset(0, 6 * size))],
            ),
            alignment: Alignment.center,
            child: Text(ch, style: T.num(Colors.white, s * 0.72).copyWith(shadows: T.textOutline, height: 1.1)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ribbon = ((t - 0.55) / 0.35).clamp(0.0, 1.0).toDouble();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _word('MEGA', 0),
      SizedBox(height: 8 * size),
      _word('OBBY', 4),
      SizedBox(height: 14 * size),
      Transform.scale(
        scale: Curves.easeOutBack.transform(ribbon),
        child: Transform.rotate(
          angle: -0.03,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 22 * size, vertical: 6 * size),
            decoration: BoxDecoration(
              color: T.navy,
              borderRadius: BorderRadius.circular(14 * size),
              border: Border.all(color: T.yellow, width: 3 * size),
            ),
            child: Text('CHALLENGE', style: T.num(T.yellow, 26 * size).copyWith(letterSpacing: 3 * size)),
          ),
        ),
      ),
      SizedBox(height: 6 * size),
    ]);
  }
}
