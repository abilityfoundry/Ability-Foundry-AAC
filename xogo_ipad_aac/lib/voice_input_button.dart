import 'dart:io';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:dart_openai/dart_openai.dart';
import 'package:path_provider/path_provider.dart';

/// A button with a microphone icon that, on long press, records user voice,
/// sends it to OpenAI Whisper for transcription, and returns the text.
class VoiceInputButton extends StatefulWidget {
  /// Called when transcription completes successfully,
  /// passing the recognized text.
  final void Function(String text) onTranscribed;

  const VoiceInputButton({Key? key, required this.onTranscribed})
      : super(key: key);

  @override
  State<VoiceInputButton> createState() => _VoiceInputButtonState();
}

class _VoiceInputButtonState extends State<VoiceInputButton> {
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _audioPath; // path to the recorded file

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: _startRecording, // Start when press is held
      onLongPressUp: _stopRecording, // Stop when released
      child: Container(
        padding: const EdgeInsets.all(8.0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _isRecording ? Colors.redAccent : Colors.transparent,
        ),
        child: const Icon(
          Icons.mic,
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }

  /// Start recording audio to a temporary file using 'record' plugin.
  Future<void> _startRecording() async {
    try {
      // Check permission
      if (await _audioRecorder.hasPermission()) {
        final tempDir = await getTemporaryDirectory();
        _audioPath = '${tempDir.path}/my_recording.m4a';

        // Start recording
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: _audioPath!,
        );

        setState(() => _isRecording = true);
        print('Recording started: $_audioPath');
      } else {
        print('No microphone permission.');
      }
    } catch (e) {
      print('Error starting recording: $e');
    }
  }

  /// Stop recording and send file to OpenAI Whisper for transcription.
  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    try {
      final path = await _audioRecorder.stop();
      print('Recording stopped: $path');

      setState(() => _isRecording = false);

      if (path != null) {
        final audioFile = File(path);

        if (audioFile.existsSync()) {
          // Create transcription
          final transcription = await OpenAI.instance.audio.createTranscription(
            file: await loadOpenAIFile(audioFile.path),
            model: "whisper-1",
            responseFormat: OpenAIAudioResponseFormat.json,
          );

          // This is the recognized text
          final recognizedText =
              (transcription as OpenAITranscriptionModel).text;
          print("Transcribed text: $recognizedText");

          // Pass it back to the parent
          widget.onTranscribed(recognizedText);

          // Delete the recording file after transcription
          try {
            await audioFile.delete();
            print('Recording file deleted: $path');
          } catch (deleteError) {
            print('Error deleting recording file: $deleteError');
          }
        } else {
          print('Audio file not found at $path');
        }
      }
    } catch (e) {
      print('Error stopping recording or transcribing: $e');
    }
  }
}
