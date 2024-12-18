import 'dart:io';

import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:xogo_ipad_aac/keyboard_page/custom_keyboard_page.dart';
import 'package:xogo_ipad_aac/login_window.dart';
import 'top_bar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final FlutterTts flutterTts = FlutterTts();

  final List<String> suggestions = [
    "I'm hungry",
    "I'm thirsty",
    "I want to take a break",
    "Yes!",
    "No"
  ];

  @override
  void initState() {
    super.initState();
    _initializeTts();

    // Request focus so we can type immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  Future<void> _initializeTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setVolume(1.0);
    await flutterTts.setPitch(1.0);
    await flutterTts.awaitSpeakCompletion(true);

    flutterTts.setStartHandler(() {});
    flutterTts.setCompletionHandler(() {});
    flutterTts.setErrorHandler((msg) {
      print("TTS Error: $msg");
    });
  }

  Future<void> _speakText() async {
    final currentText = _controller.text;
    print("Speaking: $currentText");

    if (currentText.isNotEmpty) {
      var result = await flutterTts.speak(currentText);
      if (result == 1) {
        print("TTS started successfully.");
      } else {
        print("TTS failed to start.");
      }
    } else {
      print("No text to speak.");
    }
  }

  Future<void> _speakTextOpenAI() async {
    final currentText = _controller.text;
    final tempDir = await getTemporaryDirectory();
    final speechOutputDir = Directory('${tempDir.path}/speechOutput');

    if (!await speechOutputDir.exists()) {
      await speechOutputDir.create(recursive: true);
    }

    File speechFile = await OpenAI.instance.audio.createSpeech(
      model: "tts-1",
      input: currentText,
      voice: "nova",
      responseFormat: OpenAIAudioSpeechResponseFormat.mp3,
      outputDirectory: speechOutputDir,
      outputFileName: "anas",
    );

    // Rename .mpeg to .mp3 if necessary
    if (speechFile.path.endsWith('.mpeg')) {
      final newPath = speechFile.path.replaceAll('.mpeg', '.mp3');
      speechFile = await speechFile.rename(newPath);
    }

    // Check file existence and size
    final exists = await speechFile.exists();
    final size = exists ? await speechFile.length() : 0;
    print("File exists: $exists, size: $size bytes, path: ${speechFile.path}");

    if (!exists || size == 0) {
      print("Audio file not created properly.");
      return;
    }

    final player = AudioPlayer();

    // Listen for playback completion
    player.playerStateStream.listen((playerState) async {
      if (playerState.processingState == ProcessingState.completed) {
        await player.stop();
        await player.dispose();

        if (await speechFile.exists()) {
          await speechFile.delete();
          print("File deleted after playback.");
        }
      }
    });

    bool fileSetSuccessfully = false;
    try {
      // Attempt with setFilePath first
      await player.setFilePath(speechFile.path);
      fileSetSuccessfully = true;
    } catch (e) {
      print("setFilePath failed: $e");
    }

    // Only call play if we successfully set the file or URL
    if (fileSetSuccessfully) {
      await player.play();
    }
  }

  void _deleteOneCharacter() {
    final text = _controller.text;
    if (text.isNotEmpty) {
      _controller.text = text.substring(0, text.length - 1);
      _controller.selection =
          TextSelection.collapsed(offset: _controller.text.length);
    }
  }

  void _clearAllCharacters() {
    _controller.clear();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      final text = _controller.text;
      final selection = _controller.selection;
      final newText =
          text.replaceRange(selection.start, selection.end, data.text!);
      _controller.text = newText;
      _controller.selection =
          TextSelection.collapsed(offset: selection.start + data.text!.length);
    }
  }

  void _openKeyboardPage() async {
    // Use PageRouteBuilder to remove default slide animation
    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) {
          return CustomKeyboardPage(
            controller: _controller,
            focusNode: _focusNode,
            flutterTts: flutterTts,
            speakText: _speakText,
            speakTextOpenAI: _speakTextOpenAI,
            deleteOneChar: _deleteOneCharacter,
            clearAllChars: _clearAllCharacters,
            pasteFromClipboard: _pasteFromClipboard,
            onHome: () {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
          );
        },
        // no animation, etc.
      ),
    );
  }

  // The home button on top bar should always go home.
  // Since we are already on the home page, tapping home here can do nothing or reset state if needed.
  void _goHome() {
    // Already on home. Do nothing or add logic if needed.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          children: [
            // Shared Top Bar
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TopBar(
                controller: _controller,
                focusNode: _focusNode,
                onSpeak: _speakText,
                onSpeakOpenAI: _speakTextOpenAI,
                onDeleteOneChar: _deleteOneCharacter,
                onClearAll: _clearAllCharacters,
                onPaste: _pasteFromClipboard,
                onHome: _goHome, // Home button here does nothing
              ),
            ),

            // Suggestion Row
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: suggestions.map((sugg) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.black26,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () {
                          _controller.text = sugg;
                          _controller.selection = TextSelection.collapsed(
                              offset: _controller.text.length);
                        },
                        child: Text(
                          sugg,
                          style: TextStyle(fontSize: 23),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const Divider(color: Colors.white54, thickness: 1),

            Expanded(
              child: Row(
                children: [
                  // Left Navigation Bar
                  Container(
                    width: 200,
                    color: Colors.black54,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _navButton("Food & Drink", selected: true),
                        _navButton("Medication"),
                        _navButton("Play"),
                        _navButton("Personal Care"),
                        _navButton("Settings"),
                        _navButton("Account"),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.all(3.0),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 20),
                            ),
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  backgroundColor:
                                      Colors.black87, // match your style
                                  content: LoginWindow(),
                                ),
                              );
                            },
                            child: const Text("account",
                                style: TextStyle(fontSize: 20)),
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 20),
                            ),
                            onPressed: _openKeyboardPage,
                            child: const Text("Keyboard",
                                style: TextStyle(fontSize: 20)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Main Content Area
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: GridView.count(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.5,
                        children: [
                          _categoryButton("Meals", Icons.restaurant),
                          _categoryButton("Snack", Icons.cookie),
                          _categoryButton("Drinks", Icons.local_drink),
                          _categoryButton("Fruit", Icons.emoji_food_beverage),
                          _categoryButton("Vegetables", Icons.spa),
                          _categoryButton("Sweets", Icons.cake),
                          _categoryButton("Protein", Icons.egg),
                          _categoryButton("Dairy", Icons.local_cafe),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navButton(String label, {bool selected = false}) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: selected ? Colors.deepPurple : Colors.black26,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
          ),
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        ),
        onPressed: () {},
        child: Row(
          children: [
            Icon(Icons.circle, size: 20, color: Colors.white), // Dummy icon
            const SizedBox(width: 8),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryButton(String label, IconData icon) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.deepPurple,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.all(16),
      ),
      onPressed: () {},
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 40),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 20)),
        ],
      ),
    );
  }
}
