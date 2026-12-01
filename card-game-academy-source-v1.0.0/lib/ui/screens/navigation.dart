import 'package:flutter/material.dart';

import '../../learning/curriculum.dart';
import '../tables/blackjack_table.dart';
import '../tables/gin_table.dart';
import '../tables/hearts_table.dart';
import '../tables/holdem_table.dart';
import '../tables/spades_table.dart';
import 'game_detail_screen.dart';
import 'lesson_screen.dart';
import 'trainers.dart';

Widget? tableFor(String gameId) => switch (gameId) {
  'blackjack' => const BlackjackTable(),
  'hearts' => const HeartsTable(),
  'holdem' => const HoldemTable(),
  'spades' => const SpadesTable(),
  'gin' => const GinTable(),
  _ => null,
};

Future<void> openGameTable(BuildContext context, String gameId) async {
  final t = tableFor(gameId);
  if (t == null) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
}

Future<void> openGameDetail(BuildContext context, String gameId) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameDetailScreen(gameId: gameId)));

Future<void> openLesson(BuildContext context, String lessonId) async {
  final l = lessonById(lessonId);
  if (l == null) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LessonScreen(lesson: l)));
}

Widget? drillFor(String drill) => switch (drill) {
  'bj.strategy' || 'bj.hard' || 'bj.soft' || 'bj.pairs' => const BlackjackStrategyTrainer(),
  'bj.count' => const CountingTrainer(),
  'poker.rank' => const HandRankTrainer(),
  'poker.odds' => const PotOddsTrainer(),
  _ => null,
};

/// Practice targets look like 'play:blackjack' or 'drill:bj.strategy'.
Future<void> openPracticeTarget(BuildContext context, String target) async {
  final parts = target.split(':');
  if (parts.length != 2) return;
  if (parts[0] == 'play') return openGameTable(context, parts[1]);
  final d = drillFor(parts[1]);
  if (d != null) await Navigator.of(context).push(MaterialPageRoute(builder: (_) => d));
}
