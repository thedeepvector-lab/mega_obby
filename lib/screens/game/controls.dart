import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/session/game_session.dart';
import '../../theme/tokens.dart';

/// Multi-touch input layer: floating joystick on one side, jump button and
/// camera drag on the other. Uses raw pointers so all three work at once.
class TouchControls extends StatefulWidget {
  final GameSession session;
  final bool leftHanded;
  final double scale;
  final bool doubleJump;

  const TouchControls({super.key, required this.session, required this.leftHanded, required this.scale, required this.doubleJump});

  @override
  State<TouchControls> createState() => _TouchControlsState();
}

enum _Role { stick, jump, camera }

class _TouchControlsState extends State<TouchControls> {
  final Map<int, _Role> _roles = {};
  final Map<int, Offset> _last = {};
  Offset? _stickOrigin;
  Offset _stickPos = Offset.zero;
  bool _jumpDown = false;

  double get _stickRadius => 62 * widget.scale;
  double get _jumpRadius => 52 * widget.scale;

  Offset _jumpCenter(Size s) {
    final pad = 34 * widget.scale;
    final x = widget.leftHanded ? pad + _jumpRadius : s.width - pad - _jumpRadius;
    return Offset(x, s.height - pad - _jumpRadius - 4);
  }

  Offset _restStick(Size s) {
    final pad = 40 * widget.scale;
    final x = widget.leftHanded ? s.width - pad - _stickRadius : pad + _stickRadius;
    return Offset(x, s.height - pad - _stickRadius);
  }

  bool _inStickZone(Offset p, Size s) {
    final half = s.width * 0.45;
    return widget.leftHanded ? p.dx > s.width - half : p.dx < half;
  }

  void _down(PointerDownEvent e, Size s) {
    final p = e.localPosition;
    if ((p - _jumpCenter(s)).distance <= _jumpRadius * 1.25 && !_roles.containsValue(_Role.jump)) {
      _roles[e.pointer] = _Role.jump;
      setState(() => _jumpDown = true);
      widget.session.pressJump();
      return;
    }
    if (_inStickZone(p, s) && !_roles.containsValue(_Role.stick) && p.dy > s.height * 0.22) {
      _roles[e.pointer] = _Role.stick;
      setState(() {
        _stickOrigin = p;
        _stickPos = p;
      });
      _updateStick();
      return;
    }
    _roles[e.pointer] = _Role.camera;
    _last[e.pointer] = p;
  }

  void _move(PointerMoveEvent e) {
    final role = _roles[e.pointer];
    if (role == _Role.stick) {
      setState(() => _stickPos = e.localPosition);
      _updateStick();
    } else if (role == _Role.camera) {
      final prev = _last[e.pointer] ?? e.localPosition;
      final d = e.localPosition - prev;
      _last[e.pointer] = e.localPosition;
      widget.session.dragCamera(d.dx, d.dy);
    }
  }

  void _up(int pointer) {
    final role = _roles.remove(pointer);
    _last.remove(pointer);
    if (role == _Role.stick) {
      setState(() => _stickOrigin = null);
      widget.session.joyX = 0;
      widget.session.joyY = 0;
    } else if (role == _Role.jump) {
      setState(() => _jumpDown = false);
      widget.session.releaseJump();
    }
  }

  void _updateStick() {
    final o = _stickOrigin;
    if (o == null) return;
    var d = _stickPos - o;
    final r = _stickRadius;
    if (d.distance > r) {
      // Let the origin follow the thumb so the stick never "sticks" at the rim.
      final excess = d - Offset.fromDirection(d.direction, r);
      _stickOrigin = o + excess;
      d = _stickPos - _stickOrigin!;
    }
    var x = d.dx / r, y = d.dy / r;
    final m = math.sqrt(x * x + y * y);
    // Small dead zone, then rescale so walking speeds stay reachable.
    if (m < 0.12) {
      x = 0;
      y = 0;
    } else {
      final k = math.min(1.0, (m - 0.12) / 0.78) / m;
      x *= k;
      y *= k;
    }
    widget.session.joyX = x;
    widget.session.joyY = y;
  }

  @override
  void didUpdateWidget(covariant TouchControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.session.inputEnabled && _roles.isNotEmpty) {
      _roles.clear();
      _last.clear();
      _stickOrigin = null;
      _jumpDown = false;
      widget.session.joyX = 0;
      widget.session.joyY = 0;
      widget.session.releaseJump();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final jc = _jumpCenter(size);
      final origin = _stickOrigin ?? _restStick(size);
      final knob = _stickOrigin == null ? origin : origin + _clampLen(_stickPos - origin, _stickRadius);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _down(e, size),
        onPointerMove: _move,
        onPointerUp: (e) => _up(e.pointer),
        onPointerCancel: (e) => _up(e.pointer),
        child: Stack(children: [
          // Joystick
          Positioned(
            left: origin.dx - _stickRadius,
            top: origin.dy - _stickRadius,
            width: _stickRadius * 2,
            height: _stickRadius * 2,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(_stickOrigin == null ? 0.14 : 0.22),
                  border: Border.all(color: Colors.white.withOpacity(0.55), width: 3),
                ),
              ),
            ),
          ),
          Positioned(
            left: knob.dx - _stickRadius * 0.48,
            top: knob.dy - _stickRadius * 0.48,
            width: _stickRadius * 0.96,
            height: _stickRadius * 0.96,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.92),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 3))],
                ),
              ),
            ),
          ),
          // Jump button
          Positioned(
            left: jc.dx - _jumpRadius,
            top: jc.dy - _jumpRadius,
            width: _jumpRadius * 2,
            height: _jumpRadius * 2,
            child: IgnorePointer(
              child: AnimatedScale(
                scale: _jumpDown ? 0.9 : 1,
                duration: const Duration(milliseconds: 70),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _jumpDown ? T.greenEdge : T.green,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4))],
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.keyboard_double_arrow_up_rounded, color: Colors.white, size: 30 * widget.scale),
                    Text('JUMP', style: T.num(Colors.white, 15 * widget.scale)),
                  ]),
                ),
              ),
            ),
          ),
          if (widget.doubleJump)
            Positioned(
              left: jc.dx - 50 * widget.scale,
              top: jc.dy - _jumpRadius - 28 * widget.scale,
              width: 100 * widget.scale,
              child: IgnorePointer(
                child: Text('×2 in air', textAlign: TextAlign.center, style: T.label(Colors.white).copyWith(shadows: T.textOutline)),
              ),
            ),
        ]),
      );
    });
  }

  Offset _clampLen(Offset d, double r) => d.distance <= r ? d : Offset.fromDirection(d.direction, r);
}
