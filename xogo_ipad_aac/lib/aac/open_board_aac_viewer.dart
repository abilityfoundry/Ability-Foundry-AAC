import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/open_board_models.dart';

// The color parser function from above
Color parseCssColor(String? css) {
  if (css == null || css.isEmpty) {
    return Colors.blueGrey; // fallback
  }
  final pattern = RegExp(r'(rgb|rgba)\((.*?)\)');
  final match = pattern.firstMatch(css.replaceAll(' ', ''));
  if (match == null) {
    return Colors.blueGrey;
  }
  final type = match.group(1); // "rgb" or "rgba"
  final params = match.group(2); // e.g. "255,255,170" or "200,255,255,0.2"
  if (params == null) return Colors.blueGrey;

  final parts = params.split(',');
  if (type == 'rgb' && parts.length == 3) {
    final r = int.tryParse(parts[0]) ?? 128;
    final g = int.tryParse(parts[1]) ?? 128;
    final b = int.tryParse(parts[2]) ?? 128;
    return Color.fromARGB(255, r, g, b);
  }
  else if (type == 'rgba' && parts.length == 4) {
    final r = int.tryParse(parts[0]) ?? 128;
    final g = int.tryParse(parts[1]) ?? 128;
    final b = int.tryParse(parts[2]) ?? 128;
    final alphaDouble = double.tryParse(parts[3]) ?? 1.0;
    final a = (alphaDouble * 255).clamp(0, 255).toInt();
    return Color.fromARGB(a, r, g, b);
  }

  return Colors.blueGrey; // fallback
}

class OpenBoardAACViewer extends StatefulWidget {
  final String obfPath;   // e.g. "assets/boards/main_menu.obf"
  final String folderPath; 
  // The base folder path, e.g. "assets/boards" 
  // so that "images/pot-food.png" becomes "assets/boards/images/pot-food.png"

  const OpenBoardAACViewer({
    super.key,
    required this.obfPath,
    required this.folderPath,
  });

  @override
  _OpenBoardAACViewerState createState() => _OpenBoardAACViewerState();
}

class _OpenBoardAACViewerState extends State<OpenBoardAACViewer> {
  OpenBoard? _board;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBoard();
  }

  Future<void> _loadBoard() async {
    try {
      // Load .obf from assets
      final jsonStr = await DefaultAssetBundle.of(context).loadString(widget.obfPath);

      final Map<String, dynamic> data = json.decode(jsonStr);
      print(data);

      final board = OpenBoard.fromJson(data);
      setState(() {
        _board = board;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error loading board: $e';
        print(e);
        _isLoading = false;
      });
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
        Text(
          board.name,
          style: const TextStyle(fontSize: 24, color: Colors.white),
        ),
        const SizedBox(height: 16),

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
                // Empty spot in grid
                return Container(
                  margin: const EdgeInsets.all(2),
                  color: Colors.grey.shade800,
                );
              }

              // Find the matching button
              final btn = board.buttons.firstWhere(
                (b) => b.id == btnId,
                orElse: () => OpenBoardButton(id: '???', label: '???'),
              );

              // Parse the background color if present
              final bgColor = parseCssColor(btn.backgroundColorString);

              // Find any matching image
              final img = (btn.imageId != null)
                  ? board.images.firstWhere(
                      (i) => i.id == btn.imageId,
                      orElse: () => OpenBoardImage(id: '???'),
                    )
                  : null;

              return GestureDetector(
                onTap: () {
                  // Example: print to console
                  print("Button tapped: ${btn.label}");
                },
                child: Card(
                  // Use the button's color or fallback
                  color: bgColor,
                  margin: const EdgeInsets.all(4),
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
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildImageWidget(OpenBoardImage? img) {
    if (img == null) {
      // No image for this button
      return const Icon(
        Icons.image_not_supported,
        size: 50,
        color: Colors.white,
      );
    }

    // If local path is set
    if (img.path != null && img.path!.isNotEmpty) {
      // Detect if it's an svg
      final isSvg = img.path!.toLowerCase().endsWith('.svg') 
                    || (img.contentType?.contains('svg') ?? false);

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

    // If remote URL is set
    if (img.url != null && img.url!.isNotEmpty) {
      final isSvgUrl = img.url!.toLowerCase().endsWith('.svg') 
                       || (img.contentType?.contains('svg') ?? false);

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

    // Fallback if no path or url
    return const Icon(
      Icons.image_not_supported,
      size: 50,
      color: Colors.white,
    );
  }
}
