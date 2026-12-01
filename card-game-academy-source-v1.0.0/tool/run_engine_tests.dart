// ignore_for_file: avoid_print
// Runs all rules-engine tests on the plain Dart VM (no Flutter needed).
//   dart run tool/run_engine_tests.dart
import 'dart:io';

import '../test/engine/blackjack_spec.dart';
import '../test/engine/content_spec.dart';
import '../test/engine/harness.dart';
import '../test/engine/poker_gin_spec.dart';
import '../test/engine/trick_games_spec.dart';

void main() {
  final sw = Stopwatch()..start();
  blackjackTests();
  trickGameTests();
  pokerGinTests();
  contentTests();
  final code = report();
  print('Finished in ${sw.elapsed.inMilliseconds} ms');
  exit(code);
}
