// Lesson data model: lessons are plain data, rendered by the lesson player.

enum LessonLevel {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const LessonLevel(this.label);
  final String label;
}

enum StepKind { info, question, practice }

class LessonStep {
  const LessonStep.info(this.title, this.text, {this.cards = '', this.cardsCaption = '', this.secondCards = '', this.secondCaption = ''})
    : kind = StepKind.info,
      options = const [],
      correct = 0,
      explanation = '',
      practiceTarget = '';

  const LessonStep.question(
    this.title,
    this.text, {
    required this.options,
    required this.correct,
    required this.explanation,
    this.cards = '',
    this.cardsCaption = '',
    this.secondCards = '',
    this.secondCaption = '',
  }) : kind = StepKind.question,
       practiceTarget = '';

  const LessonStep.practice(this.title, this.text, {required this.practiceTarget})
    : kind = StepKind.practice,
      options = const [],
      correct = 0,
      explanation = '',
      cards = '',
      cardsCaption = '',
      secondCards = '',
      secondCaption = '';

  final StepKind kind;
  final String title;
  final String text;

  /// Card codes to show as a visual demonstration, e.g. "AS KD 5H".
  final String cards;
  final String cardsCaption;
  final String secondCards;
  final String secondCaption;
  final List<String> options;
  final int correct;
  final String explanation;

  /// For practice steps: 'play:blackjack', 'drill:bj.strategy', etc.
  final String practiceTarget;
}

class Lesson {
  const Lesson({
    required this.id,
    required this.gameId,
    required this.level,
    required this.title,
    required this.objective,
    required this.minutes,
    required this.steps,
  });

  final String id;
  final String gameId;
  final LessonLevel level;
  final String title;
  final String objective;
  final int minutes;
  final List<LessonStep> steps;

  int get questionCount => steps.where((s) => s.kind == StepKind.question).length;
}
