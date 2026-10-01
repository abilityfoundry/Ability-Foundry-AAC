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
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    if (widget.isSpeaking) _controller.forward();
  }

  @override
  void didUpdateWidget(covariant SpeakerButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSpeaking && !_controller.isAnimating) {
      _controller.forward();
    } else if (!widget.isSpeaking &&
        _controller.status == AnimationStatus.completed) {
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
    // Total touch target = iconSize + 16px padding
    final double totalSize = widget.iconSize + 16;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        splashColor: Colors.white24,
        highlightColor: Colors.white10,
        onTap: widget.isSpeaking ? null : widget.onPressed,
        child: Container(
          width: totalSize,
          height: totalSize,
          alignment: Alignment.center,
          child: IconTheme(
            data: IconThemeData(
              size: widget.iconSize,
              color: Colors.white,
            ),
            child: AnimatedIcon(
              icon: AnimatedIcons.play_pause,
              progress: _controller,
            ),
          ),
        ),
      ),
    );
  }
}
