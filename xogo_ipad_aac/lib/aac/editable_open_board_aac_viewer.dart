// lib/aac/editable_open_board_aac_viewer.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/open_board_models.dart';
import 'package:xogo_ipad_aac/aac/editable_board_button.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:xogo_ipad_aac/aac/board_editor.dart';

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
/// displays a larger “edit” icon in top-right, and the very first cell
/// becomes an “Add New” button. Tapping that Add‐New calls `BoardEditor.addButton`.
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
final void Function(String buttonId, String btnLabel, String iconAssetPath, String currentBoardPath) onEditTap;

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
  EditableOpenBoardAACViewerState createState() =>
      EditableOpenBoardAACViewerState();
}

class EditableOpenBoardAACViewerState
    extends State<EditableOpenBoardAACViewer> {
  OpenBoard? _board;
  bool _isLoading = true;
  String? _error;
  late List<String> _boardStack;

  /// Map from button‐ID (as string) to number of children in that sub‐board.
  Map<String, int> _childCounts = {};

  /// Refresh the current board without losing navigation state
  void refreshCurrentBoard() {
    if (_boardStack.isNotEmpty) {
      _loadBoard(_boardStack.last);
    }
  }

  @override
  void initState() {
    super.initState();
    _boardStack = [widget.obfPath];
    _loadBoard(widget.obfPath);
  }

  @override
  void didUpdateWidget(EditableOpenBoardAACViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // If the board path or folder path changed, reset to the new root board
    if (oldWidget.obfPath != widget.obfPath || oldWidget.folderPath != widget.folderPath) {
      debugPrint('🔄 Board path changed from "${oldWidget.obfPath}" to "${widget.obfPath}"');
      _boardStack = [widget.obfPath];
      _loadBoard(widget.obfPath);
    }
  }

  Future<void> _loadBoard(String path) async {
    setState(() {
      _isLoading = true;
      _error = null;
      _childCounts = {}; // Clear previous counts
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

      // Compute child‐counts for each button that has a sub-board:
      final Map<String, int> counts = {};
      for (final btn in board.buttons) {
        final sub = btn.loadBoard?.path;
        if (sub != null && sub.isNotEmpty) {
          final childPath = '${widget.folderPath}/$sub';
          try {
            final childFile = File(childPath);
            if (await childFile.exists()) {
              final childJson = await childFile.readAsString();
              final childData = json.decode(childJson) as Map<String, dynamic>;
              final List<dynamic> childButtons = childData['buttons'] as List<dynamic>;
              counts[btn.id.toString()] = childButtons.length;
            } else {
              counts[btn.id.toString()] = 0;
            }
          } catch (_) {
            counts[btn.id.toString()] = 0;
          }
        }
      }

      setState(() {
        _childCounts = counts;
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

    // If editMode is ON, insert one extra “Add New” cell at index 0.
    final totalCells = rows * cols;
    final cellCount = widget.isEditMode ? totalCells + 1 : totalCells;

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
            itemCount: cellCount,
            itemBuilder: (context, index) {
              // If editMode is ON and index == 0 ⇒ render “Add New” cell
              if (widget.isEditMode && index == 0) {
                return GestureDetector(
                  onTap: () async {
                    // 1) Show the “Add New” sheet, passing the *currently loaded* board path:
                    final changed = await showGeneralDialog<bool>(
                      context: context,
                      barrierColor: Colors.black54,
                      transitionDuration: const Duration(milliseconds: 200),
                      pageBuilder: (ctx, anim1, anim2) {
                        final bottomInset =
                            MediaQuery.of(ctx).viewInsets.bottom;
                        return AnimatedPadding(
                          padding: EdgeInsets.only(bottom: bottomInset),
                          duration: const Duration(milliseconds: 150),
                          curve: Curves.easeOut,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              widthFactor: 1.0,
                              heightFactor: 0.6,
                              child: Material(
                                color: Colors.transparent,
                                child: _AddNewButtonSheet(
                                  // ← Pass _boardStack.last instead of widget.obfPath
                                  obfPath: _boardStack.last,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );

                    // 2) If a button was successfully added, reload the *same* board:
                    if (changed == true) {
                      setState(() {
                        _loadBoard(_boardStack.last);
                      });
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green, width: 2),
                    ),
                    child: const Center(
                      child: Icon(Icons.add, size: 48, color: Colors.green),
                    ),
                  ),
                );
              }

              // Otherwise, compute “realIndex” in the original grid.order:
              final int realIndex = index - (widget.isEditMode ? 1 : 0);
              final row = realIndex ~/ cols;
              final col = realIndex % cols;
              final btnId = board.grid.order[row][col];
              if (btnId == null) {
                return Container(
                  margin: const EdgeInsets.all(2),
                  color: Colors.grey.shade800,
                );
              }

              final btn = board.buttons.firstWhere(
                (b) => b.id.toString() == btnId.toString(),
                orElse: () => OpenBoardButton(id: '???', label: '???'),
              );
              final bgColor = parseCssColor(btn.backgroundColorString);
              final img = btn.imageId != null
                  ? board.images.firstWhere(
                      (i) => i.id.toString() == btn.imageId.toString(),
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
                      widget.onEditTap(
                          btn.id.toString(), btn.label, iconAssetPath, _boardStack.last );
                    },
                  ),

                  // If this button has a sub-board, show the number of children:
                  if (hasChild)
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.red,
                        child: Text(
                          '${_childCounts[btn.id.toString()] ?? 0}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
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

/// A specialized bottom‐sheet used only when “adding a new button.”
/// It re‐uses almost all of EditModeSheet, but at the end calls 
/// BoardEditor.addButton(...) instead of rename/changeIcon.
/// Now errors are shown inline instead of via SnackBar (which was hidden by the sheet).
class _AddNewButtonSheet extends StatefulWidget {
  final String obfPath;

  const _AddNewButtonSheet({
    Key? key,
    required this.obfPath,
  }) : super(key: key);

  @override
  __AddNewButtonSheetState createState() => __AddNewButtonSheetState();
}

class __AddNewButtonSheetState extends State<_AddNewButtonSheet> {
  late TextEditingController _nameController;
  late TextEditingController _searchController;
  late Set<String> _allIcons;
  String _searchQuery = '';
  bool _isSaving = false;

  /// Which icon is currently previewed (either an absolute file path or an asset path).
  String _selectedIconPath = '';

  /// Inline error message to show under the Name/icon fields
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: '');
    _searchController = TextEditingController()
      ..addListener(() {
        setState(() => _searchQuery = _searchController.text.toLowerCase());
      });
    _allIcons = <String>{};
    _loadAssetManifest();
    debugPrint('▶️ AddNewButtonSheet opened with obfPath="${widget.obfPath}"');
  }

  Future<void> _loadAssetManifest() async {
    final manifest = await rootBundle.loadString('AssetManifest.json');
    final Map<String, dynamic> map = json.decode(manifest);
    final icons = map.keys
        .where((k) => k.startsWith('assets/svgs/') && k.endsWith('.svg'))
        .toSet();

    debugPrint('🔍 Found ${icons.length} SVG icons in asset manifest');
    setState(() => _allIcons = icons);
  }

  Widget _buildPreviewIcon(String path) {
    if (path.isEmpty) {
      return const Icon(
        Icons.image_not_supported,
        size: 48,
        color: Colors.white,
      );
    }

    final file = File(path);
    if (file.existsSync()) {
      // ─────────── FILE ON DISK ───────────
      debugPrint('🔎 PreviewIcon: loading FILE icon at "$path" (exists)');
      if (path.toLowerCase().endsWith('.svg')) {
        try {
          return SvgPicture.file(
            file,
            width: 48,
            height: 48,
            color: Colors.white,
            placeholderBuilder: (_) =>
                const Center(child: CircularProgressIndicator()),
          );
        } catch (e) {
          debugPrint('⚠️ SvgPicture.file threw for "$path": $e');
          return const Icon(
            Icons.broken_image,
            size: 48,
            color: Colors.redAccent,
          );
        }
      } else {
        return Image.file(
          file,
          width: 48,
          height: 48,
          fit: BoxFit.contain,
        );
      }
    }

    // ─────────── BUNDLED ASSET ───────────
    if (path.toLowerCase().endsWith('.svg')) {
      if (!_allIcons.contains(path)) {
        debugPrint('⚠️ PreviewIcon: asset NOT found in manifest: "$path"');
        return const Icon(
          Icons.broken_image,
          size: 48,
          color: Colors.redAccent,
        );
      }

      debugPrint('🔎 PreviewIcon: loading ASSET SVG at "$path"');
      try {
        return SvgPicture.asset(
          path,
          width: 48,
          height: 48,
          color: Colors.white,
          placeholderBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
        );
      } catch (e) {
        debugPrint('⚠️ SvgPicture.asset threw for "$path": $e');
        return const Icon(
          Icons.broken_image,
          size: 48,
          color: Colors.redAccent,
        );
      }
    }

    debugPrint('🔎 PreviewIcon: loading ASSET raster at "$path"');
    return Image.asset(
      path,
      width: 48,
      height: 48,
      fit: BoxFit.contain,
    );
  }

  Future<void> _saveNewButton() async {
    final newName = _nameController.text.trim();
    final chosenIcon = _selectedIconPath;

    debugPrint('✔️ Done pressed (AddNew). label="$newName", icon="$chosenIcon"');

    // Instead of SnackBar, set _errorMessage and rebuild
    if (newName.isEmpty || chosenIcon.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a name and pick an icon.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      // ← BoardEditor.addButton now receives the currently‐loaded board path
      await BoardEditor.addButton(
        obfPath: widget.obfPath,
        label: newName,
        newAssetPath: chosenIcon,
      );

      debugPrint('🎉 addButton succeeded. Popping true.');
      Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('❌ Error adding new button: $e');
      setState(() {
        _errorMessage = 'Failed to add button: $e';
      });
      // Do NOT pop—allow the user to correct
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _allIcons
        .where((assetPath) => assetPath.toLowerCase().contains(_searchQuery))
        .toList();

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          children: [
            // ─── HEADER ─────────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.keyboard_arrow_down,
                      color: Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Add New Button',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: _isSaving ? null : _saveNewButton,
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Done',
                            style: TextStyle(color: Colors.white),
                          ),
                  ),
                ],
              ),
            ),

            const Divider(color: Colors.white24, height: 1),

            // ─── INLINE ERROR MESSAGE ────────────────────────────────────────────
            if (_errorMessage != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                ),
              ),
            ],

            // ─── BODY ────────────────────────────────────────────────────────────
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ----- (1) Left panel: Preview & placeholder delete button
                  Flexible(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.of(context).viewInsets.bottom,
                        ),
                        child: Column(
                          children: [
                            Container(
                              height: 120,
                              decoration: BoxDecoration(
                                color: const Color(0xFF574CD5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _buildPreviewIcon(_selectedIconPath),
                                    const SizedBox(height: 8),
                                    Text(
                                      _nameController.text.isEmpty
                                          ? 'Name'
                                          : _nameController.text,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () {
                                // “Clear” just resets fields when adding new
                                setState(() {
                                  _nameController.clear();
                                  _selectedIconPath = '';
                                  _errorMessage = null;
                                });
                              },
                              icon: const Icon(Icons.delete, color: Colors.red),
                              label: const Text(
                                'Clear',
                                style: TextStyle(color: Colors.red),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white12,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const VerticalDivider(color: Colors.white24, width: 1),

                  // ----- (2) Middle panel: Name field & search field
                  Flexible(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.of(context).viewInsets.bottom,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // ─ Name TextField ─
                            TextField(
                              controller: _nameController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Name',
                                labelStyle:
                                    const TextStyle(color: Colors.white54),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.white24),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.white),
                                ),
                              ),
                              onChanged: (_) {
                                if (_errorMessage != null) {
                                  setState(() {
                                    _errorMessage = null;
                                  });
                                }
                              },
                            ),

                            const SizedBox(height: 16),

                            // ─ Icon‐search TextField ─
                            TextField(
                              controller: _searchController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search,
                                    color: Colors.white54),
                                hintText: 'Search icon',
                                hintStyle:
                                    const TextStyle(color: Colors.white54),
                                filled: true,
                                fillColor: Colors.white12,
                                border: OutlineInputBorder(
                                  borderSide: BorderSide.none,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // ─ Category toggle (placeholder) ─
                            Row(
                              children: [
                                const Text('Category',
                                    style: TextStyle(color: Colors.white54)),
                                const Spacer(),
                                Switch(
                                  value: false,
                                  onChanged: (_) {
                                    debugPrint(
                                        '🔀 Category switch toggled (not implemented)');
                                  },
                                  activeColor: Colors.green,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const VerticalDivider(color: Colors.white24, width: 1),

                  // ----- (3) Right panel: SVG grid for choosing a new icon
                  Flexible(
                    flex: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: GridView.builder(
                        itemCount: filtered.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                        ),
                        itemBuilder: (_, i) {
                          final assetPath = filtered[i];
                          final isSelected = assetPath == _selectedIconPath;

                          return GestureDetector(
                            onTap: () {
                              debugPrint(
                                  '🖱️ Icon tapped (AddNew): "$assetPath" → inManifest? ${_allIcons.contains(assetPath)}');
                              setState(() {
                                _selectedIconPath = assetPath;
                                if (_errorMessage != null) {
                                  _errorMessage = null;
                                }
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color:
                                    isSelected ? Colors.white24 : Colors.white12,
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected
                                    ? Border.all(color: Colors.green, width: 2)
                                    : null,
                              ),
                              child: Center(
                                child: SvgPicture.asset(
                                  assetPath,
                                  width: 32,
                                  height: 32,
                                  color: Colors.white,
                                  placeholderBuilder: (ctx) =>
                                      const Icon(Icons.broken_image,
                                          color: Colors.white24),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ));
  }
}
