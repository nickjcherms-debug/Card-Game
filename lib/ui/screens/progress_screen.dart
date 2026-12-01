import 'package:flutter/material.dart';

import '../../app/catalog.dart';
import '../../learning/curriculum.dart';
import '../widgets/common.dart';
import 'navigation.dart';

const _skillNames = {
  'bj.hard': 'Blackjack: hard totals',
  'bj.soft': 'Blackjack: soft totals',
  'bj.pairs': 'Blackjack: pairs',
  'bj.count': 'Blackjack: counting',
  'poker.rank': 'Poker: hand rankings',
  'poker.odds': 'Poker: pot odds',
};

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final theme = Theme.of(context);
    final playable = gameCatalog.where((g) => g.isPlayable).toList();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${p.name}\'s Progress', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final g in playable) _gameCard(context, g.id, g.name),
          const SizedBox(height: 12),
          Text('Practice accuracy', style: theme.textTheme.titleLarge),
          if (p.skills.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Try a practice drill to see your accuracy here.')),
          for (final e in p.skills.entries)
            Card(
              child: ListTile(
                title: Text(_skillNames[e.key] ?? e.key),
                subtitle: LinearProgressIndicator(value: e.value.accuracy, minHeight: 6, borderRadius: BorderRadius.circular(3)),
                trailing: Text('${(e.value.accuracy * 100).round()}%\n${e.value.correct}/${e.value.attempts}', textAlign: TextAlign.right),
                onTap: drillFor(e.key) == null ? null : () => openPracticeTarget(context, 'drill:${e.key}'),
              ),
            ),
          const SizedBox(height: 12),
          Text('Recent activity', style: theme.textTheme.titleLarge),
          if (p.recent.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nothing yet — play a game or start a lesson!')),
          for (final r in p.recent.take(15))
            ListTile(
              dense: true,
              leading: const Icon(Icons.history),
              title: Text(r.summary),
              subtitle: Text('${_gameName(r.gameId)} · ${_ago(r.when)}'),
            ),
        ],
      ),
    );
  }

  String _gameName(String id) {
    for (final g in gameCatalog) {
      if (g.id == id) return g.name;
    }
    final byPrefix = {'bj': 'Blackjack', 'pk': 'Texas Hold\'em', 'hearts': 'Hearts', 'spades': 'Spades', 'gin': 'Gin Rummy'};
    return byPrefix[id] ?? id;
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  Widget _gameCard(BuildContext context, String id, String name) {
    final app = AppScope.of(context);
    final lessons = lessonsFor(id);
    final done = lessons.where((l) => app.profile.lessons[l.id] != null).length;
    final mastered = lessons.where((l) => app.profile.lessons[l.id]?.mastered ?? false).length;
    final stat = app.profile.games[id];
    final level = mastered == lessons.length && lessons.isNotEmpty
        ? 'Advanced'
        : (mastered >= (lessons.length / 2).ceil() ? 'Intermediate' : (done > 0 || (stat?.played ?? 0) > 0 ? 'Beginner' : 'Not started'));
    return Card(
      child: InkWell(
        onTap: () => openGameDetail(context, id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(name, style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  Chip(label: Text(level), visualDensity: VisualDensity.compact),
                ],
              ),
              Text('Lessons mastered: $mastered / ${lessons.length}'),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: lessons.isEmpty ? 0 : mastered / lessons.length,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
              const SizedBox(height: 4),
              Text(
                'Games played: ${stat?.played ?? 0} · Wins: ${stat?.won ?? 0}'
                '${id == 'blackjack' && app.profile.bankrolls['blackjack'] != null ? ' · Chips: ${app.profile.bankrolls['blackjack']}' : ''}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
