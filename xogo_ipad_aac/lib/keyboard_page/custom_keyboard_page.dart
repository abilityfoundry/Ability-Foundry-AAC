import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:xogo_ipad_aac/suggestions_section.dart';
import 'package:xogo_ipad_aac/top_bar.dart';
import 'package:dart_openai/dart_openai.dart';

// CustomKeyboardPage with suggestions integrated above the keyboard.
class CustomKeyboardPage extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final FlutterTts flutterTts;
  final Future<void> Function() speakText;
  final Future<void> Function() speakTextOpenAI;
  final VoidCallback deleteOneChar;
  final VoidCallback clearAllChars;
  final Future<void> Function() pasteFromClipboard;
  final VoidCallback onHome;
  final bool isSpeaking;
  final bool initialUseSystemKeyboard;
  final ValueChanged<bool> onKeyboardToggle;

  const CustomKeyboardPage({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.flutterTts,
    required this.speakText,
    required this.speakTextOpenAI,
    required this.deleteOneChar,
    required this.clearAllChars,
    required this.pasteFromClipboard,
    required this.onHome,
    required this.isSpeaking,
    required this.initialUseSystemKeyboard,
    required this.onKeyboardToggle,
  });

  @override
  _CustomKeyboardPageState createState() => _CustomKeyboardPageState();
}

class _CustomKeyboardPageState extends State<CustomKeyboardPage> {
  bool _showKeyboard = true;
  bool _useSystemKeyboard = false;

  final Color _commonKeyColor = Colors.grey.shade600;
  final Color _functionalKeyColor = Colors.grey.shade800;
  final TextStyle _commonKeyTextStyle = const TextStyle(fontSize: 30);
  final TextStyle _keyTextStyle = const TextStyle(fontSize: 20);

  bool _isCaps = false;

  final List<List<String>> keyboardLayout = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';'],
    ['Z', 'X', 'C', 'V', 'B', 'N', 'M', ',', '.', '/'],
  ];

  @override
  void initState() {
    super.initState();
    
    // Initialize with user's preference
    _useSystemKeyboard = widget.initialUseSystemKeyboard;
    _showKeyboard = !widget.initialUseSystemKeyboard;

    // Focus to the text field so we can start typing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_useSystemKeyboard) {
        FocusScope.of(context).requestFocus(widget.focusNode);
      }
    });

    widget.focusNode.addListener(() {
      if (!widget.focusNode.hasFocus && _useSystemKeyboard) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) {
            setState(() {
              _useSystemKeyboard = false;
              _showKeyboard = true;
            });
            // Update parent state
            widget.onKeyboardToggle(false);
          }
        });
      }
    });
  }

  void _onKeyTap(String keyValue) {
    final insertedValue =
        _isCaps ? keyValue.toUpperCase() : keyValue.toLowerCase();
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    final newText =
        text.replaceRange(selection.start, selection.end, insertedValue);
    widget.controller.text = newText;
    widget.controller.selection =
        TextSelection.collapsed(offset: selection.start + insertedValue.length);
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
    // Update parent state to save preference
    widget.onKeyboardToggle(true);
    FocusScope.of(context).requestFocus(widget.focusNode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF221F41),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Shared Top Bar.
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TopBar(
                controller: widget.controller,
                focusNode: widget.focusNode,
                onSpeak: widget.speakText,
                onSpeakOpenAI: widget.speakTextOpenAI,
                onDeleteOneChar: widget.deleteOneChar,
                onClearAll: widget.clearAllChars,
                onPaste: widget.pasteFromClipboard,
                onHome: widget.onHome,
                isSpeaking: widget.isSpeaking,
                useSystemKeyboard: _useSystemKeyboard,
              ),
            ),
            // Back button row.
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                const Text(
                  "Custom Keyboard",
                  style: TextStyle(color: Colors.white, fontSize: 20),
                ),
              ],
            ),
            // Suggestions Section is added here.
            SuggestionsSection(
              controller: widget.controller,
              defaultSuggestions: const [
                "I'm hungry",
                "I'm thirsty",
                "I want to take a break",
                "Yes!",
                "No"
              ],
              onSuggestionSelected: (sugg) {
                widget.controller.text = sugg;
                widget.controller.selection = TextSelection.collapsed(
                    offset: widget.controller.text.length);
              },
            ),
            // Spacer to push keyboard layout to the bottom.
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
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor: _commonKeyColor,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 20, horizontal: 16),
                                    ),
                                    onPressed: () => _onKeyTap(keyValue),
                                    child: Text(
                                      _isCaps
                                          ? keyValue.toUpperCase()
                                          : keyValue.toLowerCase(),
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
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: _toggleCaps,
                                  child: Text(
                                    'Caps',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: _isCaps
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _commonKeyColor,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: () => _onKeyTap(' '),
                                  child: Text('Space', style: _keyTextStyle),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: () {
                                    // Add Enter action if needed.
                                  },
                                  child: Text('Enter', style: _keyTextStyle),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 20, horizontal: 16),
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
