import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';
import 'package:xogo_ipad_aac/env/env.dart';
import 'package:xogo_ipad_aac/homepage.dart';
import 'package:xogo_ipad_aac/keyboard_page/custom_keyboard_page.dart';

void main() {
  OpenAI.apiKey = Env.apiKey;
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
