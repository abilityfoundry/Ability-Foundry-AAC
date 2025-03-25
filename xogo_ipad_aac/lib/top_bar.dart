import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:xogo_ipad_aac/speaker_button.dart';
import 'package:xogo_ipad_aac/firestore_service.dart';
import 'package:xogo_ipad_aac/voice_input_button.dart'; // Ensure correct import path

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
  final bool isSpeaking; // New parameter

  // Create an instance of FirestoreService
  final firestoreService = FirestoreService();

  TopBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSpeak,
    required this.onSpeakOpenAI,
    required this.onDeleteOneChar,
    required this.onClearAll,
    required this.onPaste,
    required this.isSpeaking,
    this.useSystemKeyboard = false,
    this.iconSize = 40,
    required this.onHome,
  });

  Future<void> _sendTask() async {
    if (controller.text.isNotEmpty) {
      // Check if the user is logged in
      if (FirebaseAuth.instance.currentUser != null) {
        try {
          await firestoreService.addTaskForClient(
            FirebaseAuth.instance.currentUser!.uid,
            '', // category empty
            controller.text, // task is what's in the text field
            '', // notes empty
          );
          // Clear the text field after adding the task
          controller.clear();
        } catch (e) {
          print('Error adding task: $e');
        }
      } else {
        print('User not logged in, cannot add task.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Adjust padding values as needed
      padding: const EdgeInsets.all(15.0),
      child: Row(
        children: [
          Container(
            width: 60, // adjust size to your preference
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF574CD5), // purple background
              borderRadius: BorderRadius.circular(12), // rounded corners
              boxShadow: [
                BoxShadow(
                  color: Colors.black26, // subtle shadow
                  offset: const Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(Icons.home, color: Colors.white, size: 30),
              onPressed: onHome,
            ),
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
              keyboardType:
                  useSystemKeyboard ? TextInputType.text : TextInputType.none,
              readOnly: !useSystemKeyboard,
              style: const TextStyle(color: Colors.white, fontSize: 30),
              cursorColor: Colors.white,
              decoration: InputDecoration(
                hintText: "How are you doing ?",
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.black45,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SpeakerButton(
            isSpeaking: isSpeaking,
            onPressed: onSpeak,
            iconSize: iconSize,
          ),
          // IconButton(
          //   icon: Icon(Icons.volume_up, color: Colors.white, size: iconSize),
          //   onPressed: onSpeakOpenAI,
          // ),
          VoiceInputButton(
            onTranscribed: (text) {
              // Append the recognized text or set it
              controller.text = text;
            },
          ),
          IconButton(
            icon: Icon(Icons.backspace, color: Colors.white, size: iconSize),
            onPressed: onDeleteOneChar,
          ),
          IconButton(
            icon: Icon(Icons.delete_sweep, color: Colors.white, size: iconSize),
            onPressed: onClearAll,
          ),
          // The new send button
          IconButton(
            icon: Icon(Icons.send, color: Colors.white, size: iconSize),
            onPressed: _sendTask,
          ),
        ],
      ),
    );
  }
}
