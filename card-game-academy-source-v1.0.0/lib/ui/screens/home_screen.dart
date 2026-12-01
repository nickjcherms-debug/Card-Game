import 'package:flutter/material.dart';

import '../../app/catalog.dart';
import '../../core/cards.dart';
import '../../core/game.dart';
import '../../learning/curriculum.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';
import 'navigation.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [const HomeTab(), const LibraryTab(), const ProgressScreen(), const SettingsScreen()];
    final wide = MediaQuery.sizeOf(context).width >= 840;
    const dests = [
      (Icons.home_outlined, Icons.home, 'Home'),
      (Icons.style_outlined, Icons.style, 'Games'),
      (Icons.insights_outlined, Icons.insights, 'Progress'),
      (Icons.settings_outlined, Icons.settings, 'Settings'),
    ];
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in dests) NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages[tab]),
          ],
        ),
      );
    }
    return Scaffold(
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [for (final d in dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3)],
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final recs = app.recommendations(lessonIdsByGame(), lessonTitles());
    final playable = gameCatalog.where((g) => g.isPlayable).toList();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Card Game Academy', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text('Hi, ${app.profile.name}! Ready to play?', style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
              const _HeaderCards(),
            ],
          ),
          if (!app.persistent)
            const Card(
              child: ListTile(
                leading: Icon(Icons.warning_amber),
                title: Text('Progress cannot be saved in this browser mode'),
                subtitle: Text('Private browsing may block storage. Your progress will reset when you close the app.'),
              ),
            ),
          const SizedBox(height: 16),
          Text('Recommended for you', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final r in recs)
            Card(
              child: ListTile(
                leading: const Icon(Icons.auto_stories),
                title: Text(r.title),
                subtitle: Text(r.reason),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  if (r.drill != null && drillFor(r.drill!) != null) {
                    openPracticeTarget(context, 'drill:${r.drill}');
                  } else if (r.lessonId != null) {
                    openLesson(context, r.lessonId!);
                  } else if (r.gameId != null) {
                    openGameDetail(context, r.gameId!);
                  }
                },
              ),
            ),
          const SizedBox(height: 16),
          Text('Play now', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: app.settings.largeText ? 0.85 : 1.05,
            children: [for (final g in playable) GameTile(game: g)],
          ),
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Chips in Card Game Academy are pretend counters for learning. There is no real money, no purchases and no prizes. '
                'Strategies reduce mistakes, but no strategy guarantees winning.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCards extends StatelessWidget {
  const _HeaderCards();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      height: 64,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 6,
            child: Transform.rotate(angle: -0.25, child: PlayingCardView(card: PlayingCard.parse('AS'), width: 38)),
          ),
          Positioned(left: 22, top: 0, child: PlayingCardView(card: PlayingCard.parse('KH'), width: 38)),
          Positioned(
            left: 44,
            top: 6,
            child: Transform.rotate(angle: 0.25, child: PlayingCardView(card: PlayingCard.parse('QD'), width: 38)),
          ),
        ],
      ),
    );
  }
}

const Map<String, IconData> gameIcons = {
  'blackjack': Icons.filter_9_plus,
  'hearts': Icons.favorite,
  'holdem': Icons.casino,
  'spades': Icons.group,
  'gin': Icons.view_week,
};

class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.game});
  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lessons = lessonsFor(game.id);
    final mastered = lessons.where((l) => app.profile.lessons[l.id]?.mastered ?? false).length;
    return Material(
      color: feltGreen,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openGameDetail(context, game.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(gameIcons[game.id] ?? Icons.style, color: tableGold, size: 28),
              const Spacer(),
              Text(
                game.name,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              Text(
                game.tagline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 6),
              if (lessons.isNotEmpty)
                LinearProgressIndicator(
                  value: mastered / lessons.length,
                  backgroundColor: Colors.white24,
                  color: tableGold,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  String query = '';
  GameCategory? category;
  bool playableOnly = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = query.toLowerCase();
    final games = gameCatalog.where((g) {
      if (playableOnly && !g.isPlayable) return false;
      if (category != null && g.category != category) return false;
      if (q.isEmpty) return true;
      return g.name.toLowerCase().contains(q) || g.tagline.toLowerCase().contains(q) || g.category.label.toLowerCase().contains(q);
    }).toList()..sort((a, b) => a.isPlayable == b.isPlayable ? 0 : (a.isPlayable ? -1 : 1));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Game Library', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search games', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => query = v),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilterChip(label: const Text('Playable now'), selected: playableOnly, onSelected: (v) => setState(() => playableOnly = v)),
              for (final c in GameCategory.values)
                ChoiceChip(label: Text(c.label), selected: category == c, onSelected: (v) => setState(() => category = v ? c : null)),
            ],
          ),
          const SizedBox(height: 10),
          for (final g in games)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: g.isPlayable ? feltGreen : theme.colorScheme.surfaceContainerHighest,
                  child: Icon(gameIcons[g.id] ?? Icons.style, color: g.isPlayable ? tableGold : theme.colorScheme.onSurfaceVariant),
                ),
                title: Text(g.name),
                subtitle: Text('${g.category.label} · ${g.playersLabel}\n${g.tagline}'),
                isThreeLine: true,
                trailing: g.isPlayable
                    ? const Icon(Icons.chevron_right)
                    : Chip(
                        label: Text(g.status.label, style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                      ),
                onTap: () => openGameDetail(context, g.id),
              ),
            ),
          if (games.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No games match your search.', textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
