import 'package:card_game_academy/app/catalog.dart';
import 'package:card_game_academy/core/cards.dart';
import 'package:card_game_academy/learning/curriculum.dart';
import 'package:card_game_academy/learning/lesson_model.dart';
import 'harness.dart';

void contentTests() {
  group('Lesson content', () {
    test('lesson ids are unique', () {
      final ids = allLessons.map((l) => l.id).toList();
      expect(ids.toSet().length, ids.length);
    });
    test('every playable game has beginner, intermediate and advanced lessons', () {
      for (final g in gameCatalog.where((g) => g.isPlayable)) {
        final levels = lessonsFor(g.id).map((l) => l.level).toSet();
        expect(levels.length, 3, g.id);
      }
    });
    test('all demo cards parse and questions are well formed', () {
      for (final l in allLessons) {
        for (final s in l.steps) {
          for (final codes in [s.cards, s.secondCards]) {
            if (codes.trim().isEmpty) continue;
            final cards = PlayingCard.parseList(codes);
            expectTrue(cards.isNotEmpty, '${l.id}: $codes');
          }
          if (s.kind == StepKind.question) {
            expectTrue(s.options.length >= 2, '${l.id}: options');
            expectTrue(s.correct >= 0 && s.correct < s.options.length, '${l.id}: "${s.title}" correct index');
            expectTrue(s.explanation.isNotEmpty, '${l.id}: explanation');
          }
          if (s.kind == StepKind.practice) {
            expectTrue(RegExp(r'^(play|drill):[a-z_.]+$').hasMatch(s.practiceTarget), '${l.id}: ${s.practiceTarget}');
          }
        }
        expectTrue(l.questionCount >= 1 || l.level != LessonLevel.beginner, '${l.id} has a mastery check');
      }
    });
    test('recommendation lesson ids exist', () {
      for (final id in ['bj.basics', 'bj.strategy', 'bj.counting', 'pk.basics', 'pk.odds', 'hearts.basics']) {
        expectTrue(lessonById(id) != null, id);
      }
    });
  });
}
