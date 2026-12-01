// ignore_for_file: avoid_print
// Minimal dependency-free test harness so the rules engines can be verified
// with the plain Dart VM:  dart run tool/run_engine_tests.dart
int passed = 0;
int failed = 0;
final List<String> failures = [];
String _group = '';

void group(String name, void Function() body) {
  final prev = _group;
  _group = prev.isEmpty ? name : '$prev › $name';
  body();
  _group = prev;
}

void test(String name, void Function() body) {
  try {
    body();
    passed++;
  } catch (e, st) {
    failed++;
    final first = st.toString().split('\n').firstWhere((l) => l.contains('/test/engine/'), orElse: () => '');
    failures.add('✗ $_group › $name\n    $e\n    $first');
  }
}

void expect(Object? actual, Object? expected, [String? reason]) {
  if (actual is List && expected is List) {
    if (actual.length == expected.length) {
      var same = true;
      for (var i = 0; i < actual.length; i++) {
        if (actual[i] != expected[i]) same = false;
      }
      if (same) return;
    }
  } else if (actual == expected) {
    return;
  }
  throw TestFailure('Expected $expected but got $actual${reason == null ? '' : ' ($reason)'}');
}

void expectTrue(bool v, [String? reason]) {
  if (!v) throw TestFailure('Expected true${reason == null ? '' : ': $reason'}');
}

void expectThrows(void Function() f, [String? reason]) {
  try {
    f();
  } catch (_) {
    return;
  }
  throw TestFailure('Expected an exception${reason == null ? '' : ': $reason'}');
}

void expectNear(double a, double b, double tol, [String? reason]) {
  if ((a - b).abs() > tol) throw TestFailure('Expected ~$b ±$tol but got $a${reason == null ? '' : ' ($reason)'}');
}

class TestFailure implements Exception {
  TestFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

int report() {
  for (final f in failures) {
    print(f);
  }
  print('\n$passed passed, $failed failed');
  return failed == 0 ? 0 : 1;
}
