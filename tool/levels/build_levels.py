#!/usr/bin/env python3
"""Builds the 30 handcrafted levels of Mega Obby Challenge into JSON assets and
validates them.

    python3 tool/levels/build_levels.py            # write assets/levels/*.json
    python3 tool/levels/build_levels.py --check    # CI: validate + ensure assets are up to date

Validation (fails the build):
  * every required jump is possible with the real physics and a per-world margin
  * no step is higher than the jump apex allows
  * no platform intersects another, and every walkable surface has head room
  * spawn, finish, hidden gem, enough coins and checkpoints exist
  * medal thresholds are ordered (gold < silver < expected)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import physics  # noqa: E402
from builder import Builder  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'levels')

LEVELS = []


def level(fn):
    LEVELS.append(fn)
    return fn


# =============================================================== WORLD 1 · SKY
@level
def w1_1():
    b = Builder(1, 1, 'First Steps', 'sky', difficulty=1)
    b.start(10, 8, hint='Push the joystick to run. Drag the right side of the screen to look around.')
    b.plat(6, 6, 0.0)
    b.hint('Tap JUMP to hop across the gap!')
    b.plat(6, 5, 1.4)
    b.plat(5, 5, 1.8)
    b.plat(5, 4, 2.0)
    b.hint('Jump up the steps.')
    b.stairs(3, 0.6, 2.6, 0.8, 4.0)
    b.hint('Touch the flag to save a checkpoint. Fall, and you will respawn there.')
    b.plat(7, 6, 1.6)
    b.checkpoint()
    b.corner('L', 5, 1.8)
    b.stones(4, 2.8, 1.8)
    b.plat(7, 5, 2.0)
    b.gem_detour('R', 2.0, 0.8)
    b.corner('R', 5, 2.0)
    b.plat(5, 4, 2.2, 0.5)
    b.plat(5, 4, 2.2, -0.5)
    b.stairs(2, 0.7, 2.6, 1.0, 4.0)
    b.plat(6, 5, 2.4)
    b.finish(gap=2.0)
    b.scenery(36)
    return b.build()


@level
def w1_2():
    b = Builder(1, 2, 'Hop Hop Hooray', 'sky', difficulty=1)
    b.start(8, 7)
    b.stones(4, 2.6, 2.0)
    b.plat(6, 5, 2.2)
    b.stones(4, 2.4, 1.8, zig=1.5)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.corner('R', 5, 2.0)
    b.stairs(4, 0.7, 2.4, 1.2, 3.0)
    b.plat(7, 5, 2.0)
    b.gem_detour('L', 2.2, 1.0)
    b.stones(3, 2.6, 2.4, dy=-0.4)
    b.corner('L', 5, 2.2)
    b.stones(5, 2.4, 2.0, zig=1.2)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.beam(8, 1.6, 1.4)
    b.plat(4, 4, 1.4)
    b.stairs(3, 0.8, 2.4, 1.2)
    b.finish(gap=2.2)
    b.scenery(36)
    return b.build()


@level
def w1_3():
    b = Builder(1, 3, 'All Aboard', 'sky', difficulty=1)
    b.start(8, 7)
    b.stones(3, 3.0, 2.0)
    b.plat(6, 5, 2.0)
    b.hint('Moving platforms carry you. Wait for one to come close, then jump on.')
    b.mover(3.5, 3.5, 2.0, 5.0, 2.0, period=4.0)
    b.checkpoint()
    b.corner('L', 5, 2.0)
    b.stones(4, 2.6, 2.0, zig=1.0)
    b.plat(6, 5, 2.0)
    b.mover(3.5, 3.5, 1.8, 6.0, 1.8, period=4.5, phase=1.2)
    b.gem_detour('R', 2.2, 1.0)
    b.checkpoint()
    b.stairs(3, 0.8, 2.4, 1.0)
    b.corner('R', 5, 2.0)
    b.lateral_mover(3.5, 3.5, 2.0, 3.0, 4.0)
    b.plat(5, 5, 2.0)
    b.stones(3, 2.6, 2.2)
    b.finish(gap=2.0)
    b.scenery(36)
    return b.build()


@level
def w1_4():
    b = Builder(1, 4, 'Cloud Steps', 'sky', difficulty=2)
    b.start(8, 7)
    b.stairs(5, 0.8, 2.4, 1.2, 3.5)
    b.plat(6, 5, 2.0, -1.0)
    b.stones(4, 2.4, 2.2, zig=1.4)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.corner('L', 5, 2.0, 0.6)
    b.lateral_mover(3.2, 3.2, 2.2, 3.5, 3.6)
    b.lateral_mover(3.2, 3.2, 2.2, 3.5, 3.6, phase=1.8)
    b.plat(6, 5, 2.2)
    b.gem_detour('L', 2.4, 1.2)
    b.stairs(4, 0.9, 2.4, 1.4, 3.0)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.corner('R', 5, 2.2)
    b.stones(4, 2.2, 2.4, dy=-0.5)
    b.beam(7, 1.4, 1.5)
    b.plat(4, 4, 1.5)
    b.finish(gap=2.4)
    b.scenery(38)
    return b.build()


@level
def w1_5():
    b = Builder(1, 5, 'Bridge Builder', 'sky', difficulty=2)
    b.start(8, 7)
    b.hint('Narrow bridges! Line up before you cross.')
    b.beam(10, 1.4, 1.2)
    b.plat(5, 5, 1.2)
    b.zigzag_beams(3, 4.0, 1.2, 1.4, 1.0)
    b.plat(6, 6, 1.8)
    b.checkpoint()
    b.hint('Ride the lift to the top.')
    b.elevator(4.0, 3.5, 1.8, 5.0)
    b.corner('L', 5, 2.0)
    b.beam(9, 1.2, 1.4)
    b.plat(5, 5, 1.4)
    b.gem_detour('R', 2.4, 1.0)
    b.checkpoint()
    b.stones(4, 2.4, 2.2, zig=1.2)
    b.corner('R', 5, 2.0)
    b.mover(3.0, 3.0, 2.0, 5.0, 2.0, period=4.0)
    b.beam(8, 1.2, 1.4)
    b.finish(gap=1.8)
    b.scenery(38)
    return b.build()


@level
def w1_6():
    b = Builder(1, 6, 'Sky Loop', 'sky', difficulty=2)
    b.start(8, 7)
    b.stones(3, 2.6, 2.2)
    b.corner('L', 5, 2.2, 0.5)
    b.stones(3, 2.6, 2.2, zig=1.3)
    b.corner('L', 5, 2.2, 0.5)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.2, 5.5, 2.2, period=4.2)
    b.corner('R', 5, 2.4, 0.8)
    b.stairs(4, 0.8, 2.4, 1.4, 3.0)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.gem_detour('L', 2.6, 1.2)
    b.lateral_mover(3.0, 3.0, 2.4, 3.8, 3.4)
    b.plat(4, 4, 2.4)
    b.corner('R', 5, 2.4, -0.6)
    b.stones(5, 2.4, 2.4, zig=1.0)
    b.finish(gap=2.4)
    b.scenery(40)
    return b.build()


@level
def w1_7():
    b = Builder(1, 7, 'Bouncy Castle', 'sky', difficulty=2)
    b.start(8, 7)
    b.stones(3, 2.6, 2.2)
    b.plat(6, 5, 2.2)
    b.hint('Green pads launch you sky-high. Run onto one and steer forward!')
    b.bounce(3.4, 2.0, 5.0)
    b.checkpoint()
    b.stones(3, 2.4, 2.4, zig=1.2)
    b.plat(6, 5, 2.2)
    b.bounce(3.6, 2.2, 5.0)
    b.corner('L', 5, 2.2)
    b.gem_detour('R', 2.4, 1.4)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.2, 5.0, 2.2, period=3.8)
    b.stairs(3, 1.0, 2.4, 1.4)
    b.plat(6, 5, 2.0)
    b.bounce(3.6, 2.4, 6.0)
    b.finish(gap=2.4)
    b.scenery(40)
    return b.build()


@level
def w1_8():
    b = Builder(1, 8, 'Island Hopper', 'sky', difficulty=3)
    b.start(8, 7)
    b.stones(5, 2.4, 2.6, zig=1.4)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.lateral_mover(3.0, 3.0, 2.4, 4.0, 3.2)
    b.lateral_mover(3.0, 3.0, 2.4, 4.0, 3.2, phase=1.6)
    b.plat(5, 5, 2.4)
    b.corner('R', 5, 2.4, 0.8)
    b.stones(4, 2.2, 2.6, dy=0.5)
    b.plat(6, 6, 2.4)
    b.checkpoint()
    b.gem_detour('L', 2.8, 1.4)
    b.beam(10, 1.1, 1.6)
    b.mover(3.0, 3.0, 2.4, 6.0, 2.4, period=4.0)
    b.corner('L', 5, 2.4, -0.8)
    b.stones(5, 2.2, 2.6, zig=1.5)
    b.finish(gap=2.6)
    b.scenery(42)
    return b.build()


@level
def w1_9():
    b = Builder(1, 9, 'Twisty Trail', 'sky', difficulty=3)
    b.start(8, 7)
    b.zigzag_beams(4, 4.0, 1.1, 1.5, 1.2)
    b.stairs(4, 0.9, 2.2, 1.6, 3.0)
    b.plat(6, 5, 2.2)
    b.checkpoint()
    b.corner('L', 4, 2.6)
    b.corner('R', 4, 2.6, 0.6)
    b.corner('R', 4, 2.6, 0.6)
    b.corner('L', 4, 2.6, 0.6)
    b.plat(6, 6, 2.2)
    b.checkpoint()
    b.bounce(3.4, 2.4, 5.0)
    b.gem_detour('R', 2.8, 1.5)
    b.mover(3.0, 3.0, 2.4, 6.0, 2.4, period=3.6)
    b.lateral_mover(2.8, 2.8, 2.6, 4.0, 3.0)
    b.plat(6, 5, 2.6)
    b.checkpoint()
    b.beam(10, 1.0, 1.6)
    b.stones(4, 2.0, 2.6, zig=1.2)
    b.finish(gap=2.6)
    b.scenery(42)
    return b.build()


@level
def w1_10():
    b = Builder(1, 10, 'Cloud Tower', 'sky', difficulty=4)
    b.start(9, 8, hint='BOSS: climb the Cloud Tower to the very top!')
    b.stones(3, 2.6, 2.2)
    b.stairs(4, 0.9, 2.4, 1.2, 3.5)
    b.plat(6, 6, 2.0)
    b.checkpoint()
    b.hint('Stage 1: spiral up the tower.')
    b.tower(8, 1.45, 3.4, 1.8, 'L')
    b.plat(6, 6, 2.0, 0.6)
    b.checkpoint()
    b.hint('Stage 2: ride the lifts.')
    b.elevator(5.0, 3.4, 2.0, 5.0, 4.0)
    b.elevator(5.0, 3.4, 2.0, 5.0, 5.0)
    b.gem_detour('L', 2.6, 1.4)
    b.checkpoint()
    b.hint('Final stage: spiral, then leap for the summit!')
    b.tower(7, 1.45, 3.2, 2.0, 'R')
    b.mover(3.0, 3.0, 2.2, 5.0, 2.2, period=4.0)
    b.stones(3, 2.4, 2.4, dy=0.6)
    b.finish(8, 8, gap=2.2)
    b.scenery(46)
    return b.build(boss=True)


# ============================================================== WORLD 2 · LAVA
@level
def w2_1():
    b = Builder(2, 1, 'Hot Floor', 'lava', difficulty=2)
    b.start(8, 7, hint='Lava is deadly! Jump over the glowing striped strips.')
    b.lava_strips(14, 5, 1.5, 3, 1.6)
    b.stones(3, 2.8, 2.4)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.lava_strips(16, 4, 2.0, 4, 2.0)
    b.corner('L', 5, 2.4)
    b.stones(4, 2.6, 2.6, zig=1.2)
    b.gem_detour('R', 2.6, 1.2)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.4, 5.0, 2.4, period=4.0)
    b.lava_strips(14, 4, 2.0, 3, 2.4)
    b.stairs(3, 0.9, 2.4, 1.4)
    b.finish(gap=2.4)
    b.scenery(40)
    return b.build()


@level
def w2_2():
    b = Builder(2, 2, 'Spin Doctor', 'lava', difficulty=2)
    b.start(8, 7)
    b.plat(5, 5, 2.0)
    b.hint('Spinning bars knock you around. Jump over them as they sweep past!')
    b.spinner_pad(7, 2.0, 1.4)
    b.stones(3, 2.6, 2.4)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.spinner_pad(8, 2.2, 1.8)
    b.corner('R', 5, 2.4, 0.6)
    b.lava_strips(12, 4, 2.0, 3, 2.0)
    b.gem_detour('L', 2.6, 1.2)
    b.checkpoint()
    b.spinner_pad(8, 2.4, 1.6, double=True)
    b.stairs(3, 1.0, 2.4, 1.4)
    b.spinner_pad(7, 2.2, 2.2)
    b.finish(gap=2.4)
    b.scenery(40)
    return b.build()


@level
def w2_3():
    b = Builder(2, 3, 'Crumble Run', 'lava', difficulty=3)
    b.start(8, 7)
    b.stones(2, 2.8, 2.2)
    b.plat(5, 5, 2.2)
    b.hint('Cracked platforms crumble soon after you land. Keep moving!')
    b.collapse_row(4, 2.8, 1.8)
    b.plat(6, 5, 2.0)
    b.checkpoint()
    b.lava_strips(12, 4, 2.0, 3, 2.2)
    b.corner('L', 5, 2.4, 0.6)
    b.collapse_row(5, 2.6, 2.0, 0.3)
    b.plat(6, 5, 2.2)
    b.checkpoint()
    b.gem_detour('R', 2.8, 1.4)
    b.spinner_pad(7, 2.4, 1.8)
    b.collapse_row(4, 2.4, 2.2)
    b.mover(3.0, 3.0, 2.4, 5.0, 2.4, period=3.8)
    b.finish(gap=2.4)
    b.scenery(40)
    return b.build()


@level
def w2_4():
    b = Builder(2, 4, 'Hammer Time', 'lava', difficulty=3)
    b.start(8, 7)
    b.stones(3, 2.6, 2.4)
    b.plat(5, 5, 2.2)
    b.hint('Swinging hammers! Watch the rhythm and run through the gaps.')
    b.hammer_bridge(12, 2.0, 1.6, 2, 2.8)
    b.plat(6, 5, 1.6)
    b.checkpoint()
    b.lava_strips(12, 4, 2.0, 3, 2.2)
    b.corner('R', 5, 2.4)
    b.hammer_bridge(16, 1.8, 1.6, 3, 2.6)
    b.plat(6, 6, 1.6)
    b.checkpoint()
    b.gem_detour('L', 2.8, 1.4)
    b.collapse_row(3, 2.6, 2.2)
    b.spinner_pad(7, 2.4, 2.0)
    b.hammer_bridge(12, 1.8, 1.8, 2, 2.4)
    b.finish(gap=1.8)
    b.scenery(42)
    return b.build()


@level
def w2_5():
    b = Builder(2, 5, 'Speed Demon', 'lava', difficulty=3)
    b.start(8, 7)
    b.lava_strips(12, 4, 2.0, 3, 2.0)
    b.plat(8, 5, 2.4)
    b.hint('Orange arrows give a burst of speed. Hit one, then jump the big gap!')
    b.boost_gap(7.2, 6)
    b.checkpoint()
    b.stones(3, 2.6, 2.6)
    b.plat(8, 4, 2.6)
    b.boost_gap(7.0, 5)
    b.corner('L', 5, 2.4)
    b.collapse_row(4, 2.6, 2.2)
    b.plat(8, 5, 2.4)
    b.checkpoint()
    b.gem_detour('R', 2.8, 1.4)
    b.boost_gap(6.6, 5, 0.5)
    b.spinner_pad(7, 2.4, 2.0)
    b.plat(8, 4, 2.6)
    b.boost_gap(7.0, 6)
    b.finish(gap=2.6)
    b.scenery(42)
    return b.build()


@level
def w2_6():
    b = Builder(2, 6, 'Magma Movers', 'lava', difficulty=3)
    b.start(8, 7)
    b.mover(3.0, 3.0, 2.4, 6.0, 2.4, period=4.0)
    b.lava_strips(12, 4, 2.0, 3, 2.4)
    b.checkpoint()
    b.lateral_mover(3.0, 3.0, 2.6, 4.0, 3.0)
    b.lateral_mover(3.0, 3.0, 2.6, 4.0, 3.0, phase=1.5)
    b.plat(5, 5, 2.6)
    b.corner('R', 5, 2.4, 0.6)
    b.elevator(4.5, 3.2, 2.2, 4.5)
    b.checkpoint()
    b.gem_detour('L', 2.8, 1.4)
    b.mover(3.0, 3.0, 2.6, 6.5, 2.6, period=3.6)
    b.collapse_row(4, 2.4, 2.4)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.hammer_bridge(12, 1.8, 1.8, 2, 2.4)
    b.finish(gap=1.8)
    b.scenery(42)
    return b.build()


@level
def w2_7():
    b = Builder(2, 7, "Slip 'n' Sizzle", 'lava', difficulty=3)
    b.start(8, 7)
    b.plat(5, 5, 2.2)
    b.hint('Blue ice is slippery: you speed up and stop slowly.')
    b.ice_run(14, 4, 2.2)
    b.plat(5, 5, 2.4)
    b.checkpoint()
    b.ice_run(10, 3, 2.4)
    b.lava_strips(14, 4, 2.0, 3, 2.2)
    b.corner('L', 5, 2.4)
    b.stones(4, 2.4, 2.6, zig=1.3, kind='ice')
    b.plat(6, 5, 2.6)
    b.checkpoint()
    b.gem_detour('R', 3.0, 1.4)
    b.spinner_pad(8, 2.4, 1.8)
    b.ice_run(12, 3, 2.4)
    b.boost_gap(7.2, 5)
    b.finish(gap=2.6)
    b.scenery(42)
    return b.build()


@level
def w2_8():
    b = Builder(2, 8, 'Inferno Gauntlet', 'lava', difficulty=4)
    b.start(8, 7)
    b.lava_strips(12, 4, 2.2, 3, 2.4)
    b.spinner_pad(8, 2.4, 2.2, double=True)
    b.plat(5, 5, 2.4)
    b.checkpoint()
    b.hammer_bridge(16, 1.6, 2.0, 3, 2.2)
    b.collapse_row(4, 2.4, 2.4, 0.3)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.corner('R', 5, 2.6)
    b.boost_gap(7.0, 5)
    b.gem_detour('L', 3.0, 1.5)
    b.mover(3.0, 3.0, 2.6, 6.5, 2.6, period=3.4)
    b.spinner_pad(7, 2.4, 2.4)
    b.checkpoint()
    b.lava_strips(14, 3.5, 2.4, 4, 2.4)
    b.stairs(3, 1.1, 2.2, 1.6)
    b.finish(gap=2.6)
    b.scenery(44)
    return b.build()


@level
def w2_9():
    b = Builder(2, 9, 'Furnace Climb', 'lava', difficulty=4)
    b.start(8, 7)
    b.stairs(4, 1.0, 2.4, 1.6, 3.0)
    b.collapse_row(3, 2.6, 2.2, 0.8)
    b.plat(6, 5, 2.2)
    b.checkpoint()
    b.elevator(5.0, 3.0, 2.4, 4.0)
    b.spinner_pad(8, 2.4, 2.0)
    b.tower(2, 1.45, 3.2, 2.2, 'L')
    b.stairs(2, 1.2, 2.4, 1.6, 3.0)
    b.plat(6, 5, 2.2)
    b.checkpoint()
    b.gem_detour('R', 3.0, 1.5)
    b.bounce(3.6, 2.4, 5.0)
    b.hammer_bridge(12, 1.6, 2.0, 2, 2.2)
    b.collapse_row(4, 2.4, 2.4, 0.4)
    b.plat(6, 5, 2.4)
    b.checkpoint()
    b.boost_gap(6.4, 5, 0.6)
    b.finish(gap=2.6)
    b.scenery(44)
    return b.build()


@level
def w2_10():
    b = Builder(2, 10, 'Lava Escape', 'lava', difficulty=5)
    b.start(9, 8, hint='BOSS: the lava is rising! Climb to the escape pad before it catches you.')
    b.stairs(4, 1.0, 2.6, 1.4, 4.0)
    b.plat(6, 6, 2.0)
    b.checkpoint(lava_reset=b.y - 7)
    b.tower(4, 1.45, 3.4, 2.0, 'L')
    b.collapse_row(3, 2.8, 2.0, 0.8)
    b.plat(6, 6, 2.0, 0.6)
    b.checkpoint(lava_reset=b.y - 7)
    b.elevator(5.0, 3.4, 2.2, 4.0, 5.0)
    b.spinner_pad(7, 2.2, 1.8)
    b.stairs(4, 1.1, 2.4, 1.6, 3.4)
    b.plat(6, 6, 2.2)
    b.checkpoint(lava_reset=b.y - 7)
    b.gem_detour('L', 2.8, 1.3)
    b.tower(3, 1.45, 3.2, 2.2, 'R')
    b.bounce(3.6, 2.4, 6.0)
    b.checkpoint(lava_reset=b.y - 7)
    b.collapse_row(3, 2.6, 2.2, 1.0)
    b.stairs(3, 1.1, 2.4, 1.6, 3.4)
    b.finish(8, 8, gap=2.2, dy=0.8)
    b.rising_lava(start=-6.0, speed=0.55, delay=4.0)
    b.scenery(40)
    return b.build(boss=True)


# ============================================================== WORLD 3 · NEON
@level
def w3_1():
    b = Builder(3, 1, 'Laser Grid', 'neon', difficulty=3)
    b.start(8, 7, hint='Laser gates blink on and off. Cross while they are dark!')
    b.lasers(12, 4, 1.6, 2, 2.6, 0.45)
    b.stones(3, 2.4, 2.6)
    b.plat(5, 5, 2.6)
    b.checkpoint()
    b.hint('Low lasers never switch off. Jump over them!')
    b.lasers(12, 4, 2.0, 3, low=True)
    b.corner('L', 5, 2.6)
    b.lasers(14, 4, 2.4, 3, 2.4, 0.5)
    b.gem_detour('R', 3.0, 1.5)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.8, 6.0, 2.8, period=3.6)
    b.lasers(14, 4, 2.4, 3, 2.2, 0.5, stagger=0.5)
    b.stones(3, 2.2, 2.8, zig=1.2)
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_2():
    b = Builder(3, 2, 'Tightrope', 'neon', difficulty=3)
    b.start(8, 7, hint='Beams get thin here. Small, steady movements!')
    b.beam(10, 0.9, 1.6)
    b.plat(4, 4, 1.6)
    b.zigzag_beams(4, 4.0, 0.8, 1.6, 1.4)
    b.checkpoint()
    b.beam(12, 0.8, 1.8, 0.6)
    b.plat(4, 4, 1.8)
    b.corner('R', 4, 2.6)
    b.lasers(10, 3, 2.4, 2, low=True)
    b.gem_detour('L', 3.0, 1.5)
    b.checkpoint()
    b.beam(10, 0.7, 1.8)
    b.lateral_mover(2.6, 2.6, 2.8, 4.0, 3.2)
    b.beam(10, 0.7, 2.6)
    b.plat(4, 4, 1.6)
    b.zigzag_beams(4, 3.6, 0.7, 1.8, 1.4)
    b.finish(gap=2.6)
    b.scenery(46)
    return b.build()


@level
def w3_3():
    b = Builder(3, 3, 'Zero-G', 'neon', difficulty=3)
    b.start(8, 7)
    b.plat(5, 5, 2.4)
    b.hint('Purple zones have low gravity: float across huge gaps!')
    b.lowg_section(3, 7.5, 3.4, 1.2)
    b.plat(6, 5, 2.6)
    b.checkpoint()
    b.lasers(12, 4, 2.4, 3, 2.4, 0.5)
    b.corner('L', 5, 2.8)
    b.lowg_section(4, 8.0, 3.0, 1.6)
    b.plat(6, 5, 2.8)
    b.checkpoint()
    b.gem_detour('R', 3.0, 1.5)
    b.spinner_pad(8, 2.6, 2.0, lethal=False)
    b.lowg_section(3, 8.5, 3.0, 2.0)
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_4():
    b = Builder(3, 4, 'Drop Zone', 'neon', difficulty=4)
    b.start(8, 7)
    b.plat(5, 5, 2.4)
    b.hint('Watch the shadows: blocks crash down from above. Wait, then dash!')
    b.fallers(14, 4, 2.4, 3, 2.8)
    b.stones(3, 2.4, 2.8)
    b.checkpoint()
    b.lasers(12, 4, 2.6, 3, 2.2, 0.5)
    b.corner('R', 5, 2.8)
    b.fallers(16, 3.5, 2.6, 4, 2.4)
    b.gem_detour('L', 3.2, 1.5)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.8, 6.5, 2.8, period=3.4)
    b.fallers(12, 3.5, 2.6, 3, 2.2)
    b.zigzag_beams(3, 4.0, 0.8, 1.6, 1.4)
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_5():
    b = Builder(3, 5, 'Double Trouble', 'neon', double_jump=True, difficulty=4)
    b.start(8, 7, hint='Double jump unlocked! Tap JUMP again in mid-air.')
    b.plat(5, 5, 2.4)
    b.plat(5, 5, 6.5, mode='dj')
    b.plat(5, 5, 3.0, 2.8, mode='dj')
    b.checkpoint()
    for _ in range(4):
        b.plat(2.4, 2.4, 6.0, 0.0, mode='dj')
    b.plat(6, 5, 3.0)
    b.checkpoint()
    b.corner('L', 5, 2.8)
    b.lasers(12, 4, 2.6, 3, 2.2, 0.5)
    b.gem_detour('R', 3.2, 1.5)
    for _ in range(3):
        b.plat(3.0, 3.4, 2.4, 2.6, mode='dj')
    b.plat(6, 5, 3.0)
    b.checkpoint()
    b.fallers(12, 3.5, 2.6, 3, 2.4)
    b.plat(5, 5, 7.0, mode='dj')
    b.finish(gap=3.0, dy=-1.0)
    b.scenery(46)
    lvl = b.build()
    return lvl


@level
def w3_6():
    b = Builder(3, 6, 'Neon Spinners', 'neon', double_jump=True, difficulty=4)
    b.start(8, 7, hint='These spinners are electric: one touch and you respawn!')
    b.spinner_pad(8, 2.4, 1.6, lethal=True)
    b.stones(3, 2.4, 2.8)
    b.plat(5, 5, 2.8)
    b.checkpoint()
    b.spinner_pad(9, 2.6, 2.0, lethal=True, double=True)
    b.corner('L', 5, 2.8, 0.6)
    b.lasers(12, 4, 2.6, 3, 2.0, 0.5)
    b.gem_detour('R', 3.2, 1.5)
    b.checkpoint()
    b.spinner_pad(8, 2.8, 2.4, lethal=True)
    b.plat(5, 5, 6.5, mode='dj')
    b.spinner_pad(9, 2.6, 2.2, lethal=True, double=True)
    b.checkpoint()
    b.fallers(12, 3.5, 2.6, 3, 2.2)
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_7():
    b = Builder(3, 7, 'Pulse Runner', 'neon', double_jump=True, difficulty=4)
    b.start(8, 7)
    b.plat(8, 4, 2.6)
    b.boost_gap(8.0, 5)
    b.lasers(12, 4, 2.6, 3, 2.0, 0.5, stagger=0.25)
    b.checkpoint()
    b.mover(3.0, 3.0, 2.8, 7.0, 2.8, period=3.2)
    b.lateral_mover(2.6, 2.6, 2.8, 4.5, 2.8)
    b.plat(8, 4, 2.8)
    b.boost_gap(7.2, 5, 0.6)
    b.checkpoint()
    b.corner('R', 5, 2.8)
    b.gem_detour('L', 3.4, 1.5)
    b.fallers(12, 3.5, 2.6, 3, 2.0)
    b.zigzag_beams(4, 3.6, 0.8, 1.8, 1.6)
    b.checkpoint()
    b.lasers(14, 4, 2.6, 4, 1.8, 0.5, stagger=0.25)
    b.plat(5, 5, 7.0, mode='dj')
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_8():
    b = Builder(3, 8, 'Gravity Well', 'neon', double_jump=True, difficulty=4)
    b.start(8, 7)
    b.plat(5, 5, 2.6)
    b.lowg_section(3, 8.5, 2.8, 2.2)
    b.plat(6, 5, 2.8)
    b.checkpoint()
    b.lasers(12, 4, 2.6, 3, 2.0, 0.5)
    b.fallers(12, 3.5, 2.6, 3, 2.2)
    b.corner('L', 5, 2.8)
    b.checkpoint()
    b.lowg_section(4, 8.0, 2.6, 2.0)
    b.gem_detour('R', 3.4, 1.5)
    b.spinner_pad(8, 2.8, 2.2, lethal=True)
    b.plat(5, 5, 7.0, mode='dj')
    b.checkpoint()
    b.lowg_section(3, 8.2, 2.6, 2.2)
    b.finish(gap=2.8)
    b.scenery(46)
    return b.build()


@level
def w3_9():
    b = Builder(3, 9, 'Precision', 'neon', double_jump=True, difficulty=5)
    b.start(8, 7, hint='Tiny pads, big gaps. Take your time: precision beats speed.')
    b.stones(5, 1.8, 3.2, zig=1.2)
    b.plat(5, 5, 3.0)
    b.checkpoint()
    b.beam(10, 0.7, 2.0)
    b.stones(4, 1.8, 3.2, dy=0.6)
    b.plat(5, 5, 3.0)
    b.checkpoint()
    b.corner('R', 4, 3.2)
    b.lateral_mover(2.2, 2.2, 3.0, 4.5, 2.6)
    b.lateral_mover(2.2, 2.2, 3.0, 4.5, 2.6, phase=1.3)
    b.plat(5, 5, 3.0)
    b.gem_detour('L', 3.6, 1.5)
    b.checkpoint()
    for _ in range(4):
        b.plat(1.8, 1.8, 6.5, 0.0, mode='dj')
    b.plat(5, 5, 3.0)
    b.zigzag_beams(4, 3.6, 0.7, 1.9, 1.6)
    b.finish(gap=3.0)
    b.scenery(46)
    return b.build()


@level
def w3_10():
    b = Builder(3, 10, 'Neon Gauntlet', 'neon', double_jump=True, difficulty=5)
    b.start(9, 8, hint='BOSS: survive every stage, then beat the final countdown!')
    b.lasers(12, 4, 2.4, 3, 2.2, 0.5)
    b.spinner_pad(8, 2.6, 2.0, lethal=True)
    b.plat(6, 6, 2.6)
    b.checkpoint()
    b.hint('Stage 2: low gravity and falling blocks.')
    b.lowg_section(3, 8.5, 3.0, 2.0)
    b.fallers(12, 3.5, 2.6, 3, 2.2)
    b.plat(6, 6, 2.6)
    b.checkpoint()
    b.gem_detour('L', 3.4, 1.5)
    b.hint('Stage 3: double-jump the void.')
    for _ in range(3):
        b.plat(2.4, 2.4, 6.5, 0.0, mode='dj')
    b.mover(3.0, 3.0, 2.8, 7.0, 2.8, period=3.2)
    b.plat(6, 6, 2.6)
    b.checkpoint(timer=40)
    b.hint('FINAL STAGE: reach the finish before the timer hits zero!')
    b.lasers(12, 4, 2.6, 3, 1.8, 0.5, stagger=0.25)
    b.spinner_pad(8, 2.6, 2.4, lethal=True, double=True)
    b.plat(8, 4, 2.6)
    b.boost_gap(8.0, 5)
    b.zigzag_beams(3, 3.6, 0.8, 1.8, 1.6)
    b.plat(5, 5, 7.0, mode='dj')
    b.finish(8, 8, gap=2.8)
    b.scenery(50)
    return b.build(boss=True)


# ================================================================ validation
SOLID_KINDS = ('solid', 'ice', 'collapse', 'bounce', 'boost')


def _aabb(e):
    (x, y, z), (sx, sy, sz) = e['p'], e['s']
    return (x - sx / 2, y - sy / 2, z - sz / 2, x + sx / 2, y + sy / 2, z + sz / 2)


def _overlap(a, b, eps=0.02):
    return all(a[i] < b[i + 3] - eps and b[i] < a[i + 3] - eps for i in range(3))


def validate(lvl, builder_steps):
    errs = []
    w = lvl['world']
    safety = physics.SAFETY[w]
    for s in builder_steps:
        if s.mode == 'dj' and not lvl['doubleJump']:
            errs.append(f'{s.note}: needs double jump but level has none')
            continue
        ap = physics.apex(s.mode)
        if s.dy > ap - 0.3:
            errs.append(f'{s.note}: rise {s.dy:.2f} > apex {ap:.2f} - 0.3 ({s.mode})')
            continue
        r = physics.reach(s.dy, s.mode)
        if r is None or s.gap > r * safety:
            errs.append(f'{s.note}: gap {s.gap:.2f} at dy {s.dy:+.2f} exceeds {safety:.2f} x reach {r or 0:.2f} ({s.mode})')
    ents = lvl['entities']
    boxes = [e for e in ents if e['t'] == 'box' and e['k'] in SOLID_KINDS and e['s'][1] >= 0.3]
    for i in range(len(boxes)):
        for j in range(i + 1, len(boxes)):
            if _overlap(_aabb(boxes[i]), _aabb(boxes[j])):
                errs.append(f'overlap: {boxes[i]["p"]} with {boxes[j]["p"]}')
    # head room: nothing solid within 3.9 m above any walkable top (jump apex + body)
    for a in boxes:
        A = _aabb(a)
        room = (A[0] + 0.3, A[4] + 0.05, A[2] + 0.3, A[3] - 0.3, A[4] + 3.9, A[5] - 0.3)
        for b in boxes:
            if b is a:
                continue
            B = _aabb(b)
            if B[4] - B[1] <= 1.05 and abs(B[1] - A[4]) < 0.05:
                continue  # hubs / pads sitting on the surface
            if _overlap(room, B):
                errs.append(f'head room: box at {a["p"]} blocked by {b["p"]}')
    # checkpoints must be safe places to respawn
    for cp in (e for e in ents if e['t'] == 'cp'):
        cx, cy, cz = cp['p']
        for h in ents:
            if h['t'] == 'spinner':
                if math.hypot(h['p'][0] - cx, h['p'][2] - cz) < h['len'] / 2 + 1.5:
                    errs.append(f"checkpoint {cp['i']} sits under a spinner")
            elif h['t'] in ('laser', 'faller') or (h['t'] == 'box' and h['k'] == 'lava'):
                hx, hz = h['p'][0], h['p'][2]
                sx, sz = h['s'][0] / 2 + 2.0, h['s'][2] / 2 + 2.0
                if abs(hx - cx) < sx and abs(hz - cz) < sz:
                    errs.append(f"checkpoint {cp['i']} is next to a {h['t']} {h.get('k', '')}")
            elif h['t'] == 'box' and h['k'] in ('bounce', 'boost'):
                hx, hz = h['p'][0], h['p'][2]
                if abs(hx - cx) < h['s'][0] / 2 + 0.9 and abs(hz - cz) < h['s'][2] / 2 + 0.9:
                    errs.append(f"checkpoint {cp['i']} is next to a {h['k']} pad")
            elif h['t'] == 'pendulum':
                if math.hypot(h['p'][0] - cx, h['p'][2] - cz) < 6.0:
                    errs.append(f"checkpoint {cp['i']} is in a hammer's swing")
    t = {}
    for e in ents:
        t[e['t']] = t.get(e['t'], 0) + 1
    if not lvl.get('spawn'):
        errs.append('no spawn')
    if t.get('finish') != 1:
        errs.append('needs exactly one finish')
    if t.get('gem') != 1:
        errs.append('needs exactly one hidden gem')
    if t.get('coin', 0) < 12:
        errs.append(f'only {t.get("coin", 0)} coins')
    if t.get('cp', 0) < 1:
        errs.append('no checkpoints')
    if not lvl['gold'] < lvl['silver'] < lvl['expected'] + 1:
        errs.append(f'medal thresholds out of order {lvl["gold"]}/{lvl["silver"]}/{lvl["expected"]}')
    return errs


def main():
    check = '--check' in sys.argv
    os.makedirs(OUT, exist_ok=True)
    index = []
    failures = 0
    import builder as bmod
    for fn in LEVELS:
        # capture steps by re-running the builder function with a hook
        captured = {}
        orig_build = bmod.Builder.build

        def hooked(self, *a, **k):
            captured['steps'] = self.steps
            captured['b'] = self
            return orig_build(self, *a, **k)

        bmod.Builder.build = hooked
        try:
            lvl = fn()
        finally:
            bmod.Builder.build = orig_build
        errs = validate(lvl, captured['steps'])
        b = captured['b']
        status = 'OK ' if not errs else 'ERR'
        print(f"{status} {lvl['id']:5s} {lvl['name']:18s} path {b.path_len:6.1f}m  steps {len(b.steps):3d}  "
              f"ents {len(lvl['entities']):4d}  coins {lvl['coins']:3d}  cps {lvl['checkpoints']}  "
              f"gold {lvl['gold']:3d}s silver {lvl['silver']:3d}s expected {lvl['expected']:3d}s")
        for e in errs:
            print('     -', e)
        failures += len(errs)
        meta = {k: v for k, v in lvl.items() if k != 'entities'}
        index.append(meta)
        path = os.path.join(OUT, f"level_{lvl['number']:02d}.json")
        text = json.dumps(lvl, separators=(',', ':'))
        if check:
            if not os.path.exists(path) or open(path).read() != text:
                print(f'     - {path} is out of date: run tool/levels/build_levels.py')
                failures += 1
        else:
            with open(path, 'w') as f:
                f.write(text)
    idx_text = json.dumps({'version': 1, 'physics': physics.as_json(), 'levels': index}, indent=1)
    idx_path = os.path.join(OUT, 'index.json')
    if check:
        if not os.path.exists(idx_path) or open(idx_path).read() != idx_text:
            print('     - index.json is out of date')
            failures += 1
    else:
        with open(idx_path, 'w') as f:
            f.write(idx_text)
    print(f'\n{len(LEVELS)} levels, {failures} problem(s)')
    sys.exit(1 if failures else 0)


if __name__ == '__main__':
    main()
