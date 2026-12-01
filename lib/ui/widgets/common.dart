import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_state.dart';
import '../../core/game.dart';
import '../../tutor/ai_tutor.dart';

/// Gives every widget access to the app state.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

const Color feltGreen = Color(0xFF0B6B3A);
const Color feltDark = Color(0xFF064526);
const Color tableGold = Color(0xFFFFD54F);

/// Card-table background (realistic felt, or plain in simplified mode).
class FeltTable extends StatelessWidget {
  const FeltTable({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final simple = AppScope.of(context).settings.simpleTable;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: simple ? const Color(0xFF1F5135) : null,
        gradient: simple
            ? null
            : const RadialGradient(
                center: Alignment(0, -0.2),
                radius: 1.2,
                colors: [Color(0xFF138A4C), feltGreen, feltDark],
                stops: [0, 0.55, 1],
              ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}

/// Lets a table layout scroll instead of overflowing on short screens
/// (e.g. phones in landscape) while filling the screen when there is room.
class TableViewport extends StatelessWidget {
  const TableViewport({super.key, required this.minHeight, required this.child});
  final double minHeight;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.maxHeight.isFinite || box.maxHeight >= minHeight) return child;
        return SingleChildScrollView(
          child: SizedBox(height: minHeight, child: child),
        );
      },
    );
  }
}

/// Card width that suits both the screen width and height.
double tableCardWidth(BuildContext context, {double perWidth = 6.2, double perHeight = 8.5, double max = 84}) {
  final size = MediaQuery.sizeOf(context);
  final byW = size.shortestSide / perWidth;
  final byH = size.height / perHeight;
  return (byW < byH ? byW : byH).clamp(36, max).toDouble();
}

/// A poker-style chip used to show pretend chip amounts.
class ChipBadge extends StatelessWidget {
  const ChipBadge(this.amount, {super.key, this.size = 30, this.color});
  final num amount;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c =
        color ??
        (amount >= 100
            ? const Color(0xFF212121)
            : amount >= 25
            ? const Color(0xFF2E7D32)
            : amount >= 10
            ? const Color(0xFF1565C0)
            : const Color(0xFFC62828));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c,
            border: Border.all(color: Colors.white, width: size * 0.12),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 2, offset: Offset(0, 1))],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          _fmt(amount),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  static String _fmt(num n) => n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(1);
}

/// Pill that labels a seat / player at the table.
class SeatTag extends StatelessWidget {
  const SeatTag({super.key, required this.name, this.detail, this.active = false, this.trailing});
  final String name;
  final String? detail;
  final bool active;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active ? tableGold : Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: active ? Colors.white : Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.play_arrow, size: 14, color: Colors.black),
            ),
          Text(
            name,
            style: TextStyle(fontWeight: FontWeight.w700, color: active ? Colors.black : Colors.white),
          ),
          if (detail != null) ...[
            const SizedBox(width: 6),
            Text(detail!, style: TextStyle(color: active ? Colors.black87 : Colors.white70, fontSize: 12)),
          ],
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}

/// Short message bar at the top of a table.
class TableMessage extends StatelessWidget {
  const TableMessage(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(10)),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
      ),
    );
  }
}

/// Big, touch-friendly action button for table controls.
class TableButton extends StatelessWidget {
  const TableButton(this.label, {super.key, required this.onPressed, this.icon, this.primary = false, this.tooltip});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final style = ElevatedButton.styleFrom(
      backgroundColor: primary ? tableGold : Colors.white,
      foregroundColor: Colors.black,
      disabledBackgroundColor: Colors.white24,
      minimumSize: const Size(72, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );
    final btn = icon == null
        ? ElevatedButton(onPressed: onPressed == null ? null : () => _tap(context), style: style, child: Text(label))
        : ElevatedButton.icon(
            onPressed: onPressed == null ? null : () => _tap(context),
            style: style,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }

  void _tap(BuildContext context) {
    final s = AppScope.read(context).settings;
    if (s.sounds) {
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.selectionClick();
    }
    onPressed!();
  }
}

/// Wait for the configured bot delay (or a tiny delay in reduced-motion mode).
Future<void> botPause(BuildContext context, {double factor = 1}) {
  final s = AppScope.read(context).settings;
  final ms = (s.botSpeedMs * factor).round();
  return Future.delayed(Duration(milliseconds: s.reduceMotion ? (ms ~/ 3) : ms));
}

/// Opens the coach: offline hint first, and optional online AI questions.
Future<void> showCoach(
  BuildContext context, {
  required String gameName,
  required String offlineHint,
  required String Function() stateForAi,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CoachSheet(gameName: gameName, offlineHint: offlineHint, stateForAi: stateForAi),
  );
}

class _CoachSheet extends StatefulWidget {
  const _CoachSheet({required this.gameName, required this.offlineHint, required this.stateForAi});
  final String gameName;
  final String offlineHint;
  final String Function() stateForAi;
  @override
  State<_CoachSheet> createState() => _CoachSheetState();
}

class _CoachSheetState extends State<_CoachSheet> {
  final _q = TextEditingController();
  String? _answer;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final s = AppScope.read(context).settings;
    final provider = providerFrom(provider: s.aiProvider, apiKey: s.aiApiKey, model: s.aiModel, consent: s.aiConsent);
    if (provider == null || _q.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final a = await provider
          .ask(gameName: widget.gameName, stateDescription: widget.stateForAi(), question: _q.text.trim())
          .timeout(const Duration(seconds: 30));
      if (mounted) setState(() => _answer = a);
    } on TimeoutException {
      if (mounted) setState(() => _error = 'The AI took too long to answer. The offline coach above still works.');
    } catch (e) {
      if (mounted) setState(() => _error = '$e\nThe offline coach above still works.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).settings;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, bottom: MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.school, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Coach', style: theme.textTheme.titleLarge),
                const Spacer(),
                const Chip(label: Text('Built-in · offline'), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 8),
            Text(widget.offlineHint, style: theme.textTheme.bodyLarge),
            const Divider(height: 28),
            if (s.aiReady) ...[
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: theme.colorScheme.tertiary),
                  const SizedBox(width: 8),
                  Text('Ask the AI tutor', style: theme.textTheme.titleMedium),
                  const Spacer(),
                  Text('online · ${s.aiProvider}', style: theme.textTheme.labelSmall),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _q,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _ask(),
                decoration: const InputDecoration(hintText: 'e.g. Why is standing better here?', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton.icon(onPressed: _busy ? null : _ask, icon: const Icon(Icons.send), label: const Text('Ask')),
                  const SizedBox(width: 12),
                  if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ),
              if (_answer != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: theme.colorScheme.tertiaryContainer, borderRadius: BorderRadius.circular(12)),
                  child: Text(_answer!, style: theme.textTheme.bodyMedium),
                ),
                const SizedBox(height: 4),
                Text('AI answers can be wrong. The game\'s rules engine is always the final word.', style: theme.textTheme.labelSmall),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ),
            ] else
              Text(
                'Want to ask your own questions? You can connect an optional online AI tutor in Settings. '
                'Everything else works without the internet.',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

/// Simple result dialog.
Future<void> showResult(BuildContext context, String title, String body, {String button = 'OK'}) {
  return showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(button))],
    ),
  );
}

/// A "difficulty" picker used on game setup screens.
class DifficultyPicker extends StatelessWidget {
  const DifficultyPicker({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SegmentedButton<Difficulty>(
        segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
        selected: {app.settings.difficulty},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          app.settings.difficulty = v.first;
          app.save();
        },
      ),
    );
  }
}
