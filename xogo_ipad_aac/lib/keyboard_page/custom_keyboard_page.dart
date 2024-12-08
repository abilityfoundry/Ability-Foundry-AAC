import 'dart:io';

import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';

class CustomKeyboardPage extends StatefulWidget {
  const CustomKeyboardPage({super.key});

  @override
  _CustomKeyboardPageState createState() => _CustomKeyboardPageState();
}

class _CustomKeyboardPageState extends State<CustomKeyboardPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _showKeyboard = true;
  bool _useSystemKeyboard = false; 

  final Color _commonKeyColor = Colors.grey.shade600;
  final Color _functionalKeyColor = Colors.grey.shade800;

  final TextStyle _commonKeyTextStyle = const TextStyle(fontSize: 30);
  final TextStyle _keyTextStyle = const TextStyle(fontSize: 20);

  bool _isCaps = false;

  final List<String> suggestions = [
    "How's going?",
    "How do you like it?",
    "You're welcome!",
    "Yes!",
    "No"
  ];

  final List<List<String>> keyboardLayout = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';'],
    ['Z', 'X', 'C', 'V', 'B', 'N', 'M', ',', '.', '/'],
  ];

  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();

    // Ensure focus so we can type immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });

    // Handle focus changes (e.g., when switching from system KB)
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _useSystemKeyboard) {
        setState(() {
          _useSystemKeyboard = false;
          _showKeyboard = true; 
        });
      }
    });

    _initializeTts();
  }

  Future<void> _initializeTts() async {
    // Ensure language, await completion and any handlers you need
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setVolume(1.0);
    await flutterTts.setPitch(1.0);

    // Make speak await completion
    await flutterTts.awaitSpeakCompletion(true);

    // Optionally set handlers
    flutterTts.setStartHandler(() {
      // handle when TTS starts speaking
    });

    flutterTts.setCompletionHandler(() {
      // handle when TTS is done speaking
    });

    flutterTts.setErrorHandler((msg) {
      // handle TTS errors
      print("TTS Error: $msg");
    });
  }

  Future<void> _speakText() async {
    final currentText = _controller.text;
    print("Speaking: $currentText");

    if (currentText.isNotEmpty) {
      var result = await flutterTts.speak(currentText);
      // result == 1 when speaking starts successfully
      if (result == 1) {
        print("TTS started successfully.");
      } else {
        print("TTS failed to start.");
      }
    } else {
      print("No text to speak.");
    }
  }

  void _onKeyTap(String keyValue) {
    final insertedValue = _isCaps ? keyValue.toUpperCase() : keyValue.toLowerCase();
    final text = _controller.text;
    final selection = _controller.selection;
    final newText = text.replaceRange(selection.start, selection.end, insertedValue);
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(offset: selection.start + insertedValue.length);
  }

  void _toggleCaps() {
    setState(() {
      _isCaps = !_isCaps;
    });
  }

  void _switchToSystemKeyboard() {
    setState(() {
      _useSystemKeyboard = true;
      _showKeyboard = false;
    });
    FocusScope.of(context).requestFocus(_focusNode);
  }

  void _deleteOneCharacter() {
    final text = _controller.text;
    if (text.isNotEmpty) {
      _controller.text = text.substring(0, text.length - 1);
      _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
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
      final newText = text.replaceRange(selection.start, selection.end, data.text!);
      _controller.text = newText;
      _controller.selection = TextSelection.collapsed(offset: selection.start + data.text!.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          children: [
            // Top Row: Home, Paste, TextField, Speak, Delete one, Delete all
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  const Icon(Icons.home, color: Colors.white),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.paste, color: Colors.white),
                    onPressed: _pasteFromClipboard,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      focusNode: _focusNode,
                      controller: _controller,
                      keyboardType: _useSystemKeyboard ? TextInputType.text : TextInputType.none,
                      readOnly: !_useSystemKeyboard,
                      style: const TextStyle(color: Colors.white),
                      cursorColor: Colors.white,
                      decoration: InputDecoration(
                        hintText: "How are you doing ?",
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.black45,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.volume_up, color: Colors.white),
                    onPressed: _speakText,
                  ),
                  IconButton(
                    icon: const Icon(Icons.backspace, color: Colors.white),
                    onPressed: _deleteOneCharacter,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_sweep, color: Colors.white),
                    onPressed: _clearAllCharacters,
                  ),
                ],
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
                          _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
                        },
                        child: Text(sugg),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            Expanded(child: Container()),

            if (_showKeyboard && !_useSystemKeyboard)
              Container(
                color: Colors.black54,
                padding: const EdgeInsets.all(15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var row in keyboardLayout)
                      Flexible(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: row.map((keyValue) {
                              return Expanded(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor: _commonKeyColor,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                    ),
                                    onPressed: () => _onKeyTap(keyValue),
                                    child: Text(
                                      _isCaps ? keyValue.toUpperCase() : keyValue.toLowerCase(),
                                      style: _commonKeyTextStyle,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    Flexible(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: _toggleCaps,
                                  child: Text(
                                    'Caps',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: _isCaps ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _commonKeyColor,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: () => _onKeyTap(' '),
                                  child: Text('Space', style: _keyTextStyle),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: () {
                                    // Enter action if needed
                                  },
                                  child: Text('Enter', style: _keyTextStyle),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: _switchToSystemKeyboard,
                                  child: Text('Sys KB', style: _keyTextStyle),
                                ),
                              ),
                            ),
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
}
