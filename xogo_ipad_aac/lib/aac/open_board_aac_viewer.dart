import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/open_board_models.dart';

Color parseCssColor(String? css) {
  if (css == null || css.isEmpty) {
    return const Color(0xFF574CD5); // fallback
  }
  final pattern = RegExp(r'(rgb|rgba)\((.*?)\)');
  final match = pattern.firstMatch(css.replaceAll(' ', ''));
  if (match == null) {
    return const Color(0xFF574CD5);
  }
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
  return const Color(0xFF574CD5); // fallback
}

class OpenBoardAACViewer extends StatefulWidget {
  final String obfPath;
  final String folderPath;
  final void Function(String label) onButtonNoLoadBoard;
  // New parameters to control text color
  final Color textColor;
  final void Function(Color) onTextColorChanged;

  const OpenBoardAACViewer({
    super.key,
    required this.obfPath,
    required this.folderPath,
    required this.onButtonNoLoadBoard,
    required this.textColor,
    required this.onTextColorChanged,
  });

  @override
  _OpenBoardAACViewerState createState() => _OpenBoardAACViewerState();
}

class _OpenBoardAACViewerState extends State<OpenBoardAACViewer> {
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

  void _openSubBoard(String subPath) {
    final newBoardPath = '${widget.folderPath}/$subPath';
    _boardStack.add(newBoardPath);
    _loadBoard(newBoardPath);
  }

  void _goParent() {
    if (_boardStack.length > 1) {
      _boardStack.removeLast();
      final parentPath = _boardStack.last;
      _loadBoard(parentPath);
    }
  }

  void _goRoot() {
    if (_boardStack.isNotEmpty) {
      final rootPath = _boardStack.first;
      _boardStack = [rootPath];
      _loadBoard(rootPath);
    }
  }

  Future<void> _chooseTextColor() async {
    final colorChoices = {
      'Black': Colors.black,
      'White': Colors.white,
      'Red': Colors.red,
      'Blue': Colors.blue,
      'Green': Colors.green,
    };

    final chosen = await showDialog<Color>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Choose Text Color"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: colorChoices.entries.map((entry) {
            return ListTile(
              leading: CircleAvatar(backgroundColor: entry.value),
              title: Text(entry.key),
              onTap: () => Navigator.pop(ctx, entry.value),
            );
          }).toList(),
        ),
      ),
    );

    if (chosen != null) {
      widget.onTextColorChanged(chosen);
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
        // Top row with Parent, Root, Board Name and Color button.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: Colors.black26,
          child: Row(
            children: [
              if (_boardStack.length > 1)
                ElevatedButton(
                  onPressed: _goParent,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text("<"),
                ),
              const SizedBox(width: 8),
              if (_boardStack.length > 1)
                ElevatedButton(
                  onPressed: _goRoot,
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF574CD5),
                  ),
                  child: const Text("<<"),
                ),
              const SizedBox(width: 16),
              Text(
                board.name,
                style: const TextStyle(fontSize: 24, color: Colors.white),
              ),
              const Spacer(),
              // Color selection button with color dot
              ElevatedButton(
                onPressed: _chooseTextColor,
                style: ElevatedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: const Color(0xFF574CD5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Color"),
                    const SizedBox(width: 4),
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: widget.textColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // The board content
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
              final img = (btn.imageId != null)
                  ? board.images.firstWhere(
                      (i) => i.id == btn.imageId,
                      orElse: () => OpenBoardImage(id: '???'),
                    )
                  : null;

              return GestureDetector(
                onTap: () {
                  if (btn.loadBoard != null && btn.loadBoard!.path != null) {
                    _openSubBoard(btn.loadBoard!.path!);
                  } else {
                    widget.onButtonNoLoadBoard(btn.label);
                  }
                },
                child: Card(
                  color: bgColor,
                  margin: const EdgeInsets.all(4),
                  child: Stack(
                    children: [
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildImageWidget(img),
                            const SizedBox(height: 8),
                            Text(
                              btn.label,
                              style: TextStyle(
                                color: widget.textColor,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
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

    if (img.path != null && img.path!.isNotEmpty) {
      final isSvg = img.path!.toLowerCase().endsWith('.svg') ||
          (img.contentType?.contains('svg') ?? false);
      if (isSvg) {
        final svgPath = '${widget.folderPath}/${img.path}';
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
        final rasterPath = '${widget.folderPath}/${img.path}';
        return Image.asset(
          rasterPath,
          width: 60,
          height: 60,
          errorBuilder: (ctx, obj, stack) =>
              const Icon(Icons.broken_image, color: Colors.white),
        );
      }
    }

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

    return const Icon(
      Icons.image_not_supported,
      size: 50,
      color: Colors.white,
    );
  }
}
