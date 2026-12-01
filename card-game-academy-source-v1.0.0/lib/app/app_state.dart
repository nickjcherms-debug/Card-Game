// Application state: learner profiles, progress, settings. Persisted locally.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/game.dart';
import '../storage/store.dart';

class SkillStat {
  SkillStat({this.attempts = 0, this.correct = 0});
  int attempts;
  int correct;
  double get accuracy => attempts == 0 ? 0 : correct / attempts;
  Map<String, dynamic> toJson() => {'a': attempts, 'c': correct};
  static SkillStat fromJson(Map<String, dynamic> j) =>
      SkillStat(attempts: (j['a'] as num?)?.toInt() ?? 0, correct: (j['c'] as num?)?.toInt() ?? 0);
}

class GameStat {
  GameStat({this.played = 0, this.won = 0});
  int played;
  int won;
  Map<String, dynamic> toJson() => {'p': played, 'w': won};
  static GameStat fromJson(Map<String, dynamic> j) => GameStat(played: (j['p'] as num?)?.toInt() ?? 0, won: (j['w'] as num?)?.toInt() ?? 0);
}

class SessionEntry {
  SessionEntry(this.when, this.gameId, this.summary);
  final DateTime when;
  final String gameId;
  final String summary;
  Map<String, dynamic> toJson() => {'t': when.toIso8601String(), 'g': gameId, 's': summary};
  static SessionEntry fromJson(Map<String, dynamic> j) =>
      SessionEntry(DateTime.tryParse(j['t'] as String? ?? '') ?? DateTime.now(), j['g'] as String? ?? '', j['s'] as String? ?? '');
}

class LessonRecord {
  LessonRecord({required this.bestScore, required this.completedAt});
  int bestScore; // percent
  DateTime completedAt;
  bool get mastered => bestScore >= 80;
  Map<String, dynamic> toJson() => {'b': bestScore, 't': completedAt.toIso8601String()};
  static LessonRecord fromJson(Map<String, dynamic> j) =>
      LessonRecord(bestScore: (j['b'] as num?)?.toInt() ?? 0, completedAt: DateTime.tryParse(j['t'] as String? ?? '') ?? DateTime.now());
}

class Profile {
  Profile(this.id, this.name, {this.avatar = 0});
  final String id;
  String name;
  int avatar;
  final Map<String, LessonRecord> lessons = {};
  final Map<String, SkillStat> skills = {};
  final Map<String, GameStat> games = {};
  final List<SessionEntry> recent = [];
  final Map<String, int> bankrolls = {}; // fictional chip counts per game

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'avatar': avatar,
    'progress': {
      'lessons': lessons.map((k, v) => MapEntry(k, v.toJson())),
      'skills': skills.map((k, v) => MapEntry(k, v.toJson())),
      'games': games.map((k, v) => MapEntry(k, v.toJson())),
      'recent': recent.map((e) => e.toJson()).toList(),
      'bankrolls': bankrolls,
    },
  };

  static Profile fromJson(Map<String, dynamic> j) {
    final p = Profile(j['id'] as String? ?? 'p1', j['name'] as String? ?? 'Player', avatar: (j['avatar'] as num?)?.toInt() ?? 0);
    final pr = (j['progress'] as Map?)?.cast<String, dynamic>() ?? {};
    (pr['lessons'] as Map?)?.forEach((k, v) => p.lessons[k as String] = LessonRecord.fromJson((v as Map).cast()));
    (pr['skills'] as Map?)?.forEach((k, v) => p.skills[k as String] = SkillStat.fromJson((v as Map).cast()));
    (pr['games'] as Map?)?.forEach((k, v) => p.games[k as String] = GameStat.fromJson((v as Map).cast()));
    for (final e in (pr['recent'] as List?) ?? const []) {
      p.recent.add(SessionEntry.fromJson((e as Map).cast()));
    }
    (pr['bankrolls'] as Map?)?.forEach((k, v) => p.bankrolls[k as String] = (v as num).toInt());
    return p;
  }
}

class Settings {
  bool largeText = false;
  bool highContrast = false;
  bool fourColorDeck = false;
  bool reduceMotion = false;
  bool sounds = true;
  bool showHints = true;
  bool familyMode = true;
  bool simpleTable = false;
  int botSpeedMs = 700;
  Difficulty difficulty = Difficulty.beginner;
  // Optional online tutor
  String aiProvider = 'none'; // 'none' | 'gemini'
  String aiApiKey = '';
  String aiModel = 'gemini-flash-latest';
  bool aiConsent = false;
  Map<String, dynamic> gameOptions = {};

  Map<String, dynamic> toJson() => {
    'largeText': largeText,
    'highContrast': highContrast,
    'fourColor': fourColorDeck,
    'reduceMotion': reduceMotion,
    'sounds': sounds,
    'hints': showHints,
    'family': familyMode,
    'simple': simpleTable,
    'speed': botSpeedMs,
    'difficulty': difficulty.index,
    'aiProvider': aiProvider,
    'aiKey': aiApiKey,
    'aiModel': aiModel,
    'aiConsent': aiConsent,
    'gameOptions': gameOptions,
  };

  void load(Map<String, dynamic> j) {
    largeText = j['largeText'] as bool? ?? false;
    highContrast = j['highContrast'] as bool? ?? false;
    fourColorDeck = j['fourColor'] as bool? ?? false;
    reduceMotion = j['reduceMotion'] as bool? ?? false;
    sounds = j['sounds'] as bool? ?? true;
    showHints = j['hints'] as bool? ?? true;
    familyMode = j['family'] as bool? ?? true;
    simpleTable = j['simple'] as bool? ?? false;
    botSpeedMs = (j['speed'] as num?)?.toInt() ?? 700;
    difficulty = Difficulty.values[((j['difficulty'] as num?)?.toInt() ?? 0).clamp(0, 2)];
    aiProvider = j['aiProvider'] as String? ?? 'none';
    aiApiKey = j['aiKey'] as String? ?? '';
    aiModel = j['aiModel'] as String? ?? 'gemini-flash-latest';
    aiConsent = j['aiConsent'] as bool? ?? false;
    gameOptions = (j['gameOptions'] as Map?)?.cast<String, dynamic>() ?? {};
  }

  bool get aiReady => aiProvider != 'none' && aiApiKey.trim().isNotEmpty && aiConsent;
}

class Recommendation {
  Recommendation(this.title, this.reason, {this.gameId, this.lessonId, this.drill});
  final String title;
  final String reason;
  final String? gameId;
  final String? lessonId;
  final String? drill;
}

class AppState extends ChangeNotifier {
  AppState(this._store);
  final LocalStore _store;

  final List<Profile> profiles = [];
  String activeId = 'p1';
  final Settings settings = Settings();
  bool onboarded = false;

  bool get persistent => _store.persistent;

  Profile get profile => profiles.firstWhere((p) => p.id == activeId, orElse: () => profiles.first);

  static Future<AppState> load() async {
    final s = AppState(await LocalStore.open());
    s._fromJson(s._store.load());
    return s;
  }

  void _fromJson(Map<String, dynamic> data) {
    profiles.clear();
    for (final p in (data['profiles'] as List?) ?? const []) {
      profiles.add(Profile.fromJson((p as Map).cast()));
    }
    if (profiles.isEmpty) profiles.add(Profile('p1', 'Player 1'));
    activeId = data['active'] as String? ?? profiles.first.id;
    settings.load((data['settings'] as Map?)?.cast<String, dynamic>() ?? {});
    onboarded = data['onboarded'] as bool? ?? false;
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': kSchemaVersion,
    'profiles': profiles.map((p) => p.toJson()).toList(),
    'active': activeId,
    'settings': settings.toJson(),
    'onboarded': onboarded,
  };

  Future<void> save() async {
    notifyListeners();
    await _store.save(toJson());
  }

  // ---------- Profiles ----------
  void addProfile(String name) {
    final id = 'p${DateTime.now().millisecondsSinceEpoch}';
    profiles.add(Profile(id, name.trim().isEmpty ? 'Player ${profiles.length + 1}' : name.trim(), avatar: profiles.length % 8));
    activeId = id;
    save();
  }

  void switchProfile(String id) {
    activeId = id;
    save();
  }

  void renameProfile(Profile p, String name) {
    if (name.trim().isEmpty) return;
    p.name = name.trim();
    save();
  }

  void deleteProfile(Profile p) {
    if (profiles.length <= 1) return;
    profiles.remove(p);
    if (activeId == p.id) activeId = profiles.first.id;
    save();
  }

  // ---------- Progress ----------
  void recordLesson(String lessonId, int scorePercent) {
    final rec = profile.lessons[lessonId];
    if (rec == null || scorePercent > rec.bestScore) {
      profile.lessons[lessonId] = LessonRecord(bestScore: scorePercent, completedAt: DateTime.now());
    } else {
      rec.completedAt = DateTime.now();
    }
    _addRecent(lessonId.split('.').first, 'Lesson completed ($scorePercent%)');
    save();
  }

  void recordSkill(String skill, bool correct) {
    final s = profile.skills.putIfAbsent(skill, () => SkillStat());
    s.attempts++;
    if (correct) s.correct++;
    save();
  }

  void recordGame(String gameId, {required bool won, String? summary}) {
    final g = profile.games.putIfAbsent(gameId, () => GameStat());
    g.played++;
    if (won) g.won++;
    _addRecent(gameId, summary ?? (won ? 'Won a game' : 'Played a game'));
    save();
  }

  void setBankroll(String gameId, int chips) {
    profile.bankrolls[gameId] = chips;
    save();
  }

  void _addRecent(String gameId, String summary) {
    profile.recent.insert(0, SessionEntry(DateTime.now(), gameId, summary));
    if (profile.recent.length > 30) profile.recent.removeLast();
  }

  void resetProgress() {
    final p = profile;
    p.lessons.clear();
    p.skills.clear();
    p.games.clear();
    p.recent.clear();
    p.bankrolls.clear();
    save();
  }

  // ---------- Backup ----------
  String exportJson() => const JsonEncoder.withIndent(' ').convert({
    ...toJson(),
    // Never include the API key in backups.
    'settings': {...settings.toJson(), 'aiKey': ''},
  });

  /// Restores a backup. Returns an error message or null on success.
  String? importJson(String text) {
    try {
      final data = LocalStore.migrate((jsonDecode(text) as Map).cast<String, dynamic>());
      if (data['profiles'] is! List) return 'This does not look like a Card Game Academy backup.';
      final key = settings.aiApiKey;
      _fromJson(data);
      if (settings.aiApiKey.isEmpty) settings.aiApiKey = key;
      save();
      return null;
    } catch (e) {
      return 'Could not read backup: $e';
    }
  }

  // ---------- Recommendations ----------
  List<Recommendation> recommendations(Map<String, List<String>> lessonIdsByGame, Map<String, String> lessonTitles) {
    final out = <Recommendation>[];
    const skillAdvice = {
      'bj.hard': ('Review Blackjack hard totals', 'blackjack', 'bj.strategy'),
      'bj.soft': ('Review Blackjack soft totals', 'blackjack', 'bj.strategy'),
      'bj.pairs': ('Practice Blackjack pair splitting', 'blackjack', 'bj.strategy'),
      'bj.count': ('Practice Hi-Lo running counts', 'blackjack', 'bj.counting'),
      'poker.rank': ('Practice ranking poker hands', 'holdem', 'pk.basics'),
      'poker.odds': ('Practice pot odds and outs', 'holdem', 'pk.odds'),
    };
    profile.skills.forEach((k, v) {
      final adv = skillAdvice[k];
      if (adv != null && v.attempts >= 5 && v.accuracy < 0.8) {
        out.add(
          Recommendation(
            adv.$1,
            'Your accuracy is ${(v.accuracy * 100).round()}% over ${v.attempts} tries.',
            gameId: adv.$2,
            lessonId: adv.$3,
            drill: k,
          ),
        );
      }
    });
    // Next unfinished lesson for games the learner has started.
    final started = {...profile.games.keys, ...profile.lessons.keys.map((l) => _gameOfLesson(l, lessonIdsByGame))};
    for (final g in lessonIdsByGame.keys) {
      if (!started.contains(g)) continue;
      final next = lessonIdsByGame[g]!.firstWhere((l) => !(profile.lessons[l]?.mastered ?? false), orElse: () => '');
      if (next.isNotEmpty) {
        out.add(Recommendation('Continue: ${lessonTitles[next] ?? next}', 'Next lesson in your path.', gameId: g, lessonId: next));
      }
    }
    if (out.isEmpty) {
      out.add(
        Recommendation(
          'Start with Blackjack basics',
          'A quick, friendly first game to learn card values and decisions.',
          gameId: 'blackjack',
          lessonId: 'bj.basics',
        ),
      );
      out.add(Recommendation('Learn Hearts', 'A classic trick-taking game for four players.', gameId: 'hearts', lessonId: 'hearts.basics'));
    }
    return out.take(4).toList();
  }

  String _gameOfLesson(String lessonId, Map<String, List<String>> byGame) {
    for (final e in byGame.entries) {
      if (e.value.contains(lessonId)) return e.key;
    }
    return '';
  }
}
