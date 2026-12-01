import 'package:flutter/material.dart';

import '../../app/catalog.dart';
import '../../core/game.dart';
import '../../learning/curriculum.dart';
import '../../learning/lesson_model.dart';
import '../widgets/common.dart';
import 'navigation.dart';

class GameDetailScreen extends StatelessWidget {
  const GameDetailScreen({super.key, required this.gameId});
  final String gameId;

  static const Map<String, List<(String, String, IconData)>> _drills = {
    'blackjack': [
      ('Strategy drill & chart', 'drill:bj.strategy', Icons.grid_on),
      ('Card counting drill', 'drill:bj.count', Icons.calculate_outlined),
    ],
    'holdem': [('Which hand wins?', 'drill:poker.rank', Icons.compare_arrows), ('Pot odds & outs', 'drill:poker.odds', Icons.percent)],
  };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = gameById(gameId);
    final theme = Theme.of(context);
    final lessons = lessonsFor(gameId);
    final stat = app.profile.games[gameId];
    return Scaffold(
      appBar: AppBar(title: Text(g.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF138A4C), feltDark]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.tagline, style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
                const SizedBox(height: 8),
                Text(g.objective, style: const TextStyle(color: Colors.white, height: 1.4)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _pill(g.playersLabel),
                    _pill(g.deck),
                    _pill(g.category.label),
                    if (stat != null) _pill('Played ${stat.played} · won ${stat.won}'),
                  ],
                ),
                if (g.ageNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(g.ageNote!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!g.isPlayable)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${g.name} is planned for a later version. Its rules engine has not been built and tested yet, so it is not playable. '
                  'The overview above describes how the game works.',
                ),
              ),
            )
          else ...[
            Text('Play', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Computer opponents'),
                    const SizedBox(height: 6),
                    const DifficultyPicker(),
                    const SizedBox(height: 4),
                    Text(app.settings.difficulty.blurb, style: theme.textTheme.bodySmall),
                    if (gameId == 'holdem') _HoldemOpponents(),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => openGameTable(context, gameId),
                        icon: const Icon(Icons.play_arrow),
                        label: Text('Play ${g.name}'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_drills[gameId] != null) ...[
              const SizedBox(height: 16),
              Text('Practice drills', style: theme.textTheme.titleLarge),
              for (final d in _drills[gameId]!.where((d) => !(app.settings.familyMode && d.$2 == 'drill:bj.count')))
                Card(
                  child: ListTile(
                    leading: Icon(d.$3),
                    title: Text(d.$1),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPracticeTarget(context, d.$2),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text('Lessons', style: theme.textTheme.titleLarge),
            for (final level in LessonLevel.values)
              if (lessons.any((l) => l.level == level)) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(level.label, style: theme.textTheme.labelLarge),
                ),
                for (final l in lessons.where((l) => l.level == level)) _lessonTile(context, l),
              ],
          ],
        ],
      ),
    );
  }

  Widget _pill(String s) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
    child: Text(s, style: const TextStyle(color: Colors.white, fontSize: 12)),
  );

  Widget _lessonTile(BuildContext context, Lesson l) {
    final rec = AppScope.of(context).profile.lessons[l.id];
    return Card(
      child: ListTile(
        leading: Icon(
          rec == null ? Icons.circle_outlined : (rec.mastered ? Icons.verified : Icons.timelapse),
          color: rec == null ? null : (rec.mastered ? Colors.green : Colors.orange),
        ),
        title: Text(l.title),
        subtitle: Text('${l.minutes} min · ${l.objective}${rec != null ? '\nBest score ${rec.bestScore}%' : ''}'),
        isThreeLine: rec != null,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openLesson(context, l.id),
      ),
    );
  }
}

class _HoldemOpponents extends StatefulWidget {
  @override
  State<_HoldemOpponents> createState() => _HoldemOpponentsState();
}

class _HoldemOpponentsState extends State<_HoldemOpponents> {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final opts = (app.settings.gameOptions['holdem'] as Map?)?.cast<String, dynamic>() ?? {};
    final n = ((opts['opponents'] as num?)?.toInt() ?? 3).clamp(1, 5);
    return Row(
      children: [
        const Text('Opponents'),
        Expanded(
          child: Slider(
            value: n.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '$n',
            onChanged: (v) {
              app.settings.gameOptions['holdem'] = {...opts, 'opponents': v.round()};
              app.save();
            },
          ),
        ),
        Text('$n'),
      ],
    );
  }
}

String categoryLabel(GameCategory c) => c.label;
