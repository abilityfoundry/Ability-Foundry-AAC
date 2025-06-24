import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xogo_ipad_aac/aac/board_editor.dart';

/// A bottom‐sheet widget for adding a new AAC button.
/// Matches the exact design of EditModeSheet.
class AddNewButtonSheet extends StatefulWidget {
  /// Absolute path to the .obf file on disk (e.g. "/var/.../imported_board/main_menu.obf")
  final String obfPath;

  /// Base folder path for resolving relative image paths
  final String folderPath;

  const AddNewButtonSheet({
    super.key,
    required this.obfPath,
    required this.folderPath,
  });

  @override
  AddNewButtonSheetState createState() => AddNewButtonSheetState();
}

class AddNewButtonSheetState extends State<AddNewButtonSheet> {
  late TextEditingController _nameController;
  late TextEditingController _searchController;
  late Set<String> _allIcons;
  String _searchQuery = '';
  bool _isSaving = false;

  /// Which icon is currently previewed (relative path like "images/icon.svg").
  String _selectedIconPath = '';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _searchController = TextEditingController()
      ..addListener(() {
        setState(() => _searchQuery = _searchController.text.toLowerCase());
      });
    _allIcons = <String>{};
    _loadAvailableIcons();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Load all available icons from the images directory
  Future<void> _loadAvailableIcons() async {
    try {
      final imagesDir = Directory('${widget.folderPath}/images');
      
      if (await imagesDir.exists()) {
        final imageFiles = await imagesDir.list().toList();
        final iconPaths = <String>{};
        
        for (final file in imageFiles) {
          if (file is File) {
            final filename = file.path.split('/').last;
            if (filename.toLowerCase().endsWith('.svg') || 
                filename.toLowerCase().endsWith('.png') ||
                filename.toLowerCase().endsWith('.jpg') ||
                filename.toLowerCase().endsWith('.jpeg')) {
              iconPaths.add('images/$filename');
            }
          }
        }
        
        if (mounted) {
          setState(() {
            _allIcons = iconPaths;
            // Set default icon if available
            if (_allIcons.isNotEmpty && _selectedIconPath.isEmpty) {
              _selectedIconPath = _allIcons.first;
            }
          });
        }
      }
      
      debugPrint('📸 Loaded ${_allIcons.length} icons from ${widget.folderPath}/images');
    } catch (e) {
      debugPrint('❌ Error loading icons: $e');
    }
  }

  Widget _buildPreviewIcon(String path) {
    if (path.isEmpty) {
      return const Icon(
        Icons.image_not_supported,
        size: 48,
        color: Colors.white,
      );
    }

    final fullPath = '${widget.folderPath}/$path';
    final file = File(fullPath);
    
    if (file.existsSync()) {
      debugPrint('🔎 PreviewIcon: loading FILE icon at "$fullPath" (exists)');
      if (path.toLowerCase().endsWith('.svg')) {
        try {
          return SvgPicture.file(
            file,
            width: 48,
            height: 48,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            placeholderBuilder: (_) =>
                const Center(child: CircularProgressIndicator()),
          );
        } catch (e) {
          debugPrint('⚠️ SvgPicture.file threw for "$fullPath": $e');
          return const Icon(
            Icons.broken_image,
            size: 48,
            color: Colors.redAccent,
          );
        }
      } else {
        // A raster file (PNG/JPG/etc.) on disk
        return Image.file(
          file,
          width: 48,
          height: 48,
          fit: BoxFit.contain,
        );
      }
    }

    // Fallback for missing file
    debugPrint('⚠️ PreviewIcon: file NOT found: "$fullPath"');
    return const Icon(
      Icons.broken_image,
      size: 48,
      color: Colors.redAccent,
    );
  }

  Future<void> _saveNewButton() async {
    final newName = _nameController.text.trim();
    
    if (newName.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a button name')),
        );
      }
      return;
    }

    if (_selectedIconPath.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an icon')),
        );
      }
      return;
    }

    setState(() => _isSaving = true);

    try {
      debugPrint('💾 Adding new button: "$newName" with icon: $_selectedIconPath');
      
      await BoardEditor.addButton(
        obfPath: widget.obfPath,
        label: newName,
        newAssetPath: _selectedIconPath,
      );

      debugPrint('🎉 Successfully added new button');
      
      if (mounted) {
        Navigator.pop(context, true); // Return true to indicate success
      }
    } catch (e) {
      debugPrint('❌ Error adding new button: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add button: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _allIcons
        .where((iconPath) => iconPath.toLowerCase().contains(_searchQuery))
        .toList();

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: const BoxDecoration(
          color: Color(0xFF1E1E1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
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
                  // "Add Button" instead of "Done"
                  TextButton(
                    onPressed: _isSaving ? null : _saveNewButton,
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Add Button',
                            style: TextStyle(color: Colors.white),
                          ),
                  ),
                ],
              ),
            ),

            const Divider(color: Colors.white24, height: 1),

            // ─── BODY ────────────────────────────────────────────────────────────
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ----- (1) Left panel: Preview only (no delete button)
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
                                          ? 'New Button' 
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
                            // No delete button for adding new buttons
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
                              decoration: const InputDecoration(
                                labelText: 'Name',
                                labelStyle: TextStyle(color: Colors.white54),
                                enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.white24),
                                ),
                                focusedBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.white),
                                ),
                              ),
                              onChanged: (_) => setState(() {}), // Update preview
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

                  // ----- (3) Right panel: Icon grid for choosing an icon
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
                          final iconPath = filtered[i];
                          final isSelected = iconPath == _selectedIconPath;
                          final fullPath = '${widget.folderPath}/$iconPath';
                          final isSvg = iconPath.toLowerCase().endsWith('.svg');

                          return GestureDetector(
                            onTap: () {
                              debugPrint('🖱️ Icon tapped: "$iconPath"');
                              setState(() {
                                _selectedIconPath = iconPath;
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white24
                                    : Colors.white12,
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected
                                    ? Border.all(color: Colors.green, width: 2)
                                    : null,
                              ),
                              child: Center(
                                child: isSvg
                                    ? SvgPicture.file(
                                        File(fullPath),
                                        width: 32,
                                        height: 32,
                                        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                                        placeholderBuilder: (ctx) => const Icon(
                                          Icons.broken_image,
                                          color: Colors.white24,
                                        ),
                                      )
                                    : Image.file(
                                        File(fullPath),
                                        width: 32,
                                        height: 32,
                                        fit: BoxFit.contain,
                                        errorBuilder: (ctx, error, stackTrace) => const Icon(
                                          Icons.broken_image,
                                          color: Colors.white24,
                                        ),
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
      ),
    );
  }
}