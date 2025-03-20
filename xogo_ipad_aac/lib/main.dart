import 'package:dart_openai/dart_openai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:xogo_ipad_aac/env/env.dart';
import 'package:xogo_ipad_aac/firebase_options.dart';
import 'package:xogo_ipad_aac/homepage.dart';
import 'package:xogo_ipad_aac/keyboard_page/custom_keyboard_page.dart';

Future<void> main() async {
  OpenAI.apiKey = Env.apiKey;
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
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
        scaffoldBackgroundColor: const Color(0xFF221F41),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
