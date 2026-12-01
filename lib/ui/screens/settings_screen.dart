import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_state.dart';
import '../../tutor/ai_tutor.dart';
import '../widgets/common.dart';

const appVersion = '1.0.0';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final theme = Theme.of(context);
    void set(void Function() f) {
      f();
      app.save();
    }

    Widget header(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(t, style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary)),
    );

    return SafeArea(
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text('Settings', style: theme.textTheme.headlineSmall),
          ),
          header('Learner profiles'),
          for (final p in app.profiles)
            ListTile(
              leading: CircleAvatar(child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase())),
              title: Text(p.name),
              subtitle: Text('${p.lessons.length} lessons · ${p.games.values.fold<int>(0, (a, g) => a + g.played)} games'),
              trailing: p.id == app.activeId
                  ? const Chip(label: Text('Active'))
                  : TextButton(onPressed: () => app.switchProfile(p.id), child: const Text('Switch')),
              onLongPress: () => _editProfile(context, p),
              onTap: () => _editProfile(context, p),
            ),
          ListTile(leading: const Icon(Icons.person_add_alt), title: const Text('Add learner'), onTap: () => _addProfile(context)),
          header('Accessibility'),
          SwitchListTile(title: const Text('Large text'), value: s.largeText, onChanged: (v) => set(() => s.largeText = v)),
          SwitchListTile(title: const Text('High-contrast cards'), value: s.highContrast, onChanged: (v) => set(() => s.highContrast = v)),
          SwitchListTile(
            title: const Text('Four-colour deck'),
            subtitle: const Text('Clubs green, diamonds blue — easier to tell suits apart'),
            value: s.fourColorDeck,
            onChanged: (v) => set(() => s.fourColorDeck = v),
          ),
          SwitchListTile(title: const Text('Reduce motion'), value: s.reduceMotion, onChanged: (v) => set(() => s.reduceMotion = v)),
          SwitchListTile(
            title: const Text('Simple table (plain background)'),
            value: s.simpleTable,
            onChanged: (v) => set(() => s.simpleTable = v),
          ),
          SwitchListTile(title: const Text('Sounds & vibration'), value: s.sounds, onChanged: (v) => set(() => s.sounds = v)),
          header('Play & learning'),
          SwitchListTile(
            title: const Text('Strategy feedback while playing'),
            subtitle: const Text('Blackjack: tells you when a move differs from basic strategy'),
            value: s.showHints,
            onChanged: (v) => set(() => s.showHints = v),
          ),
          SwitchListTile(
            title: const Text('Family mode'),
            subtitle: const Text('Hides the card-counting drill and count display'),
            value: s.familyMode,
            onChanged: (v) => set(() => s.familyMode = v),
          ),
          ListTile(
            title: const Text('Computer player speed'),
            subtitle: Slider(
              value: s.botSpeedMs.toDouble(),
              min: 200,
              max: 1600,
              divisions: 7,
              label: s.botSpeedMs <= 400 ? 'Fast' : (s.botSpeedMs >= 1200 ? 'Slow' : 'Normal'),
              onChanged: (v) => set(() => s.botSpeedMs = v.round()),
            ),
          ),
          _GameOptions(),
          header('Optional online AI tutor'),
          const _AiSettings(),
          header('Your data'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Back up progress'),
            subtitle: const Text('Copies a backup code you can paste into a note or file'),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: app.exportJson()));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup copied to the clipboard.')));
              }
            },
          ),
          ListTile(leading: const Icon(Icons.download), title: const Text('Restore from backup'), onTap: () => _import(context)),
          ListTile(
            leading: const Icon(Icons.restart_alt),
            title: Text('Reset ${app.profile.name}\'s progress'),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Reset progress?'),
                  content: const Text('Lessons, practice stats and game records for this learner will be erased.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
                  ],
                ),
              );
              if (ok == true) app.resetProgress();
            },
          ),
          header('About'),
          const ListTile(
            title: Text('Card Game Academy $appVersion'),
            subtitle: Text(
              'Works offline. No accounts, ads, tracking or purchases. Progress is stored only on this device. '
              'Chips are pretend and have no value. The optional AI tutor sends the current game situation and your question '
              'to the provider you choose, only after you turn on consent.',
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _addProfile(BuildContext context) async {
    final ctl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New learner'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name or nickname'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, ctl.text), child: const Text('Add')),
        ],
      ),
    );
    if (name != null && context.mounted) AppScope.read(context).addProfile(name);
  }

  Future<void> _editProfile(BuildContext context, Profile p) async {
    final app = AppScope.read(context);
    final ctl = TextEditingController(text: p.name);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit learner'),
        content: TextField(
          controller: ctl,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          if (app.profiles.length > 1) TextButton(onPressed: () => Navigator.pop(context, '__delete'), child: const Text('Delete')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, ctl.text), child: const Text('Save')),
        ],
      ),
    );
    if (result == null) return;
    if (result == '__delete') {
      app.deleteProfile(p);
    } else {
      app.renameProfile(p, result);
    }
  }

  Future<void> _import(BuildContext context) async {
    final ctl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore backup'),
        content: TextField(
          controller: ctl,
          maxLines: 6,
          decoration: const InputDecoration(hintText: 'Paste your backup code here', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, ctl.text), child: const Text('Restore')),
        ],
      ),
    );
    if (text == null || !context.mounted) return;
    final err = AppScope.read(context).importJson(text);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Backup restored.')));
  }
}

class _GameOptions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    Map<String, dynamic> opts(String g) => (app.settings.gameOptions[g] as Map?)?.cast<String, dynamic>() ?? {};
    void put(String g, String k, Object v) {
      app.settings.gameOptions[g] = {...opts(g), k: v};
      app.save();
    }

    final h = opts('hearts'), sp = opts('spades'), gin = opts('gin');
    return ExpansionTile(
      title: const Text('House rules'),
      subtitle: const Text('Hearts, Spades and Gin Rummy variations (Blackjack rules are set at the table)'),
      children: [
        ListTile(
          title: const Text('Hearts: game ends at'),
          trailing: DropdownButton<int>(
            value: (h['endScore'] as num?)?.toInt() ?? 100,
            items: const [
              DropdownMenuItem(value: 50, child: Text('50')),
              DropdownMenuItem(value: 100, child: Text('100')),
            ],
            onChanged: (v) => put('hearts', 'endScore', v!),
          ),
        ),
        SwitchListTile(
          title: const Text('Hearts: moon shooter may choose −26 instead'),
          value: h['moonChoose'] as bool? ?? false,
          onChanged: (v) => put('hearts', 'moonChoose', v),
        ),
        SwitchListTile(
          title: const Text('Hearts: Queen of Spades breaks hearts'),
          value: h['queenBreaks'] as bool? ?? false,
          onChanged: (v) => put('hearts', 'queenBreaks', v),
        ),
        ListTile(
          title: const Text('Spades: play to'),
          trailing: DropdownButton<int>(
            value: (sp['winScore'] as num?)?.toInt() ?? 500,
            items: const [
              DropdownMenuItem(value: 250, child: Text('250')),
              DropdownMenuItem(value: 300, child: Text('300')),
              DropdownMenuItem(value: 500, child: Text('500')),
            ],
            onChanged: (v) => put('spades', 'winScore', v!),
          ),
        ),
        SwitchListTile(
          title: const Text('Spades: allow nil bids'),
          value: sp['nil'] as bool? ?? true,
          onChanged: (v) => put('spades', 'nil', v),
        ),
        ListTile(
          title: const Text('Gin Rummy: play to'),
          trailing: DropdownButton<int>(
            value: (gin['target'] as num?)?.toInt() ?? 100,
            items: const [
              DropdownMenuItem(value: 50, child: Text('50')),
              DropdownMenuItem(value: 100, child: Text('100')),
              DropdownMenuItem(value: 150, child: Text('150')),
            ],
            onChanged: (v) => put('gin', 'target', v!),
          ),
        ),
      ],
    );
  }
}

class _AiSettings extends StatefulWidget {
  const _AiSettings();
  @override
  State<_AiSettings> createState() => _AiSettingsState();
}

class _AiSettingsState extends State<_AiSettings> {
  late final TextEditingController key;
  late final TextEditingController model;
  bool obscure = true;
  String? test;
  bool testing = false;

  @override
  void initState() {
    super.initState();
    final s = AppScope.read(context).settings;
    key = TextEditingController(text: s.aiApiKey);
    model = TextEditingController(text: s.aiModel);
  }

  @override
  void dispose() {
    key.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final s = AppScope.read(context).settings;
    final p = providerFrom(provider: s.aiProvider, apiKey: s.aiApiKey, model: s.aiModel, consent: s.aiConsent);
    if (p == null) {
      setState(() => test = 'Choose a provider, enter a key and turn on consent first.');
      return;
    }
    setState(() {
      testing = true;
      test = null;
    });
    try {
      final a = await p.ask(
        gameName: 'Blackjack',
        stateDescription: 'No game in progress.',
        question: 'In one sentence, what is the goal of blackjack?',
      );
      if (mounted) setState(() => test = 'Connected ✓  "$a"');
    } catch (e) {
      if (mounted) setState(() => test = 'Not connected: $e');
    } finally {
      if (mounted) setState(() => testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Not required. The built-in coach works offline for every game. '
            'You can connect Google Gemini with your own free API key (from Google AI Studio) to ask your own questions.',
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: s.aiProvider,
            decoration: const InputDecoration(labelText: 'Provider', border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'none', child: Text('None (offline coach only)')),
              DropdownMenuItem(value: 'gemini', child: Text('Google Gemini')),
            ],
            onChanged: (v) {
              s.aiProvider = v ?? 'none';
              app.save();
            },
          ),
          if (s.aiProvider != 'none') ...[
            const SizedBox(height: 10),
            TextField(
              controller: key,
              obscureText: obscure,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'API key',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => obscure = !obscure),
                ),
              ),
              onChanged: (v) {
                s.aiApiKey = v.trim();
                app.save();
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: model,
              decoration: const InputDecoration(
                labelText: 'Model name',
                helperText: 'Default: gemini-flash-latest',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                s.aiModel = v.trim();
                app.save();
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: s.aiConsent,
              onChanged: (v) {
                s.aiConsent = v ?? false;
                app.save();
              },
              title: const Text(
                'I agree to send my question and the current game situation (my cards, visible table cards and scores — '
                'never opponents\' hidden cards or my name) to this AI provider.',
              ),
            ),
            Text(
              'Your key is stored only on this device, in the app\'s private storage (browser storage on the web version). '
              'It is never included in backups.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton(onPressed: testing ? null : _test, child: const Text('Test connection')),
                const SizedBox(width: 12),
                if (testing) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            if (test != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(test!)),
          ],
        ],
      ),
    );
  }
}
