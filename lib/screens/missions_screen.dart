import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/challenges.dart';
import '../data/economy.dart';
import '../services/audio_service.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

/// Daily login reward + daily missions (PRD §7).
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});
  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().refreshDaily();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final app = context.read<AppState>();
      if (app.data.dailyDay != app.today) app.refreshDaily();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _untilReset(AppState app) {
    final now = app.clock();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final d = tomorrow.difference(now);
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final today = app.today;
    final current = app.data.daily.where((c) => c.day == today).toList();
    final carried = app.data.daily.where((c) => c.day != today).toList();
    return Scaffold(
      backgroundColor: T.purple,
      appBar: AppBar(
        backgroundColor: T.purple,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('MISSIONS', style: T.h2(Colors.white)),
        actions: [Padding(padding: const EdgeInsets.only(right: 12), child: Center(child: CoinPill(coins: app.coins)))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
        // ------------------------------------------------------------ daily reward
        Panel(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.card_giftcard_rounded, color: T.purple, size: 28),
              const SizedBox(width: 8),
              Text('DAILY REWARD', style: T.h3()),
              const Spacer(),
              Tag('Day ${app.dailyRewardDay}', color: T.purple.withOpacity(0.12), textColor: T.purple),
            ]),
            const SizedBox(height: 4),
            Text('Come back every day. Missing a day never resets your streak.', style: T.bodyStyle(T.ink2, 13)),
            const SizedBox(height: 12),
            Row(children: [
              for (var i = 0; i < Economy.dailyRewards.length; i++)
                Expanded(child: _DayCell(day: i + 1, amount: Economy.dailyRewards[i], state: _dayState(app, i))),
            ]),
            const SizedBox(height: 12),
            ArcadeButton(
              label: app.canClaimDailyReward ? 'CLAIM ${app.dailyRewardAmount}' : 'COME BACK TOMORROW',
              icon: app.canClaimDailyReward ? Icons.redeem_rounded : Icons.schedule_rounded,
              color: T.yellow,
              edge: T.yellowEdge,
              height: 50,
              fontSize: 19,
              onTap: app.canClaimDailyReward
                  ? () {
                      final got = app.claimDailyReward();
                      if (got > 0) {
                        AudioService.instance.play(Sfx.claim);
                        AudioService.instance.haptic(HapticStrength.medium);
                        showToast(context, '+$got coins! See you tomorrow.', icon: Icons.redeem_rounded, color: T.yellow);
                      }
                    }
                  : null,
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Text("TODAY'S MISSIONS", style: T.h3(Colors.white)),
          const Spacer(),
          const Icon(Icons.schedule_rounded, color: Colors.white70, size: 16),
          const SizedBox(width: 4),
          Text('New in ${_untilReset(app)}', style: T.bodyStyle(Colors.white70, 12.5, FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        for (final c in current) _MissionCard(c: c),
        if (carried.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('UNCLAIMED FROM EARLIER', style: T.h3(Colors.white)),
          const SizedBox(height: 8),
          for (final c in carried) _MissionCard(c: c),
        ],
      ]),
    );
  }

  int _dayState(AppState app, int i) {
    final cycle = app.data.dailyRewardIndex % Economy.dailyRewards.length;
    // Claimed today → the cycle index already advanced.
    final claimedToday = !app.canClaimDailyReward;
    final current = claimedToday ? (cycle - 1) % Economy.dailyRewards.length : cycle;
    if (i < current || (claimedToday && i == current)) return 2; // claimed
    if (i == current) return 1; // available
    return 0;
  }
}

class _DayCell extends StatelessWidget {
  final int day;
  final int amount;
  final int state; // 0 future, 1 today, 2 claimed
  const _DayCell({required this.day, required this.amount, required this.state});

  @override
  Widget build(BuildContext context) {
    final bg = switch (state) { 2 => T.green, 1 => T.yellow, _ => T.cardAlt };
    final fg = state == 0 ? T.ink2 : Colors.white;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.5),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: state == 1 ? Border.all(color: T.orange, width: 2.5) : null,
      ),
      child: Column(children: [
        Text('D$day', style: T.num(fg, 12)),
        const SizedBox(height: 2),
        Icon(state == 2 ? Icons.check_rounded : (day == 7 ? Icons.redeem_rounded : Icons.monetization_on_rounded), color: state == 0 ? T.orange : Colors.white, size: 20),
        FittedBox(child: Text('$amount', style: T.num(fg, 12))),
      ]),
    );
  }
}

class _MissionCard extends StatelessWidget {
  final DailyChallenge c;
  const _MissionCard({required this.c});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final t = c.template;
    final done = c.complete;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.all(14),
        borderColor: done && !c.claimed ? T.yellow : null,
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: (c.claimed ? T.green : T.purple).withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
            child: Icon(c.claimed ? Icons.check_rounded : _icon(t.metric), color: c.claimed ? T.green : T.purple, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: T.bodyStyle(T.ink, 15, FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: FatBar(value: c.fraction, color: done ? T.green : T.purple, track: T.line, height: 10)),
                const SizedBox(width: 8),
                Text('${c.progress > t.target ? t.target : c.progress}/${t.target}', style: T.num(T.ink2, 13)),
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: c.claimed
                ? Center(child: Text('CLAIMED', style: T.num(T.green, 14)))
                : ArcadeButton(
                    label: '${t.reward}',
                    icon: Icons.monetization_on_rounded,
                    color: T.yellow,
                    edge: T.yellowEdge,
                    height: 40,
                    fontSize: 16,
                    onTap: done
                        ? () {
                            final got = app.claimChallenge(c);
                            if (got > 0) {
                              AudioService.instance.play(Sfx.claim);
                              AudioService.instance.haptic(HapticStrength.medium);
                              showToast(context, 'Mission complete! +$got coins', icon: Icons.task_alt_rounded, color: T.yellow);
                            }
                          }
                        : null,
                  ),
          ),
        ]),
      ),
    );
  }

  IconData _icon(ChallengeMetric m) => switch (m) {
        ChallengeMetric.levelsCompleted => Icons.flag_rounded,
        ChallengeMetric.coins => Icons.monetization_on_rounded,
        ChallengeMetric.noFallFinish => Icons.shield_rounded,
        ChallengeMetric.goldMedals => Icons.workspace_premium_rounded,
        ChallengeMetric.beatSilver => Icons.timer_rounded,
        ChallengeMetric.gems => Icons.diamond_rounded,
        ChallengeMetric.checkpoints => Icons.where_to_vote_rounded,
        ChallengeMetric.jumps => Icons.keyboard_double_arrow_up_rounded,
      };
}
