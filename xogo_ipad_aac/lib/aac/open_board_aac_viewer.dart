import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/open_board_models.dart';

// The color parser function from above
Color parseCssColor(String? css) {
  if (css == null || css.isEmpty) {
    return const Color(0xFF574CD5); // fallback
  }
  final pattern = RegExp(r'(rgb|rgba)\((.*?)\)');
  final match = pattern.firstMatch(css.replaceAll(' ', ''));
  if (match == null) {
    return const Color(0xFF574CD5);
  }
  final type = match.group(1); // "rgb" or "rgba"
  final params = match.group(2); // e.g. "255,255,170" or "200,255,255,0.2"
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

  return const Color(0xFF574CD5); // fallback
}

class OpenBoardAACViewer extends StatefulWidget {
  final String obfPath; // e.g. "assets/boards/main_menu.obf"
  final String folderPath; // e.g. "assets/boards"

  /// Callback for when a button with NO load_board is tapped.
  /// We want to add that label to the top text bar.
  final void Function(String label) onButtonNoLoadBoard;

  const OpenBoardAACViewer({
    super.key,
    required this.obfPath,
    required this.folderPath,
    required this.onButtonNoLoadBoard,
  });

  @override
  _OpenBoardAACViewerState createState() => _OpenBoardAACViewerState();
}

class _OpenBoardAACViewerState extends State<OpenBoardAACViewer> {
  OpenBoard? _board;
  bool _isLoading = true;
  String? _error;

  /// This will store the history of board paths.
  /// The first entry is widget.obfPath (the root).
  late List<String> _boardStack;

  @override
  void initState() {
    super.initState();
    _boardStack = [widget.obfPath];
    _loadBoard(widget.obfPath);
  }

  /// Load a board from a .obf file at the given path.
  Future<void> _loadBoard(String path) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final jsonStr = await DefaultAssetBundle.of(context).loadString(path);
      final data = json.decode(jsonStr) as Map<String, dynamic>;
      print("Loaded data from $path => $data");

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

  /// Called when a button has a "load_board" path.
  /// We'll push the new path onto `_boardStack` and reload.
  void _openSubBoard(String subPath) {
    final newBoardPath = '${widget.folderPath}/$subPath';
    // Add to history
    _boardStack.add(newBoardPath);
    _loadBoard(newBoardPath);
  }

  /// Return to the previously loaded board (one level up).
  void _goParent() {
    if (_boardStack.length > 1) {
      // Remove the current
      _boardStack.removeLast();
      // The new last is the parent
      final parentPath = _boardStack.last;
      _loadBoard(parentPath);
    }
  }

  /// Return to the root board (the first in the stack).
  void _goRoot() {
    if (_boardStack.isNotEmpty) {
      final rootPath = _boardStack.first;
      // Clear everything except the root.
      _boardStack = [rootPath];
      _loadBoard(rootPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: const TextStyle(color: Colors.red),
        ),
      );
    }
    if (_board == null) {
      return const Center(child: Text("No board found."));
    }

    final board = _board!;
    return Column(
      children: [
        /// Top row: "Parent" & "Root" buttons, plus board name
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: Colors.black26,
          child: Row(
            children: [
              /// Parent
              if (_boardStack.length > 1)
                ElevatedButton(
                  onPressed: _goParent,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text("Parent"),
                ),
              const SizedBox(width: 8),

              /// Root
              if (_boardStack.length > 1)
                ElevatedButton(
                  onPressed: _goRoot,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text("Root"),
                ),

              const SizedBox(width: 16),

              /// Board Name
              Text(
                board.name,
                style: const TextStyle(fontSize: 24, color: Colors.white),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        /// The board content
        Expanded(
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: board.grid.columns,
              childAspectRatio: 1.0,
            ),
            itemCount: board.grid.rows * board.grid.columns,
            itemBuilder: (context, index) {
              final row = index ~/ board.grid.columns;
              final col = index % board.grid.columns;
              final btnId = board.grid.order[row][col];

              if (btnId == null) {
                // Empty cell
                return Container(
                  margin: const EdgeInsets.all(2),
                  color: Colors.grey.shade800,
                );
              }

              // Look up the button
              final btn = board.buttons.firstWhere(
                (b) => b.id == btnId,
                orElse: () => OpenBoardButton(id: '???', label: '???'),
              );

              final bgColor = parseCssColor(btn.backgroundColorString);

              // Find image
              final img = (btn.imageId != null)
                  ? board.images.firstWhere(
                      (i) => i.id == btn.imageId,
                      orElse: () => OpenBoardImage(id: '???'),
                    )
                  : null;

              return GestureDetector(
                onTap: () {
                  // If there's a sub-board path, open it
                  if (btn.loadBoard != null && btn.loadBoard!.path != null) {
                    _openSubBoard(btn.loadBoard!.path!);
                  } else {
                    // Otherwise, call the callback to add label to text bar
                    widget.onButtonNoLoadBoard(btn.label);
                  }
                },
                child: Card(
                  color: bgColor,
                  margin: const EdgeInsets.all(4),
                  child: Stack(
                    children: [
                      // The main content
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildImageWidget(img),
                            const SizedBox(height: 8),
                            Text(
                              btn.label,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 22,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      // The small + badge if loadBoard != null
                      if (btn.loadBoard != null)
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              '+',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 16),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildImageWidget(OpenBoardImage? img) {
    if (img == null) {
      return const Icon(
        Icons.image_not_supported,
        size: 50,
        color: Colors.white,
      );
    }

    // If local path is set
    if (img.path != null && img.path!.isNotEmpty) {
      // Detect if it's an svg
      final isSvg = img.path!.toLowerCase().endsWith('.svg') ||
          (img.contentType?.contains('svg') ?? false);

      if (isSvg) {
        final svgPath = '${widget.folderPath}/${img.path}';
        print("load svg from '$svgPath'");

        return SvgPicture.asset(
          svgPath,
          width: 60,
          height: 60,
          placeholderBuilder: (ctx) => const Icon(
            Icons.broken_image,
            color: Colors.white,
          ),
        );
      } else {
        // Assume it's a normal image (png, jpg, etc.)
        final rasterPath = '${widget.folderPath}/${img.path}';
        print("load png/jpg from '$rasterPath'");

        return Image.asset(
          rasterPath,
          width: 60,
          height: 60,
          errorBuilder: (ctx, obj, stack) =>
              const Icon(Icons.broken_image, color: Colors.white),
        );
      }
    }

    // If remote URL
    if (img.url != null && img.url!.isNotEmpty) {
      final isSvgUrl = img.url!.toLowerCase().endsWith('.svg') ||
          (img.contentType?.contains('svg') ?? false);

      if (isSvgUrl) {
        return SvgPicture.network(
          img.url!,
          width: 60,
          height: 60,
          placeholderBuilder: (ctx) => const Icon(
            Icons.broken_image,
            color: Colors.white,
          ),
        );
      } else {
        return Image.network(
          img.url!,
          width: 60,
          height: 60,
          errorBuilder: (ctx, obj, stack) =>
              const Icon(Icons.broken_image, color: Colors.white),
        );
      }
    }

    // Fallback
    return const Icon(
      Icons.image_not_supported,
      size: 50,
      color: Colors.white,
    );
  }
}
