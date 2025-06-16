// lib/homepage.dart

import 'dart:async';
import 'dart:io';

import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'package:xogo_ipad_aac/aac/import_board.dart';
import 'package:xogo_ipad_aac/aac/editable_open_board_aac_viewer.dart';
import 'package:xogo_ipad_aac/edit_mode_sheet.dart';
import 'package:xogo_ipad_aac/keyboard_page/custom_keyboard_page.dart';
import 'package:xogo_ipad_aac/login_window.dart';
import 'package:xogo_ipad_aac/settings_button.dart';
import 'package:xogo_ipad_aac/suggestions_section.dart';
import 'top_bar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // text + TTS
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _flutterTts = FlutterTts();
  bool _isSpeaking = false;

  // board selection
  String _selectedBoardPath = 'assets/boards/food_drinks.obf';
  String _selectedFolderPath = 'assets/boards';
  String? _selectedNavLabel = 'Food & Drink';
  BoardImportResult? _lastImport;

  // edit-mode flag
  bool _isEditMode = false;

  // text-color picked via settings
  Color _selectedTextColor = Colors.white;

  // suggestions
  final defaultSuggestions = [
    "I'm hungry",
    "I'm thirsty",
    "I want to take a break",
    "Yes!",
    "No"
  ];

  final Map<String, String> _boardPaths = {
    'Food & Drink': 'assets/boards/food_drinks.obf',
    'Medication': 'assets/boards/medication.obf',
    'Play': 'assets/boards/play.obf',
    'Personal Care': 'assets/boards/personal_care.obf',
    'Imported': 'assets/boards/import.obf',
  };

  // ← Add this “version” counter:
  // GlobalKey to access the board viewer for refresh
  final GlobalKey<EditableOpenBoardAACViewerState> _boardViewerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _initTts();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  Future<void> _initTts() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
    await _flutterTts.awaitSpeakCompletion(true);

    _flutterTts.setStartHandler(() => setState(() => _isSpeaking = true));
    _flutterTts.setCompletionHandler(() => setState(() => _isSpeaking = false));
    _flutterTts.setErrorHandler((_) => setState(() => _isSpeaking = false));
  }

  Future<void> _speakText() async {
    final txt = _controller.text;
    if (txt.isNotEmpty && !_isSpeaking) {
      await _flutterTts.speak(txt);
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
    final exists = await speechFile.exists();
    final size = exists ? await speechFile.length() : 0;
    print("File exists: $exists, size: $size bytes, path: ${speechFile.path}");
    if (!exists || size == 0) {
      print("Audio file not created properly.");
      return;
    }
    final player = AudioPlayer();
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
      await player.setFilePath(speechFile.path);
      fileSetSuccessfully = true;
    } catch (e) {
      print("setFilePath failed: $e");
    }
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

  void _clearAll() {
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
    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) {
          return CustomKeyboardPage(
            controller: _controller,
            focusNode: _focusNode,
            flutterTts: _flutterTts,
            speakText: _speakText,
            speakTextOpenAI: _speakTextOpenAI,
            deleteOneChar: _deleteOneCharacter,
            clearAllChars: _clearAll,
            pasteFromClipboard: _pasteFromClipboard,
            onHome: () {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
            isSpeaking: _isSpeaking,
          );
        },
      ),
    );
  }

  void _importNewBoard() {
    BoardImporter.importBoard(context).then((res) {
      if (res != null) {
        setState(() {
          _lastImport = res;
          _selectedNavLabel = 'Imported';
          _selectedFolderPath = res.folderPath;
          _selectedBoardPath = res.obfPath;
          // Board will automatically reload with new path
        });
      }
    });
  }

  /// Toggle “edit mode” on/off.
  void _toggleEditMode() {
    setState(() {
      _isEditMode = !_isEditMode;
    });
  }

  Future<void> _chooseTextColor() async {
    final choices = {
      'Black': Colors.black,
      'White': Colors.white,
      'Red': Colors.red,
      'Blue': Colors.blue,
      'Green': Colors.green,
    };
    final chosen = await showDialog<Color>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose Text Color'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: choices.entries.map((e) {
            return ListTile(
              leading: CircleAvatar(backgroundColor: e.value),
              title: Text(e.key),
              onTap: () => Navigator.pop(ctx, e.value),
            );
          }).toList(),
        ),
      ),
    );
    if (chosen != null) {
      setState(() => _selectedTextColor = chosen);
    }
  }

  IconData _getIconForLabel(String label) {
    switch (label) {
      case 'Food & Drink':
        return FontAwesomeIcons.utensils;
      case 'Medication':
        return FontAwesomeIcons.pills;
      case 'Play':
        return FontAwesomeIcons.gamepad;
      case 'Personal Care':
        return FontAwesomeIcons.shower;
      case 'Imported':
        return FontAwesomeIcons.fileImport;
      default:
        return Icons.circle;
    }
  }

  void _onNavTap(String label) {
    if (label == 'Imported') {
      if (_lastImport != null) {
        setState(() {
          _selectedNavLabel = 'Imported';
          _selectedFolderPath = _lastImport!.folderPath;
          _selectedBoardPath = _lastImport!.obfPath;
          // Board will automatically reload with new path
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No board imported yet. Use Settings → Import.'),
          ),
        );
      }
      return;
    }
    final path = _boardPaths[label]!;
    setState(() {
      _selectedNavLabel = label;
      _selectedFolderPath = 'assets/boards';
      _selectedBoardPath = path;
      // Board will automatically reload with new path
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF221F41),
      body: SafeArea(
        child: Column(
          children: [
            // Top bar…
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TopBar(
                controller: _controller,
                focusNode: _focusNode,
                onSpeak: _speakText,
                onSpeakOpenAI: _speakTextOpenAI,
                onDeleteOneChar: _deleteOneCharacter,
                onClearAll: _clearAll,
                onPaste: _pasteFromClipboard,
                onHome: () => {},
                isSpeaking: _isSpeaking,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15.0),
                child: Row(
                  children: [
                    // ← Left nav
                    Container(
                      width: 200,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView(
                              physics: const BouncingScrollPhysics(),
                              children: [
                                _navButton("Food & Drink"),
                                _navButton("Medication"),
                                _navButton("Play"),
                                _navButton("Personal Care"),
                                SettingsButton(
                                  onImport: _importNewBoard,
                                  onToggleEditMode: _toggleEditMode,
                                  onTextColor: _chooseTextColor,
                                ),
                                _navButton("Imported"),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Account
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 3, vertical: 4),
                            child: SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: const Color(0xFF574CD5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 20),
                                ),
                                onPressed: () => showDialog(
                                  context: context,
                                  builder: (_) => const AlertDialog(
                                    backgroundColor: Colors.black87,
                                    content: LoginWindow(),
                                  ),
                                ),
                                child: const Text(
                                  "Account",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                          // Keyboard
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 3, vertical: 4),
                            child: SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.green,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:  
                                        BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 20),
                                ),
                                onPressed: _openKeyboardPage,
                                child: const Text(
                                  "Keyboard",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // → Right side: suggestions + viewer
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Suggestions…
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: SuggestionsSection(
                              controller: _controller,
                              defaultSuggestions: defaultSuggestions,
                              onSuggestionSelected: (s) {
                                _controller.text = s;
                                _controller.selection =
                                    TextSelection.collapsed(offset: s.length);
                              },
                            ),
                          ),
                          const Divider(color: Colors.white54, thickness: 1),
                          // Board viewer with GlobalKey for direct access
                          Expanded(
                            child: EditableOpenBoardAACViewer(
                              key: _boardViewerKey,
                              obfPath: _selectedBoardPath,
                              folderPath: _selectedFolderPath,
                              onButtonNoLoadBoard: (label) {
                                _controller.text +=
                                    (_controller.text.isEmpty ? '' : ' ') +
                                        label;
                                _controller.selection = TextSelection.collapsed(
                                    offset: _controller.text.length);
                              },
                              textColor: _selectedTextColor,
                              onTextColorChanged: (_) {},
                              isEditMode: _isEditMode,
                              onEditTap:
                                  (buttonId, btnLabel, iconAssetPath, currentBoardPath) async {
                                // 1) Show the edit sheet, await its boolean result
                                final changed = await showGeneralDialog<bool>(
                                  context: context,
                                  barrierColor: Colors.black54,
                                  transitionDuration:
                                      const Duration(milliseconds: 200),
                                  pageBuilder: (ctx, anim1, anim2) {
                                    final bottomInset =
                                        MediaQuery.of(ctx).viewInsets.bottom;
                                    return AnimatedPadding(
                                      padding:
                                          EdgeInsets.only(bottom: bottomInset),
                                      duration:
                                          const Duration(milliseconds: 150),
                                      curve: Curves.easeOut,
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: FractionallySizedBox(
                                          widthFactor: 1.0,
                                          heightFactor: 0.6,
                                          child: Material(
                                            color: Colors.transparent,
                                            child: EditModeSheet(
                                              initialName: btnLabel,
                                              initialIconPath: iconAssetPath,
                                              obfPath: currentBoardPath,
                                              buttonId: buttonId,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );

                                // 2) If changes were made, refresh the current board without losing navigation
                                if (changed == true) {
                                  // Small delay to ensure file operations complete before refresh
                                  await Future.delayed(const Duration(milliseconds: 100));
                                  _boardViewerKey.currentState?.refreshCurrentBoard();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      );
  }

  Widget _navButton(String label) {
    final selected = _selectedNavLabel == label;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: selected ? const Color(0xFF574CD5) : Colors.black26,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(selected ? 20 : 8),
          ),
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        ),
        onPressed: () => _onNavTap(label),
        child: Row(
          children: [
            Icon(_getIconForLabel(label), size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
