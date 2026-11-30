/// Movement and jump tuning. Mirrors tool/levels/physics.py — the level
/// validator proves every jump against these exact numbers, so change both
/// together (test/physics_test.dart checks they agree with index.json).
class PhysicsConfig {
  static const double dt = 1.0 / 120.0;
  static const double gravity = 30.0;
  static const double jumpVelocity = 11.0;
  static const double doubleJumpVelocity = 10.0;
  static const double runSpeed = 7.5;
  static const double boostMultiplier = 1.75;
  static const double boostDuration = 1.6;
  static const double bounceVelocity = 17.0;
  static const double lowGravityMultiplier = 0.45;
  static const double terminalVelocity = -40.0;

  static const double groundAccel = 60.0;
  static const double groundDecel = 55.0;
  static const double airAccel = 26.0;
  static const double iceAccel = 9.0;
  static const double iceDecel = 2.2;

  /// Grace period after walking off a ledge during which a jump still works.
  static const double coyoteTime = 0.11;

  /// A jump pressed this long before landing fires on touchdown.
  static const double jumpBuffer = 0.13;

  static const double halfWidth = 0.35;
  static const double height = 1.8;

  /// Max step the controller climbs automatically (small ledges, pad lips).
  static const double stepUp = 0.3;

  static const double knockbackSpeed = 9.0;
}
