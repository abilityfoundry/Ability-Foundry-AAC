// lib/aac/editable_open_board_aac_viewer.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/open_board_models.dart';
import 'package:xogo_ipad_aac/aac/editable_board_button.dart';
import 'package:auto_size_text/auto_size_text.dart';

Color parseCssColor(String? css) {
  if (css == null || css.isEmpty) {
    return const Color(0xFF574CD5);
  }
  final pattern = RegExp(r'(rgb|rgba)\((.*?)\)');
  final match = pattern.firstMatch(css.replaceAll(' ', ''));
  if (match == null) return const Color(0xFF574CD5);

  final type = match.group(1);
  final params = match.group(2);
  if (params == null) return const Color(0xFF574CD5);

  final parts = params.split(',');
  if (type == 'rgb' && parts.length == 3) {
    final r = int.tryParse(parts[0]) ?? 128;
    final g = int.tryParse(parts[1]) ?? 128;
    final b = int.tryParse(parts[2]) ?? 128;
    return Color.fromARGB(255, r, g, b);
  } else if (type == 'rgba' && parts.length == 4) {
    final r = int.tryParse(parts[0]) ?? 128;
    final g = int.tryParse(parts[1]) ?? 128;
    final b = int.tryParse(parts[2]) ?? 128;
    final alphaDouble = double.tryParse(parts[3]) ?? 1.0;
    final a = (alphaDouble * 255).clamp(0, 255).toInt();
    return Color.fromARGB(a, r, g, b);
  }

  return const Color(0xFF574CD5);
}

/// A viewer that shows an OpenBoard grid. Each “button” can either load
/// a sub-board or just insert text. If [isEditMode] is true, each cell
/// displays a larger “edit” icon in top-right. Tapping that icon calls [onEditTap]
/// with (buttonId, buttonLabel, iconAssetPath). Additionally, if a button has a
/// sub-board (btn.loadBoard != null), a red “+” badge appears in bottom-right.
class EditableOpenBoardAACViewer extends StatefulWidget {
  final String obfPath;
  final String folderPath;
  final void Function(String label) onButtonNoLoadBoard;
  final Color textColor;
  final void Function(Color) onTextColorChanged;

  /// If true, each cell overlays an edit‐icon (larger) in top‐right.
  final bool isEditMode;

  /// Called when the user taps the pencil in edit mode. Provides:
  ///   * buttonId: the unique ID of the button in the JSON
  ///   * btnLabel: the label of that cell
  ///   * iconAssetPath: the full asset or file path to the icon
  final void Function(String buttonId, String btnLabel, String iconAssetPath) onEditTap;

  const EditableOpenBoardAACViewer({
    super.key,
    required this.obfPath,
    required this.folderPath,
    required this.onButtonNoLoadBoard,
    required this.textColor,
    required this.onTextColorChanged,
    required this.isEditMode,
    required this.onEditTap,
  });

  @override
  _EditableOpenBoardAACViewerState createState() =>
      _EditableOpenBoardAACViewerState();
}

class _EditableOpenBoardAACViewerState
    extends State<EditableOpenBoardAACViewer> {
  OpenBoard? _board;
  bool _isLoading = true;
  String? _error;
  late List<String> _boardStack;

  @override
  void initState() {
    super.initState();
    _boardStack = [widget.obfPath];
    _loadBoard(widget.obfPath);
  }

  Future<void> _loadBoard(String path) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final String jsonStr;
      if (path.startsWith('assets/')) {
        // Bundled asset (read-only)
        jsonStr = await DefaultAssetBundle.of(context).loadString(path);
      } else {
        // Imported board on disk: read from file system
        final file = File(path);
        if (!await file.exists()) {
          throw Exception('Board file not found at: $path');
        }
        jsonStr = await file.readAsString();
      }

      final data = json.decode(jsonStr) as Map<String, dynamic>;
      final board = OpenBoard.fromJson(data);
      setState(() {
        _board = board;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error loading board: $e';
        _isLoading = false;
      });
    }
  }

  void _openSubBoard(String subPath) {
    final newPath = '${widget.folderPath}/$subPath';
    _boardStack.add(newPath);
    _loadBoard(newPath);
  }

  void _goParent() {
    if (_boardStack.length > 1) {
      _boardStack.removeLast();
      _loadBoard(_boardStack.last);
    }
  }

  void _goRoot() {
    if (_boardStack.isNotEmpty) {
      final root = _boardStack.first;
      _boardStack = [root];
      _loadBoard(root);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
          child: Text(_error!, style: const TextStyle(color: Colors.red)));
    }
    if (_board == null) {
      return const Center(child: Text('No board found.'));
    }

    final board = _board!;
    final cols = board.grid.columns.toInt();
    final rows = board.grid.rows.toInt();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: Colors.black26,
          child: Row(
            children: [
              if (_boardStack.length > 1) ...[
                ElevatedButton(
                  onPressed: _goParent,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text('<'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _goRoot,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text('<<'),
                ),
              ],
              const SizedBox(width: 16),
              Text(
                board.name,
                style: const TextStyle(fontSize: 24, color: Colors.white),
              ),
              const Spacer(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              childAspectRatio: 1.0,
            ),
            itemCount: rows * cols,
            itemBuilder: (context, index) {
              final row = index ~/ cols;
              final col = index % cols;
              final btnId = board.grid.order[row][col];
              if (btnId == null) {
                return Container(
                  margin: const EdgeInsets.all(2),
                  color: Colors.grey.shade800,
                );
              }

              final btn = board.buttons.firstWhere(
                (b) => b.id == btnId,
                orElse: () => OpenBoardButton(id: '???', label: '???'),
              );
              final bgColor = parseCssColor(btn.backgroundColorString);
              final img = btn.imageId != null
                  ? board.images.firstWhere(
                      (i) => i.id == btn.imageId,
                      orElse: () => OpenBoardImage(id: '???'),
                    )
                  : null;

              // Determine if this button has a sub-board:
              final hasChild = btn.loadBoard?.path != null;

              // Construct the asset or file path for the icon:
              final isSvg =
                  (img?.path?.toLowerCase().endsWith('.svg') ?? false) ||
                      (img?.contentType?.contains('svg') ?? false);

              final iconAssetPath =
                  (img != null && img.path != null && img.path!.isNotEmpty)
                      ? '${widget.folderPath}/${img.path}'
                      : '';

              return Stack(
                children: [
                  EditableBoardButton(
                    label: btn.label,
                    backgroundColor: bgColor,
                    iconAssetPath: iconAssetPath,
                    isSvg: isSvg,
                    textColor: widget.textColor,
                    isEditMode: widget.isEditMode,
                    onTap: () {
                      if (btn.loadBoard?.path != null) {
                        _openSubBoard(btn.loadBoard!.path!);
                      } else {
                        widget.onButtonNoLoadBoard(btn.label);
                      }
                    },
                    onEditTap: () {
                      widget.onEditTap(btn.id, btn.label, iconAssetPath);
                    },
                  ),
                  if (hasChild)
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          '+',
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
