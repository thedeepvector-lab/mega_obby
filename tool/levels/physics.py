"""Reference copy of the in-game jump physics (lib/game/engine/physics_config.dart).

The validator simulates jumps with the same integrator the game uses
(fixed 120 Hz semi-implicit Euler) to prove every required jump is possible,
with a per-world safety margin so levels are fair rather than pixel-perfect.
Keep these constants in sync with PhysicsConfig in Dart (a Dart unit test
reads the same numbers from assets/levels/physics.json).
"""

DT = 1.0 / 120.0
GRAVITY = 30.0
JUMP_V = 11.0
DOUBLE_JUMP_V = 10.0
RUN = 7.5
BOOST_MUL = 1.75
BOUNCE_V = 17.0
LOWG_MUL = 0.45
HALF = 0.35          # player half-width
LAND_MARGIN = 0.5    # how far the player's centre can hang past edges overall

# Fraction of the theoretical max distance a level may demand, per world.
SAFETY = {1: 0.62, 2: 0.72, 3: 0.80}


def as_json():
    return {
        'gravity': GRAVITY, 'jumpVelocity': JUMP_V, 'doubleJumpVelocity': DOUBLE_JUMP_V,
        'runSpeed': RUN, 'boostMultiplier': BOOST_MUL, 'bounceVelocity': BOUNCE_V,
        'lowGravityMultiplier': LOWG_MUL, 'halfWidth': HALF, 'safety': {str(k): v for k, v in SAFETY.items()},
    }


def _sim(dy, v0, g, speed, second=None):
    """Max horizontal distance at which a jump lands on a surface `dy` higher."""
    y, vy, x, t = 0.0, v0, 0.0, 0.0
    best = None
    used2 = second is None
    while t < 4.0:
        if not used2 and t >= second:
            vy = DOUBLE_JUMP_V
            used2 = True
        vy -= g * DT
        vy = max(vy, -40.0)
        ny = y + vy * DT
        nx = x + speed * DT
        if vy < 0 and y >= dy > ny:
            best = nx
            break
        y, x, t = ny, nx, t + DT
    return best


def reach(dy, mode='normal'):
    g = GRAVITY * (LOWG_MUL if mode == 'lowg' else 1.0)
    v0 = BOUNCE_V if mode == 'bounce' else JUMP_V
    speed = RUN * (BOOST_MUL if mode == 'boost' else 1.0)
    if mode == 'dj':
        best = None
        for k in range(1, 90):
            r = _sim(dy, v0, g, speed, second=k * DT)
            if r is not None and (best is None or r > best):
                best = r
        r = best
    else:
        r = _sim(dy, v0, g, speed)
    if r is None:
        return None
    return r + LAND_MARGIN


def apex(mode='normal'):
    g = GRAVITY * (LOWG_MUL if mode == 'lowg' else 1.0)
    v0 = BOUNCE_V if mode == 'bounce' else JUMP_V
    h = v0 * v0 / (2 * g)
    if mode == 'dj':
        h += DOUBLE_JUMP_V ** 2 / (2 * g)
    return h


if __name__ == '__main__':
    for mode in ('normal', 'dj', 'boost', 'bounce', 'lowg'):
        print(mode, 'apex %.2f' % apex(mode), ' '.join('dy%+.1f:%.2f' % (d, reach(d, mode) or -1) for d in (-2, 0, 1, 1.5, 2.5, 4)))
