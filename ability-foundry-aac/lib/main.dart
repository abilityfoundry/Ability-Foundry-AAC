import 'dart:io';
import 'package:dart_openai/dart_openai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:ability_foundry_aac/env/env.dart';
import 'firebase_config.dart';
import 'package:ability_foundry_aac/homepage.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

Future<void> main() async {
  OpenAI.apiKey = Env.apiKey;
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase based on the platform
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: Platform.isIOS ? FirebaseConfig.ios : FirebaseConfig.android,
    );
  }
  await SentryFlutter.init(
    (options) {
      options.dsn = 'https://ed3f319849bd3be9deb10c62ea99fa24@o4509951190630400.ingest.us.sentry.io/4509951191810048';
      // Set tracesSampleRate to 1.0 to capture 100% of transactions for tracing.
      // We recommend adjusting this value in production.
      options.tracesSampleRate = 1.0;
      // The sampling rate for profiling is relative to tracesSampleRate
      // Setting to 1.0 will profile 100% of sampled transactions:
      options.profilesSampleRate = 1.0;
    },
    appRunner: () => runApp(SentryWidget(child: const MyApp())),
  );
  // TODO: Remove this line after sending the first sample event to sentry.
  await Sentry.captureException(Exception('This is a sample exception.'));
}



class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XOGO IPAD AAC',
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.grey[50],
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFF221F41),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system, // Follows system dark mode setting
      home: const HomePage(),
    );
  }
}
