import 'lesson_model.dart';
import 'lessons_blackjack_poker.dart';
import 'lessons_trick_rummy.dart';

final List<Lesson> allLessons = [...blackjackLessons, ...heartsLessons, ...pokerLessons, ...spadesLessons, ...ginLessons];

List<Lesson> lessonsFor(String gameId) => allLessons.where((l) => l.gameId == gameId).toList();

Lesson? lessonById(String id) {
  for (final l in allLessons) {
    if (l.id == id) return l;
  }
  return null;
}

Map<String, List<String>> lessonIdsByGame() {
  final m = <String, List<String>>{};
  for (final l in allLessons) {
    m.putIfAbsent(l.gameId, () => []).add(l.id);
  }
  return m;
}

Map<String, String> lessonTitles() => {for (final l in allLessons) l.id: l.title};
