// Widget smoke tests: open every screen and table at phone, landscape-phone
// and tablet sizes and check that nothing throws or overflows.
// Run with:  flutter test test/widget_test.dart
import 'package:card_game_academy/app/app_state.dart';
import 'package:card_game_academy/learning/curriculum.dart';
import 'package:card_game_academy/main.dart';
import 'package:card_game_academy/ui/screens/lesson_screen.dart';
import 'package:card_game_academy/ui/screens/trainers.dart';
import 'package:card_game_academy/ui/tables/blackjack_table.dart';
import 'package:card_game_academy/ui/tables/gin_table.dart';
import 'package:card_game_academy/ui/tables/hearts_table.dart';
import 'package:card_game_academy/ui/tables/holdem_table.dart';
import 'package:card_game_academy/ui/tables/spades_table.dart';
import 'package:card_game_academy/ui/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sizes = <String, Size>{
  'phone portrait': Size(390, 844),
  'phone landscape': Size(844, 390),
  'small phone': Size(360, 640),
  'tablet': Size(820, 1180),
};

Future<AppState> freshState({bool onboarded = true}) async {
  SharedPreferences.setMockInitialValues({});
  final s = await AppState.load();
  s.settings.botSpeedMs = 30;
  s.settings.sounds = false;
  s.onboarded = onboarded;
  return s;
}

Widget host(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(home: child),
);

Future<void> setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester, {int seconds = 3}) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> tapIfPresent(WidgetTester tester, Finder f) async {
  if (f.evaluate().isNotEmpty) {
    await tester.tap(f.first, warnIfMissed: false);
    await tester.pump();
  }
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  testWidgets('welcome → home → library', (tester) async {
    await setSize(tester, sizes['phone portrait']!);
    final s = await freshState(onboarded: false);
    await tester.pumpWidget(CardGameAcademy(state: s));
    await tester.pump();
    expect(find.text('Card Game Academy'), findsWidgets);
    await tester.tap(find.text('Let\'s play'));
    await settle(tester, seconds: 1);
    expect(find.text('Recommended for you'), findsOneWidget);
    await tester.tap(find.text('Games'));
    await settle(tester, seconds: 1);
    expect(find.text('Game Library'), findsOneWidget);
    await tester.tap(find.text('Progress'));
    await settle(tester, seconds: 1);
    await tester.tap(find.text('Settings'));
    await settle(tester, seconds: 1);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  for (final entry in sizes.entries) {
    final label = entry.key;
    final size = entry.value;

    testWidgets('blackjack table plays a hand ($label)', (tester) async {
      await setSize(tester, size);
      final s = await freshState();
      await tester.pumpWidget(host(s, const BlackjackTable()));
      await tester.pump();
      await tester.tap(find.textContaining('Deal'));
      await settle(tester, seconds: 1);
      await tapIfPresent(tester, find.text('No insurance'));
      await tapIfPresent(tester, find.text('Stand'));
      await settle(tester, seconds: 4);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('hearts table renders and bots play ($label)', (tester) async {
      await setSize(tester, size);
      final s = await freshState();
      await tester.pumpWidget(host(s, const HeartsTable()));
      await settle(tester, seconds: 2);
      expect(find.textContaining('Hand 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('spades bidding ($label)', (tester) async {
      await setSize(tester, size);
      final s = await freshState();
      await tester.pumpWidget(host(s, const SpadesTable()));
      await settle(tester, seconds: 3);
      await tapIfPresent(tester, find.text('Bid'));
      await settle(tester, seconds: 4);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('hold\'em hand ($label)', (tester) async {
      await setSize(tester, size);
      final s = await freshState();
      await tester.pumpWidget(host(s, const HoldemTable()));
      await settle(tester, seconds: 4);
      await tapIfPresent(tester, find.text('Fold'));
      await settle(tester, seconds: 8);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('gin rummy turn ($label)', (tester) async {
      await setSize(tester, size);
      final s = await freshState();
      await tester.pumpWidget(host(s, const GinTable()));
      await settle(tester, seconds: 3);
      await tapIfPresent(tester, find.text('Pass'));
      await settle(tester, seconds: 3);
      await tapIfPresent(tester, find.text('Draw from stock'));
      await settle(tester, seconds: 1);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });
  }

  testWidgets('lesson flow records progress', (tester) async {
    await setSize(tester, sizes['phone portrait']!);
    final s = await freshState();
    final lesson = lessonById('bj.basics')!;
    await tester.pumpWidget(host(s, LessonScreen(lesson: lesson)));
    await tester.pump();
    for (var i = 0; i < lesson.steps.length; i++) {
      final step = lesson.steps[i];
      if (step.options.isNotEmpty) {
        await tester.tap(find.text(step.options[step.correct]).first);
        await tester.pump();
      }
      await tester.tap(find.text(i == lesson.steps.length - 1 ? 'Finish' : 'Next'));
      await tester.pump();
    }
    expect(find.text('Lesson mastered!'), findsOneWidget);
    expect(s.profile.lessons['bj.basics']!.bestScore, 100);
    await finish(tester);
  });

  testWidgets('trainers render', (tester) async {
    await setSize(tester, sizes['small phone']!);
    final s = await freshState();
    for (final w in const [BlackjackStrategyTrainer(), HandRankTrainer(), PotOddsTrainer(), CountingTrainer()]) {
      await tester.pumpWidget(host(s, w));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(host(s, const BlackjackStrategyTrainer()));
    await tester.pump();
    await tester.tap(find.text('Chart'));
    await settle(tester, seconds: 1);
    expect(find.text('Hard totals'), findsOneWidget);
    await finish(tester);
  });
}
