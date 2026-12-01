import 'package:flutter/material.dart';

import '../../learning/lesson_model.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';
import 'navigation.dart';

/// Plays a lesson step by step: explanation → demonstration → interactive
/// question with immediate feedback → mastery score at the end.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.lesson});
  final Lesson lesson;
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int index = 0;
  int? chosen;
  int correct = 0;
  int answered = 0;
  bool finished = false;

  LessonStep get step => widget.lesson.steps[index];

  void _next() {
    if (index + 1 >= widget.lesson.steps.length) {
      final q = widget.lesson.questionCount;
      final score = q == 0 ? 100 : (correct * 100 / q).round();
      AppScope.read(context).recordLesson(widget.lesson.id, score);
      setState(() => finished = true);
      return;
    }
    setState(() {
      index++;
      chosen = null;
    });
  }

  void _answer(int i) {
    if (chosen != null) return;
    setState(() {
      chosen = i;
      answered++;
      if (i == step.correct) correct++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = widget.lesson;
    if (finished) return _summary(theme);
    final s = step;
    return Scaffold(
      appBar: AppBar(title: Text(l.title)),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (index + 1) / l.steps.length, minHeight: 6),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text('Step ${index + 1} of ${l.steps.length}', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  if (index == 0)
                    Card(
                      color: theme.colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const Icon(Icons.flag_outlined),
                            const SizedBox(width: 8),
                            Expanded(child: Text('Goal: ${l.objective}')),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(s.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  Text(s.text, style: theme.textTheme.bodyLarge?.copyWith(height: 1.45)),
                  const SizedBox(height: 16),
                  if (s.cards.isNotEmpty) _demo(s.cards, s.cardsCaption),
                  if (s.secondCards.isNotEmpty) _demo(s.secondCards, s.secondCaption),
                  if (s.kind == StepKind.question) ..._question(theme, s),
                  if (s.kind == StepKind.practice)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.tonalIcon(
                        onPressed: () => openPracticeTarget(context, s.practiceTarget),
                        icon: const Icon(Icons.play_circle_outline),
                        label: const Text('Open practice'),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (index > 0)
                    TextButton(
                      onPressed: () => setState(() {
                        index--;
                        chosen = null;
                      }),
                      child: const Text('Back'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: s.kind == StepKind.question && chosen == null ? null : _next,
                    child: Text(index + 1 >= l.steps.length ? 'Finish' : 'Next'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _demo(String codes, String caption) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: feltGreen, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          CardRow(cards: cardsFromCodes(codes), cardWidth: 70, maxOverlap: 0.0),
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                caption,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _question(ThemeData theme, LessonStep s) {
    return [
      for (var i = 0; i < s.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.all(14),
              backgroundColor: chosen == null
                  ? null
                  : (i == s.correct ? Colors.green.withValues(alpha: 0.18) : (i == chosen ? Colors.red.withValues(alpha: 0.15) : null)),
              side: BorderSide(
                color: chosen != null && i == s.correct ? Colors.green : (chosen == i ? Colors.red : theme.colorScheme.outline),
                width: chosen != null && (i == s.correct || i == chosen) ? 2 : 1,
              ),
            ),
            onPressed: () => _answer(i),
            child: Row(
              children: [
                if (chosen != null && i == s.correct) const Icon(Icons.check_circle, color: Colors.green),
                if (chosen == i && i != s.correct) const Icon(Icons.cancel, color: Colors.red),
                if (chosen != null && (i == s.correct || i == chosen)) const SizedBox(width: 8),
                Expanded(child: Text(s.options[i], style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
        ),
      if (chosen != null)
        Semantics(
          liveRegion: true,
          child: Card(
            color: chosen == s.correct ? Colors.green.withValues(alpha: 0.12) : Colors.orange.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(chosen == s.correct ? 'Correct!' : 'Not quite.', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(s.explanation),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _summary(ThemeData theme) {
    final q = widget.lesson.questionCount;
    final score = q == 0 ? 100 : (correct * 100 / q).round();
    final mastered = score >= 80;
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                mastered ? Icons.emoji_events : Icons.replay_circle_filled,
                size: 72,
                color: mastered ? Colors.amber : theme.colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(mastered ? 'Lesson mastered!' : 'Lesson complete', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              if (q > 0) Text('You answered $correct of $q questions correctly ($score%).', textAlign: TextAlign.center),
              if (!mastered) const Text('Replay the lesson any time — 80% or more marks it as mastered.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(() {
                      index = 0;
                      chosen = null;
                      correct = 0;
                      answered = 0;
                      finished = false;
                    }),
                    child: const Text('Replay'),
                  ),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
