import 'dart:math' as math;

import '../math/vec.dart';

/// Equipped cosmetics as far as the 3D model is concerned.
class AvatarLook {
  final String skin;
  final String hat;
  final String face;
  final String trail;
  final String emote;
  final int bodyColor;

  const AvatarLook({
    this.skin = 'skin_classic',
    this.hat = 'hat_none',
    this.face = 'face_smile',
    this.trail = 'trail_none',
    this.emote = 'emote_cheer',
    this.bodyColor = 0xFF2E8BFF,
  });

  AvatarLook copyWith({String? skin, String? hat, String? face, String? trail, String? emote, int? bodyColor}) => AvatarLook(
        skin: skin ?? this.skin,
        hat: hat ?? this.hat,
        face: face ?? this.face,
        trail: trail ?? this.trail,
        emote: emote ?? this.emote,
        bodyColor: bodyColor ?? this.bodyColor,
      );
}

/// One renderable box of the character, already in world space.
class AvatarPart {
  final Vec3 c;
  final double hx, hy, hz;
  final Mat3 rot;
  final int color;
  final int? top;
  AvatarPart(this.c, this.hx, this.hy, this.hz, this.rot, this.color, [this.top]);
}

enum AvatarPose { idle, run, jump, fall, celebrate, fail, emote }

/// Limb angles for one frame.
class _Pose {
  double legL = 0, legR = 0;
  double armL = 0, armR = 0; // swing (rotX)
  double raiseL = 0, raiseR = 0; // sideways raise (rotZ)
  double bob = 0;
  double spin = 0;
  double flip = 0;
  double lean = 0;
  double squash = 0;
}

_Pose _pose(AvatarPose pose, double t, double speed, String emote, double squash) {
  final p = _Pose();
  p.squash = squash;
  switch (pose) {
    case AvatarPose.idle:
      p.bob = math.sin(t * 2.4) * 0.025;
      p.armL = math.sin(t * 2.4) * 0.06;
      p.armR = -p.armL;
    case AvatarPose.run:
      final f = 9.0 + speed * 0.9;
      final s = math.sin(t * f);
      final amp = math.min(1.0, speed / 6.0) * 0.95;
      p.legL = s * amp;
      p.legR = -s * amp;
      p.armL = -s * amp * 0.9;
      p.armR = s * amp * 0.9;
      p.bob = (math.cos(t * f * 2) * 0.5 + 0.5) * 0.06;
      p.lean = 0.12 * math.min(1.0, speed / 7.5);
    case AvatarPose.jump:
      p.legL = -0.5;
      p.legR = 0.35;
      p.armL = -2.6;
      p.armR = -2.6;
      p.raiseL = 0.25;
      p.raiseR = 0.25;
    case AvatarPose.fall:
      p.legL = 0.25;
      p.legR = -0.25;
      p.raiseL = 1.25 + math.sin(t * 18) * 0.15;
      p.raiseR = 1.25 + math.cos(t * 18) * 0.15;
    case AvatarPose.fail:
      p.raiseL = 2.2;
      p.raiseR = 2.2;
      p.spin = t * 14;
      p.legL = 0.6;
      p.legR = -0.6;
    case AvatarPose.celebrate:
    case AvatarPose.emote:
      _emotePose(p, pose == AvatarPose.celebrate ? 'emote_cheer' : emote, t);
  }
  return p;
}

void _emotePose(_Pose p, String emote, double t) {
  switch (emote) {
    case 'emote_dance':
      p.bob = (math.sin(t * 8) * 0.5 + 0.5) * 0.12;
      p.spin = math.sin(t * 4) * 0.5;
      p.raiseL = 1.4 + math.sin(t * 8) * 0.6;
      p.raiseR = 1.4 - math.sin(t * 8) * 0.6;
      p.legL = math.sin(t * 8) * 0.35;
      p.legR = -p.legL;
    case 'emote_flip':
      final k = (t % 1.6) / 1.6;
      p.flip = k < 0.6 ? -2 * math.pi * (k / 0.6) : 0;
      p.bob = k < 0.6 ? math.sin(k / 0.6 * math.pi) * 1.2 : 0;
      p.armL = -2.8;
      p.armR = -2.8;
      p.legL = k < 0.6 ? -0.9 : 0;
      p.legR = p.legL;
    case 'emote_wave':
      p.raiseR = 2.5;
      p.armR = math.sin(t * 9) * 0.5;
      p.bob = math.sin(t * 3) * 0.02;
    case 'emote_spin':
      p.spin = t * 9;
      p.raiseL = 1.5;
      p.raiseR = 1.5;
      p.bob = 0.08 + math.sin(t * 9) * 0.05;
    default: // cheer
      final k = math.sin(t * 7);
      p.bob = (k * 0.5 + 0.5) * 0.35;
      p.armL = -2.9 + k * 0.2;
      p.armR = -2.9 - k * 0.2;
      p.raiseL = 0.35;
      p.raiseR = 0.35;
      p.legL = -k * 0.2;
      p.legR = k * 0.2;
  }
}

class _Skin {
  final int head, torso, arms, legs, hands;
  final int? shoes;
  const _Skin(this.head, this.torso, this.arms, this.legs, this.hands, [this.shoes]);
}

const _skinTone = 0xFFFFCF9E;

_Skin _skinFor(AvatarLook l) => switch (l.skin) {
      'skin_robot' => const _Skin(0xFFB8C4D6, 0xFF8FA3BF, 0xFF6F86A6, 0xFF56688A, 0xFFB8C4D6, 0xFF3A4660),
      'skin_astronaut' => const _Skin(0xFFF4F6FA, 0xFFF4F6FA, 0xFFE4E8EF, 0xFFE4E8EF, 0xFFFF8A3D, 0xFF8792A3),
      'skin_ninja' => const _Skin(0xFF1E1F26, 0xFF23242C, 0xFF1E1F26, 0xFF1A1B21, 0xFF1E1F26, 0xFF111216),
      'skin_dino' => const _Skin(0xFF59C96B, 0xFF59C96B, 0xFF4DB85E, 0xFF3BA552, 0xFF4DB85E, 0xFF2E8A43),
      'skin_explorer' => const _Skin(_skinTone, 0xFFC9A66B, _skinTone, 0xFF6B4F2A, _skinTone, 0xFF4A3520),
      'skin_knight' => const _Skin(0xFFC5CCD6, 0xFFAEB7C2, 0xFF9AA4B1, 0xFF8892A0, 0xFF9AA4B1, 0xFF5C6573),
      _ => _Skin(_skinTone, l.bodyColor, _skinTone, 0xFF2F3A56, _skinTone, 0xFF1F2638),
    };

/// Builds the blocky avatar for one frame.
///
/// [feet] is the world position of the feet centre, [facing] the yaw.
List<AvatarPart> buildAvatar({
  required AvatarLook look,
  required Vec3 feet,
  required double facing,
  required AvatarPose pose,
  required double time,
  double speed = 0,
  double squash = 0,
  double scale = 1,
}) {
  final p = _pose(pose, time, speed, look.emote, squash);
  final sk = _skinFor(look);
  final out = <AvatarPart>[];
  final sq = 1 - p.squash * 0.18;
  final bodyRot = Mat3.rotY(facing + p.spin) * Mat3.rotX(p.flip + p.lean);
  final pivotY = 0.95 * scale;
  final base = Vec3(feet.x, feet.y + p.bob * scale, feet.z);

  // Local (character-space) → world, rotating around the body pivot.
  Vec3 w(double x, double y, double z) {
    final r = bodyRot.apply(x * scale, (y * sq) * scale - pivotY, z * scale);
    return Vec3(base.x + r.x, base.y + r.y + pivotY, base.z + r.z);
  }

  void part(double x, double y, double z, double hx, double hy, double hz, int color, [Mat3? local, int? top]) {
    out.add(AvatarPart(w(x, y, z), hx * scale, hy * scale * sq, hz * scale, local == null ? bodyRot : bodyRot * local, color, top));
  }

  // Limb rotating about a pivot: centre = pivot + R * offset.
  void limb(double px, double py, double pz, double ox, double oy, double oz, double hx, double hy, double hz, Mat3 r, int color) {
    final o = r.apply(ox, oy, oz);
    part(px + o.x, py + o.y, pz + o.z, hx, hy, hz, color, r);
  }

  // Legs
  final shoe = sk.shoes ?? sk.legs;
  for (final side in const [-1.0, 1.0]) {
    final swing = side < 0 ? p.legL : p.legR;
    final r = Mat3.rotX(swing);
    limb(side * 0.17, 0.78, 0, 0, -0.33, 0, 0.16, 0.33, 0.18, r, sk.legs);
    limb(side * 0.17, 0.78, 0, 0, -0.72, 0.03, 0.165, 0.065, 0.21, r, shoe);
  }
  // Torso
  part(0, 1.1, 0, 0.36, 0.32, 0.2, sk.torso);
  // Arms
  for (final side in const [-1.0, 1.0]) {
    final swing = side < 0 ? p.armL : p.armR;
    final raise = side < 0 ? p.raiseL : p.raiseR;
    final r = Mat3.rotZ(-side * raise) * Mat3.rotX(swing);
    limb(side * 0.5, 1.38, 0, 0, -0.26, 0, 0.14, 0.26, 0.16, r, sk.arms);
    limb(side * 0.5, 1.38, 0, 0, -0.58, 0, 0.13, 0.07, 0.14, r, sk.hands);
  }
  // Head
  const headY = 1.67;
  final bigHead = look.skin == 'skin_astronaut';
  final hh = bigHead ? 0.3 : 0.25;
  part(0, headY, 0, hh, hh, hh, sk.head);

  _skinExtras(look, part, sk, headY, hh);
  _face(look, part, headY, hh);
  _hat(look, part, headY, hh);
  return out;
}

typedef _PartFn = void Function(double x, double y, double z, double hx, double hy, double hz, int color, [Mat3? local, int? top]);

void _skinExtras(AvatarLook l, _PartFn part, _Skin sk, double headY, double hh) {
  switch (l.skin) {
    case 'skin_robot':
      part(0, headY + hh + 0.12, 0, 0.025, 0.12, 0.025, 0xFF3A4660);
      part(0, headY + hh + 0.27, 0, 0.06, 0.06, 0.06, 0xFFFF4757);
      part(0, 1.12, 0.205, 0.16, 0.1, 0.01, 0xFF22F0FF);
      part(-0.26, headY, 0, 0.03, 0.08, 0.08, 0xFF3A4660);
      part(0.26, headY, 0, 0.03, 0.08, 0.08, 0xFF3A4660);
    case 'skin_astronaut':
      part(0, 1.12, -0.3, 0.26, 0.28, 0.1, 0xFFD9DEE7);
      part(0, 1.25, 0.205, 0.12, 0.05, 0.01, 0xFFFF8A3D);
      part(-0.37, 1.1, 0, 0.012, 0.3, 0.2, 0xFFFF8A3D);
      part(0.37, 1.1, 0, 0.012, 0.3, 0.2, 0xFFFF8A3D);
    case 'skin_ninja':
      part(0, headY + 0.1, 0, hh + 0.012, 0.05, hh + 0.012, 0xFFE53935);
      part(0.06, headY + 0.08, -hh - 0.08, 0.04, 0.03, 0.08, 0xFFE53935);
      part(0, 0.86, 0, 0.37, 0.04, 0.21, 0xFFE53935);
    case 'skin_dino':
      part(0, headY - 0.06, hh + 0.12, 0.2, 0.13, 0.13, 0xFF59C96B);
      part(0, headY - 0.12, hh + 0.252, 0.16, 0.02, 0.01, 0xFFFFFFFF);
      for (var i = 0; i < 4; i++) {
        part(0, 1.9 - i * 0.26, -0.24 - (i == 0 ? 0.05 : 0), 0.04, 0.08, 0.06, 0xFFFF9F43);
      }
      part(0, 0.62, -0.42, 0.13, 0.12, 0.25, 0xFF4DB85E);
      part(0, 0.48, -0.72, 0.09, 0.08, 0.14, 0xFF4DB85E);
      part(0, 1.08, 0.205, 0.2, 0.22, 0.01, 0xFFC8F2A8);
    case 'skin_explorer':
      part(0, 1.1, -0.29, 0.24, 0.27, 0.09, 0xFF8B5E34);
      part(0, 0.86, 0, 0.37, 0.04, 0.21, 0xFF5A3D1E);
      part(-0.2, 1.36, 0.205, 0.04, 0.12, 0.01, 0xFF8B5E34);
      part(0.2, 1.36, 0.205, 0.04, 0.12, 0.01, 0xFF8B5E34);
    case 'skin_knight':
      part(0, headY + hh + 0.14, -0.03, 0.04, 0.14, 0.14, 0xFFE53935);
      part(0, 1.12, 0.205, 0.08, 0.22, 0.01, 0xFFE53935);
      part(-0.42, 1.42, 0, 0.12, 0.06, 0.18, 0xFFC5CCD6);
      part(0.42, 1.42, 0, 0.12, 0.06, 0.18, 0xFFC5CCD6);
    default:
      // Classic: a stripe across the shirt so the body colour reads in motion.
      part(0, 1.1, 0.205, 0.3, 0.05, 0.01, 0xFFFFFFFF);
  }
}

void _face(AvatarLook l, _PartFn part, double headY, double hh) {
  final fz = hh + 0.012;
  if (l.skin == 'skin_astronaut') {
    part(0, headY + 0.02, fz, 0.22, 0.15, 0.012, 0xFF1B2A41);
    part(-0.12, headY + 0.1, fz + 0.006, 0.05, 0.025, 0.006, 0xFF8FB8FF);
    return;
  }
  if (l.skin == 'skin_robot') {
    part(0, headY + 0.04, fz, 0.2, 0.07, 0.012, 0xFF1B2A41);
    part(-0.09, headY + 0.04, fz + 0.008, 0.045, 0.035, 0.008, 0xFF22F0FF);
    part(0.09, headY + 0.04, fz + 0.008, 0.045, 0.035, 0.008, 0xFF22F0FF);
    part(0, headY - 0.12, fz, 0.1, 0.02, 0.012, 0xFF3A4660);
    return;
  }
  if (l.skin == 'skin_knight') {
    part(0, headY + 0.04, fz, 0.2, 0.035, 0.012, 0xFF1B1E24);
    part(0, headY - 0.08, fz, 0.025, 0.08, 0.012, 0xFF1B1E24);
    return;
  }
  final eye = l.skin == 'skin_ninja' ? 0xFFFFFFFF : 0xFF1B1E24;
  if (l.skin == 'skin_ninja') {
    part(0, headY + 0.04, fz - 0.004, 0.22, 0.06, 0.008, _skinTone);
  }
  switch (l.face) {
    case 'face_cool':
      part(0, headY + 0.05, fz, 0.2, 0.05, 0.012, 0xFF111216);
      part(-0.09, headY + 0.03, fz, 0.08, 0.05, 0.012, 0xFF111216);
      part(0.09, headY + 0.03, fz, 0.08, 0.05, 0.012, 0xFF111216);
      if (l.skin != 'skin_ninja') part(0.04, headY - 0.12, fz, 0.08, 0.018, 0.012, 0xFF7A3B2E);
    case 'face_wink':
      part(-0.09, headY + 0.05, fz, 0.03, 0.045, 0.012, eye);
      part(0.09, headY + 0.04, fz, 0.05, 0.015, 0.012, eye);
      if (l.skin != 'skin_ninja') _smile(part, headY, fz);
    case 'face_determined':
      part(-0.09, headY + 0.04, fz, 0.03, 0.04, 0.012, eye);
      part(0.09, headY + 0.04, fz, 0.03, 0.04, 0.012, eye);
      part(-0.1, headY + 0.12, fz, 0.06, 0.015, 0.012, 0xFF3B2A20, Mat3.rotZ(-0.35));
      part(0.1, headY + 0.12, fz, 0.06, 0.015, 0.012, 0xFF3B2A20, Mat3.rotZ(0.35));
      if (l.skin != 'skin_ninja') part(0, headY - 0.12, fz, 0.08, 0.018, 0.012, 0xFF7A3B2E);
    default:
      part(-0.09, headY + 0.04, fz, 0.03, 0.045, 0.012, eye);
      part(0.09, headY + 0.04, fz, 0.03, 0.045, 0.012, eye);
      if (l.skin != 'skin_ninja') _smile(part, headY, fz);
  }
}

void _smile(_PartFn part, double headY, double fz) {
  part(0, headY - 0.13, fz, 0.07, 0.018, 0.012, 0xFF7A3B2E);
  part(-0.085, headY - 0.105, fz, 0.025, 0.02, 0.012, 0xFF7A3B2E);
  part(0.085, headY - 0.105, fz, 0.025, 0.02, 0.012, 0xFF7A3B2E);
}

void _hat(AvatarLook l, _PartFn part, double headY, double hh) {
  final top = headY + hh;
  switch (l.hat) {
    case 'hat_cap':
      part(0, top + 0.07, 0, hh + 0.02, 0.07, hh + 0.02, 0xFFE53935);
      part(0, top + 0.02, hh + 0.13, hh, 0.02, 0.13, 0xFFE53935);
      part(0, top + 0.15, 0, 0.04, 0.02, 0.04, 0xFFFFFFFF);
    case 'hat_crown':
      part(0, top + 0.06, 0, hh - 0.02, 0.06, hh - 0.02, 0xFFFFC233);
      for (final c in const [
        [-1.0, -1.0],
        [1.0, -1.0],
        [-1.0, 1.0],
        [1.0, 1.0]
      ]) {
        part(c[0] * (hh - 0.06), top + 0.17, c[1] * (hh - 0.06), 0.04, 0.06, 0.04, 0xFFFFC233);
      }
      part(0, top + 0.08, hh - 0.01, 0.04, 0.04, 0.012, 0xFFE53935);
    case 'hat_headphones':
      part(0, top + 0.05, 0, 0.04, 0.03, 0.04, 0xFF22223A);
      part(0, top + 0.03, 0, hh + 0.03, 0.03, 0.05, 0xFF22223A);
      part(-hh - 0.05, headY + 0.02, 0, 0.06, 0.12, 0.11, 0xFFFF2BD6);
      part(hh + 0.05, headY + 0.02, 0, 0.06, 0.12, 0.11, 0xFFFF2BD6);
    case 'hat_tophat':
      part(0, top + 0.02, 0, hh + 0.1, 0.02, hh + 0.1, 0xFF1B1E24);
      part(0, top + 0.22, 0, hh - 0.03, 0.2, hh - 0.03, 0xFF1B1E24);
      part(0, top + 0.08, 0, hh - 0.025, 0.035, hh - 0.025, 0xFFE53935);
    case 'hat_party':
      const cols = [0xFFFF7AB6, 0xFFFFD23F, 0xFF4FA3FF, 0xFF58D26B];
      for (var i = 0; i < 4; i++) {
        final s = hh * (0.8 - i * 0.18);
        part(0, top + 0.06 + i * 0.12, 0, s, 0.06, s, cols[i]);
      }
      part(0, top + 0.56, 0, 0.05, 0.05, 0.05, 0xFFFFFFFF);
    case 'hat_halo':
      for (var i = 0; i < 10; i++) {
        final a = i / 10 * 2 * math.pi;
        part(math.cos(a) * 0.24, top + 0.22, math.sin(a) * 0.24, 0.06, 0.02, 0.06, 0xFFFFE27A);
      }
    case 'hat_safari':
      part(0, top + 0.02, 0, hh + 0.14, 0.02, hh + 0.14, 0xFFD8C08A);
      part(0, top + 0.11, 0, hh - 0.02, 0.09, hh - 0.02, 0xFFD8C08A);
      part(0, top + 0.06, 0, hh - 0.01, 0.025, hh - 0.01, 0xFF6B4F2A);
    default:
      if (l.skin == 'skin_explorer') {
        part(0, top + 0.02, 0, hh + 0.14, 0.02, hh + 0.14, 0xFFD8C08A);
        part(0, top + 0.11, 0, hh - 0.02, 0.09, hh - 0.02, 0xFFD8C08A);
      }
  }
}
