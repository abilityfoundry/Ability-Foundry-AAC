// lib/homepage.dart

import 'dart:async';
import 'dart:io';

import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xogo_ipad_aac/aac/import_board.dart';
import 'package:xogo_ipad_aac/aac/editable_open_board_aac_viewer.dart';
import 'package:xogo_ipad_aac/aac/navigation_item.dart';
import 'package:xogo_ipad_aac/aac/xogo_aac_board_service.dart';
import 'package:xogo_ipad_aac/aac/editable_builtin_board_service.dart';
import 'package:xogo_ipad_aac/edit_mode_sheet.dart';
import 'package:xogo_ipad_aac/add_new_button_sheet.dart';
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

  // board selection - will be updated after navigation loads
  String _selectedBoardPath = 'assets/xogo_aac_board/food_drinks.obf';
  String _selectedFolderPath = 'assets/xogo_aac_board';
  NavigationItem? _selectedNavItem;
  
  // navigation items
  List<NavigationItem> _builtInNavItems = [];
  List<BoardImportResult> _importedBoards = [];
  bool _navigationLoaded = false;

  // edit-mode flag
  bool _isEditMode = false;

  // text-color picked via settings
  Color _selectedTextColor = Colors.black;

  // keyboard preference
  bool _useSystemKeyboard = false;
  int _keyboardToggleCounter = 0;

  // microphone preference
  bool _showMicrophone = true;
  int _microphoneToggleCounter = 0;

  // suggestions
  final defaultSuggestions = [
    "I'm hungry",
    "I'm thirsty",
    "I want to take a break",
    "Yes!",
    "No"
  ];

  // Removed _boardPaths - now using dynamic navigation from XogoAACBoardService

  // ← Add this “version” counter:
  // GlobalKey to access the board viewer for refresh
  final GlobalKey<EditableOpenBoardAACViewerState> _boardViewerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadNavigation();
    _loadImportedBoards();
    _loadKeyboardPreference();
    _loadMicrophonePreference();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  /// Reset the built-in board to its original state
  Future<void> _resetBuiltinBoard() async {
    try {
      debugPrint('🔄 Resetting built-in board...');
      
      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reset Built-in Board'),
          content: const Text('This will reset the built-in board to its original state and you will lose any custom changes. Are you sure?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reset'),
            ),
          ],
        ),
      );
      
      if (confirmed != true) return;
      
      // Reset the built-in board
      final success = await EditableBuiltinBoardService.resetBuiltinBoard();
      
      if (success) {
        debugPrint('✅ Built-in board reset successfully');
        
        // Reload navigation to get fresh copy from assets
        await _loadNavigation();
        
        // If currently viewing a built-in board, refresh the viewer
        if (_selectedNavItem?.isBuiltIn == true) {
          _boardViewerKey.currentState?.refreshCurrentBoard();
        }
        
        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Built-in board has been reset to original state'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        debugPrint('❌ Failed to reset built-in board');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to reset built-in board'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      
    } catch (e) {
      debugPrint('❌ Error resetting built-in board: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error resetting built-in board'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Load navigation items from EditableBuiltinBoardService (with fallback to XogoAACBoardService)
  Future<void> _loadNavigation() async {
    try {
      debugPrint('🔄 Loading editable built-in navigation items...');
      final navItems = await EditableBuiltinBoardService.loadEditableNavigationItems();
      
      setState(() {
        _builtInNavItems = navItems;
        _navigationLoaded = true;
        
        // Auto-select the first navigation item if none selected
        if (_selectedNavItem == null && navItems.isNotEmpty) {
          _selectedNavItem = navItems.first;
          _selectedBoardPath = navItems.first.boardPath;
          _selectedFolderPath = navItems.first.folderPath;
        }
      });
      
      debugPrint('✅ Loaded ${navItems.length} navigation items');
    } catch (e) {
      debugPrint('❌ Error loading navigation: $e');
      // Set fallback navigation
      setState(() {
        _builtInNavItems = [];
        _navigationLoaded = true;
      });
    }
  }

  /// Load imported boards from storage
  Future<void> _loadImportedBoards() async {
    try {
      debugPrint('🔄 Loading imported boards...');
      final boards = await BoardImporter.getImportedBoards();
      debugPrint('🔄 Loaded ${boards.length} imported boards');
      setState(() {
        _importedBoards = boards;
      });
    } catch (e) {
      debugPrint('❌ Error loading imported boards: $e');
      // Continue with empty list rather than crashing
      setState(() {
        _importedBoards = [];
      });
    }
  }

  /// Load keyboard preference from storage
  Future<void> _loadKeyboardPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final useSystemKeyboard = prefs.getBool('useSystemKeyboard') ?? false;
      setState(() {
        _useSystemKeyboard = useSystemKeyboard;
      });
      debugPrint('🔄 Loaded keyboard preference: $_useSystemKeyboard');
    } catch (e) {
      debugPrint('❌ Error loading keyboard preference: $e');
    }
  }

  /// Load microphone preference from storage
  Future<void> _loadMicrophonePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final showMicrophone = prefs.getBool('showMicrophone') ?? true;
      setState(() {
        _showMicrophone = showMicrophone;
      });
      debugPrint('🔄 Loaded microphone preference: $_showMicrophone');
    } catch (e) {
      debugPrint('❌ Error loading microphone preference: $e');
    }
  }

  /// Save keyboard preference to storage
  Future<void> _saveKeyboardPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('useSystemKeyboard', _useSystemKeyboard);
      debugPrint('💾 Saved keyboard preference: $_useSystemKeyboard');
    } catch (e) {
      debugPrint('❌ Error saving keyboard preference: $e');
    }
  }

  /// Save microphone preference to storage
  Future<void> _saveMicrophonePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('showMicrophone', _showMicrophone);
      debugPrint('💾 Saved microphone preference: $_showMicrophone');
    } catch (e) {
      debugPrint('❌ Error saving microphone preference: $e');
    }
  }

  /// Toggle keyboard preference
  void _toggleKeyboardPreference(bool useSystemKeyboard) {
    debugPrint('🎹 Toggling keyboard mode to: ${useSystemKeyboard ? "native" : "custom"}');
    
    // Clear focus to reset text field state completely
    _focusNode.unfocus();
    
    // Hide any existing keyboards
    if (mounted) {
      FocusScope.of(context).unfocus();
    }
    
    // Immediately update state and save preference
    setState(() {
      _useSystemKeyboard = useSystemKeyboard;
      _keyboardToggleCounter++; // Force widget rebuild by changing key
    });
    _saveKeyboardPreference();
    
    // Reset focus node state after mode change
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Ensure focus node is in a clean state
        _focusNode.unfocus();
        
        if (useSystemKeyboard) {
          debugPrint('🎹 Preparing focus node for native keyboard');
          // For native mode, ensure the focus node can accept focus
          Future.delayed(const Duration(milliseconds: 100), () {
            if (mounted && _useSystemKeyboard) {
              _focusNode.canRequestFocus = true;
              debugPrint('🎹 Focus node ready for native keyboard');
            }
          });
        } else {
          debugPrint('🎹 Configured for custom keyboard mode');
        }
      }
    });
  }

  /// Toggle microphone preference
  void _toggleMicrophonePreference(bool showMicrophone) {
    debugPrint('🎤 Toggling microphone visibility to: ${showMicrophone ? "visible" : "hidden"}');
    
    // Immediately update state and save preference
    setState(() {
      _showMicrophone = showMicrophone;
      _microphoneToggleCounter++; // Force widget rebuild by changing key
    });
    _saveMicrophonePreference();
  }

  /// Delete an imported board
  Future<void> _deleteImportedBoard(String boardId, String boardName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.black87,
        title: const Text('Delete Board', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete "$boardName"? This action cannot be undone.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await BoardImporter.deleteImportedBoard(boardId);
      if (success) {
        await _loadImportedBoards();
        
        // If the deleted board was selected, switch to first built-in navigation item
        if (_selectedNavItem != null && !_selectedNavItem!.isBuiltIn && 
            _selectedNavItem!.label == boardName) {
          setState(() {
            if (_builtInNavItems.isNotEmpty) {
              _selectedNavItem = _builtInNavItems.first;
              _selectedFolderPath = _builtInNavItems.first.folderPath;
              _selectedBoardPath = _builtInNavItems.first.boardPath;
            }
          });
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted "$boardName"'),
            backgroundColor: Colors.orange,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete board'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
    debugPrint("File exists: $exists, size: $size bytes, path: ${speechFile.path}");
    if (!exists || size == 0) {
      debugPrint("Audio file not created properly.");
      return;
    }
    final player = AudioPlayer();
    player.playerStateStream.listen((playerState) async {
      if (playerState.processingState == ProcessingState.completed) {
        await player.stop();
        await player.dispose();
        if (await speechFile.exists()) {
          await speechFile.delete();
          debugPrint("File deleted after playback.");
        }
      }
    });
    bool fileSetSuccessfully = false;
    try {
      await player.setFilePath(speechFile.path);
      fileSetSuccessfully = true;
    } catch (e) {
      debugPrint("setFilePath failed: $e");
    }
    if (fileSetSuccessfully) {
      await player.play();
    }
  }

  void _deleteOneCharacter() {
    final text = _controller.text;
    final selection = _controller.selection;
    
    if (text.isEmpty) return;
    
    // If there's a selection, delete the selected text
    if (!selection.isCollapsed) {
      final newText = text.replaceRange(selection.start, selection.end, '');
      _controller.text = newText;
      _controller.selection = TextSelection.collapsed(offset: selection.start);
    }
    // If no selection, delete one character before cursor (or at end if no cursor position)
    else {
      final cursorPos = selection.baseOffset;
      if (cursorPos > 0) {
        // Delete character before cursor
        final newText = text.replaceRange(cursorPos - 1, cursorPos, '');
        _controller.text = newText;
        _controller.selection = TextSelection.collapsed(offset: cursorPos - 1);
      } else {
        // Cursor at beginning, delete last character
        _controller.text = text.substring(0, text.length - 1);
        _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
      }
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
            initialUseSystemKeyboard: _useSystemKeyboard,
            onKeyboardToggle: _toggleKeyboardPreference,
          );
        },
      ),
    );
  }

  Future<void> _importNewBoard() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        backgroundColor: Colors.black87,
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Text("Importing board...", style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );

    try {
      debugPrint('🚀 Starting board import...');
      
      // Add timeout to prevent hanging forever
      final res = await BoardImporter.importBoard(context).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          debugPrint('⏰ Import timed out after 30 seconds');
          return null;
        },
      );
      
      debugPrint('🎯 Import method returned: ${res != null ? "success" : "null/failed"}');
      
      if (!mounted) return;
      Navigator.pop(context); // dismiss dialog

      if (res != null) {
        debugPrint('🔄 Refreshing imported boards list...');
        // Refresh imported boards list
        await _loadImportedBoards();
        
        debugPrint('🎯 Auto-selecting newly imported board: ${res.name}');
        // Auto-select the newly imported board
        setState(() {
          _selectedNavItem = NavigationItem(
            id: res.id,
            label: res.name,
            boardPath: res.obfPath,
            folderPath: res.folderPath,
            isBuiltIn: false,
          );
          _selectedFolderPath = res.folderPath;
          _selectedBoardPath = res.obfPath;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully imported "${res.name}"'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        debugPrint('❌ Import failed or was cancelled');
        // Don't show error message for user cancellation - silent fail
      }
    } catch (e) {
      debugPrint('💥 Import error: $e');
      if (!mounted) return;
      Navigator.pop(context); // dismiss dialog
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Import error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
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

  IconData _getIconForNavigationItem(NavigationItem item) {
    if (item.isBuiltIn) {
      // Use XogoAACBoardService to get appropriate icon
      return XogoAACBoardService.getIconForNavigationItem(item);
    } else {
      // Imported board
      return FontAwesomeIcons.fileImport;
    }
  }

  /// Display the actual icon from OBF file or fallback to hardcoded icon
  Widget _buildNavigationIcon(NavigationItem item) {
    // If item has an iconPath from OBF file, use it
    if (item.iconPath != null && item.iconPath!.isNotEmpty) {
      final file = File(item.iconPath!);
      if (file.existsSync()) {
        if (item.iconPath!.toLowerCase().endsWith('.svg')) {
          try {
            return SvgPicture.file(
              file,
              width: 20,
              height: 20,
              colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              placeholderBuilder: (_) => Icon(_getIconForNavigationItem(item), size: 20),
            );
          } catch (e) {
            debugPrint('⚠️ Error loading SVG icon ${item.iconPath}: $e');
          }
        } else {
          try {
            return Image.file(
              file,
              width: 20,
              height: 20,
              fit: BoxFit.contain,
              color: Colors.white,
              errorBuilder: (_, __, ___) => Icon(_getIconForNavigationItem(item), size: 20),
            );
          } catch (e) {
            debugPrint('⚠️ Error loading image icon ${item.iconPath}: $e');
          }
        }
      }
    }

    // Fallback to hardcoded icon
    return Icon(_getIconForNavigationItem(item), size: 20);
  }

  IconData _getIconForImportedBoard(BoardImportResult board) {
    return FontAwesomeIcons.fileImport;
  }

  void _onNavItemTap(NavigationItem item) {
    setState(() {
      _selectedNavItem = item;
      _selectedFolderPath = item.folderPath;
      _selectedBoardPath = item.boardPath;
      // Board will automatically reload with new path
    });
  }

  void _onImportedBoardTap(BoardImportResult board) {
    setState(() {
      _selectedNavItem = NavigationItem(
        id: board.id,
        label: board.name,
        boardPath: board.obfPath,
        folderPath: board.folderPath,
        isBuiltIn: false,
      );
      _selectedFolderPath = board.folderPath;
      _selectedBoardPath = board.obfPath;
      // Board will automatically reload with new path
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF221F41),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: GestureDetector(
          onTap: () {
            // Dismiss keyboard when tapping outside the text field
            if (_useSystemKeyboard && _focusNode.hasFocus) {
              _focusNode.unfocus();
              FocusScope.of(context).unfocus();
            }
          },
          child: Column(
          children: [
            // Top bar…
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TopBar(
                key: ValueKey('top_bar_${_useSystemKeyboard}_${_keyboardToggleCounter}_${_showMicrophone}_$_microphoneToggleCounter'),
                controller: _controller,
                focusNode: _focusNode,
                onSpeak: _speakText,
                onSpeakOpenAI: _speakTextOpenAI,
                onDeleteOneChar: _deleteOneCharacter,
                onClearAll: _clearAll,
                onPaste: _pasteFromClipboard,
                onHome: () => {},
                isSpeaking: _isSpeaking,
                onOpenCustomKeyboard: _openKeyboardPage,
                useSystemKeyboard: _useSystemKeyboard,
                showMicrophone: _showMicrophone,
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
                                // Built-in navigation items (dynamic from xogo_aac_board)
                                if (_navigationLoaded) ...[
                                  ..._builtInNavItems.map((item) => _builtInNavButton(item)),
                                ] else
                                  const CircularProgressIndicator(),
                                
                                // Settings button
                                SettingsButton(
                                  key: ValueKey('settings_${_useSystemKeyboard}_${_keyboardToggleCounter}_${_showMicrophone}_$_microphoneToggleCounter'),
                                  onImport: _importNewBoard,
                                  onToggleEditMode: _toggleEditMode,
                                  onTextColor: _chooseTextColor,
                                  onResetBuiltinBoard: _resetBuiltinBoard,
                                  useSystemKeyboard: _useSystemKeyboard,
                                  onKeyboardToggle: _toggleKeyboardPreference,
                                  showMicrophone: _showMicrophone,
                                  onMicrophoneToggle: _toggleMicrophonePreference,
                                ),
                                
                                // Imported boards (dynamically generated)
                                ..._importedBoards.map((board) => _importedBoardNavButton(board)),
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
                                // 1) Show the edit sheet, await its result
                                final result = await showGeneralDialog<dynamic>(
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
                                              onSaved: () async {
                                                // Refresh the board when changes are saved
                                                await Future.delayed(const Duration(milliseconds: 100));
                                                _boardViewerKey.currentState?.refreshCurrentBoard();
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );

                                // 2) Handle the result
                                if (result == 'exitEditMode') {
                                  // Exit edit mode without saving changes
                                  setState(() => _isEditMode = false);
                                } else if (result == true) {
                                  // Legacy fallback - refresh board if needed
                                  await Future.delayed(const Duration(milliseconds: 100));
                                  _boardViewerKey.currentState?.refreshCurrentBoard();
                                }
                              },
                              onAddNewTap: (currentBoardPath) async {
                                // Show the add new button sheet
                                final added = await showGeneralDialog<bool>(
                                  context: context,
                                  barrierColor: Colors.black54,
                                  transitionDuration: const Duration(milliseconds: 200),
                                  pageBuilder: (ctx, anim1, anim2) {
                                    final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
                                    return AnimatedPadding(
                                      padding: EdgeInsets.only(bottom: bottomInset),
                                      duration: const Duration(milliseconds: 150),
                                      curve: Curves.easeOut,
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: FractionallySizedBox(
                                          widthFactor: 1.0,
                                          heightFactor: 0.7,
                                          child: Material(
                                            color: Colors.transparent,
                                            child: AddNewButtonSheet(
                                              obfPath: currentBoardPath,
                                              folderPath: _selectedFolderPath,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );

                                // If a button was added, refresh the current board
                                if (added == true) {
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
      ),
    );
  }

  /// Edit a navigation item (opens EditModeSheet for the nav button)
  Future<void> _editNavItem(NavigationItem item) async {
    try {
      // The main menu file contains the navigation buttons
      final mainMenuPath = '${item.folderPath}/main_menu.obf';
      
      debugPrint('📝 Editing navigation item: ${item.label} (ID: ${item.id})');
      debugPrint('📁 Main menu path: $mainMenuPath');
      
      // Show the edit sheet for the navigation button
      final result = await showGeneralDialog<dynamic>(
        context: context,
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (ctx, anim1, anim2) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return AnimatedPadding(
            padding: EdgeInsets.only(bottom: bottomInset),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: 1.0,
                heightFactor: 0.6,
                child: Material(
                  color: Colors.transparent,
                  child: EditModeSheet(
                    initialName: item.label,
                    initialIconPath: item.iconPath ?? '',
                    obfPath: mainMenuPath,
                    buttonId: item.id,
                    folderPath: item.folderPath,
                    onSaved: () async {
                      // Refresh navigation when changes are saved
                      await Future.delayed(const Duration(milliseconds: 100));
                      await _loadNavigation();
                      
                      // Update selected nav item if it was the one being edited
                      if (_selectedNavItem?.id == item.id) {
                        final updatedItem = _builtInNavItems.firstWhere(
                          (navItem) => navItem.id == item.id,
                          orElse: () => item,
                        );
                        setState(() {
                          _selectedNavItem = updatedItem;
                          _selectedFolderPath = updatedItem.folderPath;
                          _selectedBoardPath = updatedItem.boardPath;
                        });
                      }
                    },
                  ),
                ),
              ),
            ),
          );
        },
      );

      // Handle the result
      if (result == 'exitEditMode') {
        // Exit edit mode without saving changes
        setState(() => _isEditMode = false);
      } else if (result == true) {
        debugPrint('🔄 Navigation item edited, reloading navigation...');
        // Small delay to ensure file operations complete before refresh
        await Future.delayed(const Duration(milliseconds: 100));
        await _loadNavigation();
        
        // Update selected nav item if it was the one being edited
        if (_selectedNavItem?.id == item.id) {
          // Find the updated navigation item
          final updatedItem = _builtInNavItems.firstWhere(
            (navItem) => navItem.id == item.id,
            orElse: () => item, // fallback to original if not found
          );
          setState(() {
            _selectedNavItem = updatedItem;
            _selectedFolderPath = updatedItem.folderPath;
            _selectedBoardPath = updatedItem.boardPath;
          });
        }
        
        debugPrint('✅ Navigation reloaded after editing');
      }
      
    } catch (e) {
      debugPrint('❌ Error editing navigation item: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error editing navigation item: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Edit an imported board navigation item (opens EditModeSheet for the imported board's root button)
  Future<void> _editImportedBoard(BoardImportResult board) async {
    try {
      debugPrint('📝 Editing imported board: ${board.name} (ID: ${board.id})');
      debugPrint('📁 Board file path: ${board.obfPath}');
      
      // For imported boards, we edit the root .obf file directly
      // The button ID should be the board ID or a main/root button
      String buttonId = board.id;
      
      // Try to determine the icon path - we don't have it readily available for imported boards
      // We'll let the EditModeSheet load the current icon from the board file
      const String initialIconPath = ''; // Will be loaded from the board file
      
      // Show the edit sheet for the imported board
      final result = await showGeneralDialog<dynamic>(
        context: context,
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (ctx, anim1, anim2) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return AnimatedPadding(
            padding: EdgeInsets.only(bottom: bottomInset),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: 1.0,
                heightFactor: 0.6,
                child: Material(
                  color: Colors.transparent,
                  child: EditModeSheet(
                    initialName: board.name,
                    initialIconPath: initialIconPath,
                    obfPath: board.obfPath,
                    buttonId: buttonId,
                    onSaved: () async {
                      // Refresh imported boards when changes are saved
                      await Future.delayed(const Duration(milliseconds: 100));
                      await _loadImportedBoards();
                    },
                  ),
                ),
              ),
            ),
          );
        },
      );

      // Handle the result
      if (result == 'exitEditMode') {
        // Exit edit mode without saving changes
        setState(() => _isEditMode = false);
      } else if (result == true) {
        debugPrint('🔄 Imported board edited, reloading imported boards...');
        // Small delay to ensure file operations complete before refresh
        await Future.delayed(const Duration(milliseconds: 100));
        await _loadImportedBoards();
        
        debugPrint('✅ Imported boards reloaded after editing');
      }
      
    } catch (e) {
      debugPrint('❌ Error editing imported board: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error editing imported board: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _builtInNavButton(NavigationItem item) {
    final selected = _selectedNavItem?.id == item.id;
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
        onPressed: () => _onNavItemTap(item),
        child: Row(
          children: [
            _buildNavigationIcon(item),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  item.label,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                  maxLines: 1,
                ),
              ),
            ),
            // Edit icon in edit mode - only this icon is clickable for editing
            if (_isEditMode) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _editNavItem(item),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.orange, width: 1),
                  ),
                  child: const Icon(
                    Icons.edit,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _importedBoardNavButton(BoardImportResult board) {
    final selected = _selectedNavItem?.id == board.id && !(_selectedNavItem?.isBuiltIn ?? true);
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
        onPressed: () => _onImportedBoardTap(board),
        child: Row(
          children: [
            Icon(_getIconForImportedBoard(board), size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  board.name,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                  maxLines: 1,
                ),
              ),
            ),
            // Edit icon in edit mode - only this icon is clickable for editing
            if (_isEditMode) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _editImportedBoard(board),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.orange, width: 1),
                  ),
                  child: const Icon(
                    Icons.edit,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _deleteImportedBoard(board.id, board.name),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(
                  Icons.delete,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
