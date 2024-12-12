import 'package:flutter/material.dart';

class TopBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSpeak;
    final VoidCallback onSpeakOpenAI;
  final VoidCallback onDeleteOneChar;
  final VoidCallback onClearAll;
  final Future<void> Function() onPaste;
  final bool useSystemKeyboard;
  final double iconSize;
  final VoidCallback onHome; // New callback for home button

  const TopBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSpeak,
    required this.onSpeakOpenAI,
    required this.onDeleteOneChar,
    required this.onClearAll,
    required this.onPaste,
    this.useSystemKeyboard = false,
    this.iconSize = 40,
    required this.onHome, // required onHome
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.home, color: Colors.white, size: iconSize),
          onPressed: onHome,
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: Icon(Icons.paste, color: Colors.white, size: iconSize),
          onPressed: onPaste,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            focusNode: focusNode,
            controller: controller,
            keyboardType: useSystemKeyboard ? TextInputType.text : TextInputType.none,
            readOnly: !useSystemKeyboard,
            style: const TextStyle(color: Colors.white, fontSize: 30),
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
        IconButton(
          icon: Icon(Icons.volume_up, color: Colors.white, size: iconSize),
          onPressed: onSpeak,
        ),
                IconButton(
          icon: Icon(Icons.volume_up, color: Colors.white, size: iconSize),
          onPressed: onSpeakOpenAI,
        ),
        IconButton(
          icon: Icon(Icons.backspace, color: Colors.white, size: iconSize),
          onPressed: onDeleteOneChar,
        ),
        IconButton(
          icon: Icon(Icons.delete_sweep, color: Colors.white, size: iconSize),
          onPressed: onClearAll,
        ),
      ],
    );
  }
}
