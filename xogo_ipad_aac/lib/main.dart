import 'dart:io';
import 'package:dart_openai/dart_openai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:xogo_ipad_aac/env/env.dart';
import 'firebase_config.dart';
import 'package:xogo_ipad_aac/homepage.dart';

Future<void> main() async {
  OpenAI.apiKey = Env.apiKey;
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase based on the platform
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: Platform.isIOS ? FirebaseConfig.ios : FirebaseConfig.android,
    );
  }
  runApp(const MyApp());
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
