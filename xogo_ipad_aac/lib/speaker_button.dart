import 'package:flutter/material.dart';

class SpeakerButton extends StatefulWidget {
  final bool isSpeaking;
  final VoidCallback onPressed;
  final double iconSize;

  const SpeakerButton({
    Key? key,
    required this.isSpeaking,
    required this.onPressed,
    required this.iconSize,
  }) : super(key: key);

  @override
  _SpeakerButtonState createState() => _SpeakerButtonState();
}

class _SpeakerButtonState extends State<SpeakerButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Set a duration that suits your desired animation speed.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    // If initially speaking, move the animation to the “playing” state.
    if (widget.isSpeaking) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant SpeakerButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When switching between speaking and not speaking,
    // animate the icon forward or in reverse.
    if (widget.isSpeaking && !_controller.isAnimating) {
      _controller.forward();
    } else if (!widget.isSpeaking && _controller.status == AnimationStatus.completed) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      iconSize: widget.iconSize,
      // Disable tapping when sound is playing.
      onPressed: widget.isSpeaking ? null : widget.onPressed,
      icon: AnimatedIcon(
        icon: AnimatedIcons.play_pause, // Choose an appropriate icon.
        progress: _controller,
        color: Colors.white,
      ),
    );
  }
}
