// lib/aac/editable_board_button.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A single AAC‐button cell. If [isEditMode] is true, a larger edit (pencil)
/// icon appears in the top‐right corner, on a semi‐transparent square background.
/// Tapping the main body calls [onTap], tapping the pencil calls [onEditTap].
class EditableBoardButton extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final String iconAssetPath; // may be either an "assets/…" path or a file path
  final bool isSvg;            // true if SVG, false if PNG/JPG
  final Color textColor;
  final bool isEditMode;

  /// Tapping anywhere (except the pencil) triggers [onTap]
  final VoidCallback onTap;

  /// Tapping the pencil (only shown when isEditMode) triggers [onEditTap]
  final VoidCallback onEditTap;

  /// Start long press (shows darkening after 1 second)
  final VoidCallback? onLongPressStart;

  /// Cancel long press (if released before drag starts)  
  final VoidCallback? onLongPressCancel;

  /// Update drag position during dragging
  final void Function(Offset)? onDragUpdate;

  /// End drag operation
  final VoidCallback? onDragEnd;

  const EditableBoardButton({
    Key? key,
    required this.label,
    required this.backgroundColor,
    required this.iconAssetPath,
    required this.isSvg,
    required this.textColor,
    required this.isEditMode,
    required this.onTap,
    required this.onEditTap,
    this.onLongPressStart,
    this.onLongPressCancel,
    this.onDragUpdate,
    this.onDragEnd,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPressStart: isEditMode && onLongPressStart != null 
          ? (details) => onLongPressStart!()
          : null,
      onLongPressCancel: isEditMode && onLongPressCancel != null
          ? () => onLongPressCancel!()
          : null,
      onLongPressMoveUpdate: isEditMode && onDragUpdate != null
          ? (details) => onDragUpdate!(details.globalPosition)
          : null,
      onLongPressEnd: isEditMode && onDragEnd != null
          ? (details) => onDragEnd!()
          : null,
      child: Card(
        color: backgroundColor,
        margin: const EdgeInsets.all(4),
        child: Stack(
          children: [
            // Main content: image + label
            LayoutBuilder(
              builder: (ctx, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;

                final rawImageSize = (w < h ? w : h) * 0.6;
                const maxImageSize = 120.0;
                final imageSize = rawImageSize < maxImageSize
                    ? rawImageSize
                    : maxImageSize;

                final remHeight = h - imageSize - 8;
                final rawFontSize = remHeight * 0.5;
                const maxFontSize = 24.0;
                final fontSize = rawFontSize < maxFontSize
                    ? rawFontSize
                    : maxFontSize;

                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: imageSize,
                        height: imageSize,
                        child: _buildImage(iconAssetPath, isSvg),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            color: textColor,
                            fontSize: fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // If in edit mode, display a larger pencil icon with a translucent square background
            if (isEditMode)
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () {
                    onEditTap();
                  },
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.black45,       // semi-transparent square
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.edit,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// If [path] is an absolute file path (exists on disk), load it from file.
  /// Otherwise assume it's an asset and call the normal asset loader.
  Widget _buildImage(String path, bool isSvg) {
    if (path.isEmpty) {
      return const Center(
        child: Icon(Icons.image_not_supported, size: 40, color: Colors.white),
      );
    }

    // Check for an actual file on disk:
    final file = File(path);
    if (file.existsSync()) {
      // Load from file system
      if (isSvg) {
        return SvgPicture.file(
          file,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          placeholderBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
        );
      } else {
        return Image.file(
          file,
          fit: BoxFit.contain,
          alignment: Alignment.center,
        );
      }
    }

    // Otherwise, fall back to bundled assets:
    if (isSvg) {
      return SvgPicture.asset(
        path,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        placeholderBuilder: (_) =>
            const Center(child: CircularProgressIndicator()),
      );
    } else {
      return Image.asset(
        path,
        fit: BoxFit.contain,
        alignment: Alignment.center,
      );
    }
  }
}
