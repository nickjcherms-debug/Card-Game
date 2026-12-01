import 'package:flutter/material.dart';

import 'app/app_state.dart';
import 'ui/cards/card_widget.dart';
import 'ui/screens/home_screen.dart';
import 'ui/widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(CardGameAcademy(state: state));
}

class CardGameAcademy extends StatelessWidget {
  const CardGameAcademy({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: Builder(
        builder: (context) {
          final s = AppScope.of(context).settings;
          final seed = const Color(0xFF0B6B3A);
          ThemeData theme(Brightness b) => ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: b, contrastLevel: s.highContrast ? 1.0 : 0.0),
            useMaterial3: true,
            visualDensity: VisualDensity.standard,
          );
          return MaterialApp(
            title: 'Card Game Academy',
            debugShowCheckedModeBanner: false,
            theme: theme(Brightness.light),
            darkTheme: theme(Brightness.dark),
            themeAnimationDuration: s.reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: s.largeText ? TextScaler.linear((mq.textScaler.scale(16) / 16) * 1.25) : mq.textScaler,
                  disableAnimations: s.reduceMotion || mq.disableAnimations,
                ),
                child: CardStyleScope(
                  style: CardStyle(fourColor: s.fourColorDeck, highContrast: s.highContrast),
                  child: child!,
                ),
              );
            },
            home: state.onboarded ? const HomeShell() : const WelcomeScreen(),
          );
        },
      ),
    );
  }
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _start() {
    final app = AppScope.read(context);
    if (name.text.trim().isNotEmpty) app.profile.name = name.text.trim();
    app.onboarded = true;
    app.save();
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: FeltTable(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 130, child: Center(child: _Fan())),
                    Text(
                      'Card Game Academy',
                      style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Learn classic card games with friendly lessons, practice drills and computer opponents. '
                      'Everything works offline, and chips are only pretend.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: name,
                      style: const TextStyle(color: Colors.black),
                      decoration: const InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        labelText: 'What should we call you? (optional)',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _start(),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: TableButton('Let\'s play', primary: true, icon: Icons.arrow_forward, onPressed: _start),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fan extends StatelessWidget {
  const _Fan();
  @override
  Widget build(BuildContext context) {
    const codes = ['10S', 'JH', 'QC', 'KD', 'AS'];
    return SizedBox(
      width: 220,
      height: 120,
      child: Stack(
        children: [
          for (var i = 0; i < codes.length; i++)
            Positioned(
              left: i * 30.0,
              top: (i - 2).abs() * 6.0,
              child: Transform.rotate(
                angle: (i - 2) * 0.14,
                child: PlayingCardView(card: cardsFromCodes(codes[i]).first, width: 64),
              ),
            ),
        ],
      ),
    );
  }
}
