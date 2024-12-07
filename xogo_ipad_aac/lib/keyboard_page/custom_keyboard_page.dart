import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomKeyboardPage extends StatefulWidget {
  const CustomKeyboardPage({super.key});

  @override
  _CustomKeyboardPageState createState() => _CustomKeyboardPageState();
}

class _CustomKeyboardPageState extends State<CustomKeyboardPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _showKeyboard = true; 
  bool _useSystemKeyboard = false; // Indicates if we are showing the system keyboard

  final Color _commonKeyColor = Colors.grey.shade600;
  final Color _functionalKeyColor = Colors.grey.shade800;

  final TextStyle _commonKeyTextStyle = const TextStyle(
    fontSize: 30,
  );

  final TextStyle _keyTextStyle = const TextStyle(
    fontSize: 20,
  );

  bool _isCaps = false; // default lower case

  // Example suggestions. You can customize these.
  final List<String> suggestions = [
    "How's going?",
    "How do you like it?",
    "You're welcome!",
    "Yes!",
    "No"
  ];

  // Example keyboard layout - each row is a list of strings
  final List<List<String>> keyboardLayout = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';'],
    ['Z', 'X', 'C', 'V', 'B', 'N', 'M', ',', '.', '/'],
  ];

  @override
  void initState() {
    super.initState();

    // Add a listener to detect when focus is lost (e.g., when system keyboard is closed)
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _useSystemKeyboard) {
        // User closed the system keyboard
        setState(() {
          _useSystemKeyboard = false;
          _showKeyboard = true; // Bring back custom keyboard
        });
      }
    });

    // Request focus so we can start typing immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  void _onKeyTap(String keyValue) {
    final insertedValue = _isCaps ? keyValue.toUpperCase() : keyValue.toLowerCase();
    final text = _controller.text;
    final selection = _controller.selection;
    final newText = text.replaceRange(
      selection.start,
      selection.end,
      insertedValue,
    );
    _controller.text = newText;
    // Move cursor forward after inserting
    final pos = selection.start + insertedValue.length;
    _controller.selection = TextSelection.collapsed(offset: pos);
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

    // Request focus again so system keyboard will appear
    FocusScope.of(context).requestFocus(_focusNode);
  }

  void _speakText() {
    final currentText = _controller.text;
    print("Speaking: $currentText");
    // TODO: Integrate text-to-speech if needed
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
    if (data != null && data.text != null && data.text!.isNotEmpty) {
      final text = _controller.text;
      final selection = _controller.selection;
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        data.text!,
      );
      _controller.text = newText;
      // Move cursor
      final pos = selection.start + data.text!.length;
      _controller.selection = TextSelection.collapsed(offset: pos);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          children: [
            // Top Row: Home icon, Paste button, Text Field, Speaker, Delete one, Delete all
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
                      // If using the system keyboard, allow a normal input type, else none
                      keyboardType: _useSystemKeyboard ? TextInputType.text : TextInputType.none,
                      readOnly: !_useSystemKeyboard,
                      style: const TextStyle(color: Colors.white),
                      cursorColor: Colors.white,
                      decoration: InputDecoration(
                        hintText: "How are you doing ?",
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.black45,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Speaker icon button (reads out loud)
                  IconButton(
                    icon: const Icon(Icons.volume_up, color: Colors.white),
                    onPressed: _speakText,
                  ),
                  // Delete one character
                  IconButton(
                    icon: const Icon(Icons.backspace, color: Colors.white),
                    onPressed: _deleteOneCharacter,
                  ),
                  // Delete all characters
                  IconButton(
                    icon: const Icon(Icons.delete_sweep, color: Colors.white),
                    onPressed: _clearAllCharacters,
                  ),
                ],
              ),
            ),

            // Suggestion row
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
                        child: Text(sugg),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Spacer to push the keyboard to the bottom
            Expanded(child: Container()),

            // Custom Keyboard Area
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
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          vertical:20, horizontal: 16),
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
                    // Bottom row: Caps | Space | Enter | Sys KB
                    Flexible(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            // Caps Button
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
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
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _commonKeyColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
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
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 20, horizontal: 16),
                                  ),
                                  onPressed: () {
                                    // Enter action if needed
                                  },
                                  child: Text('Enter', style: _keyTextStyle),
                                ),
                              ),
                            ),

                            // System Keyboard Button
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: _functionalKeyColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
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
