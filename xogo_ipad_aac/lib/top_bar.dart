import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:xogo_ipad_aac/speaker_button.dart';
import 'package:xogo_ipad_aac/firestore_service.dart';
import 'package:xogo_ipad_aac/voice_input_button.dart';

class TopBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSpeak;
  final VoidCallback onSpeakOpenAI;
  final VoidCallback onDeleteOneChar;
  final VoidCallback onClearAll;
  final Future<void> Function() onPaste;
  final double iconSize;
  final VoidCallback onHome;
  final bool isSpeaking;
  final VoidCallback? onOpenCustomKeyboard;
  final bool useSystemKeyboard;

  final firestoreService = FirestoreService();

  TopBar({
    Key? key,
    required this.controller,
    required this.focusNode,
    required this.onSpeak,
    required this.onSpeakOpenAI,
    required this.onDeleteOneChar,
    required this.onClearAll,
    required this.onPaste,
    required this.isSpeaking,
    this.iconSize = 40,
    required this.onHome,
    this.onOpenCustomKeyboard,
    this.useSystemKeyboard = false,
  }) : super(key: key);

  Future<void> _sendTask() async {
    if (controller.text.isEmpty) return;
    if (FirebaseAuth.instance.currentUser == null) {
      debugPrint('User not logged in, cannot add task.');
      return;
    }
    try {
      await firestoreService.addTaskForClient(
        FirebaseAuth.instance.currentUser!.uid,
        '',
        controller.text,
        '',
      );
      controller.clear();
    } catch (e) {
      debugPrint('Error adding task: $e');
    }
  }

  Widget _rippleIcon({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      splashColor: Colors.white24,
      highlightColor: Colors.white10,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: Row(
        children: [
          // Home button with custom decoration + ripple
          Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF574CD5),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: Colors.black26, offset: Offset(0, 2), blurRadius: 4)
              ],
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              splashColor: Colors.white24,
              highlightColor: Colors.white10,
              onTap: onHome,
              child: SizedBox(
                width: 60,
                height: 60,
                child: Icon(Icons.home, color: Colors.white, size: 30),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Paste
          _rippleIcon(
            icon: Icons.paste,
            onTap: () async => await onPaste(),
          ),

          const SizedBox(width: 8),

          // Text field
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              readOnly: !useSystemKeyboard,
              keyboardType: useSystemKeyboard ? TextInputType.text : TextInputType.none,
              onTap: () {
                debugPrint('🎹 Text field tapped - useSystemKeyboard: $useSystemKeyboard');
                if (!useSystemKeyboard) {
                  // Custom keyboard mode - open custom keyboard
                  debugPrint('🎹 Opening custom keyboard');
                  if (onOpenCustomKeyboard != null) {
                    onOpenCustomKeyboard!();
                  }
                } else {
                  // Native keyboard mode - ensure proper focus for system keyboard
                  debugPrint('🎹 Attempting to show native keyboard');
                  debugPrint('🎹 Current focus state: ${focusNode.hasFocus}');
                  debugPrint('🎹 Can request focus: ${focusNode.canRequestFocus}');
                  
                  // First unfocus to clear any existing state
                  focusNode.unfocus();
                  // Then request focus to bring up native keyboard
                  Future.delayed(const Duration(milliseconds: 100), () {
                    debugPrint('🎹 Requesting focus for native keyboard');
                    focusNode.requestFocus();
                  });
                }
              },
              style: const TextStyle(color: Colors.white, fontSize: 30),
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

          // Speak
          SpeakerButton(
            isSpeaking: isSpeaking,
            onPressed: onSpeak,
            iconSize: iconSize,
          ),

          // Voice input
          VoiceInputButton(onTranscribed: (text) {
            controller.text = text;
          }),

          // Delete last char
          _rippleIcon(icon: Icons.backspace, onTap: onDeleteOneChar),

          // Clear all
          _rippleIcon(icon: Icons.delete_sweep, onTap: onClearAll),

          // Send
          _rippleIcon(icon: Icons.send, onTap: () async => await _sendTask()),
        ],
      ),
    );
  }
}
