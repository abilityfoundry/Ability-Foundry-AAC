import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ability_foundry_aac/aac/board_editor.dart';
import 'package:ability_foundry_aac/services/icon_search_service.dart';
import 'package:ability_foundry_aac/services/icon_metadata.dart';

/// A bottom‐sheet widget for editing a single AAC button's properties.
/// Supports renaming the button and changing its icon.
class EditModeSheet extends StatefulWidget {
  final String initialName;
  final String initialIconPath;

  /// Absolute path to the .obf file on disk (e.g. "/var/.../imported_board/main_menu.obf")
  final String obfPath;

  /// The unique ID of the button being edited (must match the "id" field in JSON)
  final String buttonId;

  /// Optional folder path to load additional icons from (for navigation buttons)
  final String? folderPath;

  /// Callback to refresh the board when changes are saved
  final VoidCallback? onSaved;

  const EditModeSheet({
    super.key,
    required this.initialName,
    required this.initialIconPath,
    required this.obfPath,
    required this.buttonId,
    this.folderPath,
    this.onSaved,
  });

  @override
  EditModeSheetState createState() => EditModeSheetState();
}

class EditModeSheetState extends State<EditModeSheet> {
  late TextEditingController _nameController;
  late TextEditingController _searchController;
  late Set<String> _allIcons;
  IconSearchService? _iconSearchService;
  List<IconSearchResult> _searchResults = [];
  bool _isSearching = false;
  String _searchQuery = '';
  bool _isSaving = false;
  bool _saveSuccess = false;
  String? _saveError;

  /// Which icon is currently previewed (either an absolute file path or an asset path).
  late String _selectedIconPath;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _searchController = TextEditingController()
      ..addListener(() {
        _performSearch(_searchController.text);
      });
    _allIcons = <String>{};
    _loadAllIcons();
    _initializeSearchService();

    // Start with whatever icon the board JSON already had
    _selectedIconPath = widget.initialIconPath;
    debugPrint('▶️ EditModeSheet opened. initialIconPath="$_selectedIconPath"');
  }

  Future<void> _initializeSearchService() async {
    try {
      _iconSearchService = await IconSearchService.getInstance();
      debugPrint('✅ Icon search service initialized - will enhance search results');
    } catch (e) {
      debugPrint('⚠️ Icon search service unavailable: $e');
      debugPrint('📝 Continuing with filename-based search only');
    }
  }

  Future<void> _performSearch(String query) async {
    setState(() {
      _isSearching = true;
      _searchQuery = query.toLowerCase();
    });

    try {
      // Enhanced search that combines filename + metadata results
      final enhancedResults = <String>{};
      
      // 1. Primary: Direct filename matching (always available)
      final filenameMatches = _allIcons
          .where((iconPath) => iconPath.toLowerCase().contains(_searchQuery))
          .toSet();
      enhancedResults.addAll(filenameMatches);
      
      // 2. Secondary: Metadata semantic search (if available)
      if (_iconSearchService?.isReady == true && query.trim().isNotEmpty) {
        try {
          final metadataResults = await _iconSearchService!.searchIcons(
            query,
            options: const IconSearchOptions(
              maxResults: 100,
              minRelevanceScore: 0.1,
              includeProIcons: true,
            ),
          );
          
          // Convert metadata results to icon paths and add them
          for (final result in metadataResults) {
            final iconPaths = result.icon.localPaths;
            for (final path in iconPaths) {
              if (_allIcons.contains(path)) {
                enhancedResults.add(path);
              }
            }
          }
          
          debugPrint('🔍 Enhanced search: ${filenameMatches.length} filename + ${metadataResults.length} metadata = ${enhancedResults.length} total');
        } catch (e) {
          debugPrint('⚠️ Metadata search failed, using filename only: $e');
        }
      }
      
      if (mounted) {
        setState(() {
          _searchResults = enhancedResults.map((path) => 
            IconSearchResult(
              icon: IconMetadata(
                id: path.split('/').last.replaceAll('.svg', ''),
                label: path.split('/').last.replaceAll('.svg', '').replaceAll('-', ' '),
                styles: [],
                keywords: [],
                categories: [],
                tags: [],
                aliases: [],
                searchTerms: [],
                availableStyles: [],
                localPaths: [path],
                isFree: true,
                isPro: false,
              ),
              relevanceScore: 0.5,
              matchedTerms: [],
            )
          ).toList();
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Search error: $e');
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _loadAllIcons() async {
    final allIcons = <String>{};
    
    // Load icons from asset manifest (fallback for legacy support)
    try {
      final manifest = await rootBundle.loadString('AssetManifest.json');
      final Map<String, dynamic> map = json.decode(manifest);
      final assetIcons = map.keys
          .where((k) => k.startsWith('assets/svgs/') && k.endsWith('.svg'))
          .toSet();
      allIcons.addAll(assetIcons);
      debugPrint('🔍 Found ${assetIcons.length} SVG icons in asset manifest');
    } catch (e) {
      debugPrint('⚠️ Could not load asset manifest: $e');
    }
    
    // Load icons from board's images directory (for navigation buttons)
    if (widget.folderPath != null) {
      try {
        final imagesDir = Directory('${widget.folderPath}/images');
        if (await imagesDir.exists()) {
          final imageFiles = await imagesDir.list().toList();
          for (final file in imageFiles) {
            if (file is File) {
              final filename = file.path.split('/').last;
              if (filename.toLowerCase().endsWith('.svg') || 
                  filename.toLowerCase().endsWith('.png') ||
                  filename.toLowerCase().endsWith('.jpg') ||
                  filename.toLowerCase().endsWith('.jpeg')) {
                allIcons.add('images/$filename');
              }
            }
          }
          debugPrint('🔍 Found ${imageFiles.length} images in board folder');
        }
      } catch (e) {
        debugPrint('⚠️ Could not load board images: $e');
      }
    }

    if (mounted) {
      setState(() => _allIcons = allIcons);
    }
    debugPrint('🎨 Total icons available: ${allIcons.length}');
  }

  Widget _buildPreviewIcon(String path) {
    if (path.isEmpty) {
      return const Icon(
        Icons.image_not_supported,
        size: 48,
        color: Colors.white,
      );
    }

    // If path starts with 'images/', it's a board image - resolve to full path
    String fullPath = path;
    if (path.startsWith('images/') && widget.folderPath != null) {
      fullPath = '${widget.folderPath}/$path';
    }

    final file = File(fullPath);
    if (file.existsSync()) {
      // ─────────── FILE ON DISK ───────────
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

    // ─────────── BUNDLED ASSET ───────────
    // If it looks like an SVG, first check that it actually exists in our _allIcons set:
    if (path.toLowerCase().endsWith('.svg')) {
      if (!_allIcons.contains(path)) {
        debugPrint('⚠️ PreviewIcon: asset NOT found in manifest: "$path"');
        // Immediately fallback to a "broken" icon instead of hanging forever.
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
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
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

    // Otherwise assume it's a non-SVG asset (e.g. a PNG in pubspec.yaml).
    debugPrint('🔎 PreviewIcon: loading ASSET raster at "$path"');
    return Image.asset(
      path,
      width: 48,
      height: 48,
      fit: BoxFit.contain,
    );
  }

  Widget _buildGridIcon(String iconPath) {
    // If path starts with 'images/', it's a board image - resolve to full path
    String fullPath = iconPath;
    if (iconPath.startsWith('images/') && widget.folderPath != null) {
      fullPath = '${widget.folderPath}/$iconPath';
    }

    final file = File(fullPath);
    if (file.existsSync()) {
      // ─────────── FILE ON DISK ───────────
      if (iconPath.toLowerCase().endsWith('.svg')) {
        return SvgPicture.file(
          file,
          width: 32,
          height: 32,
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          placeholderBuilder: (ctx) => const Icon(
            Icons.broken_image,
            color: Colors.white24,
          ),
        );
      } else {
        return Image.file(
          file,
          width: 32,
          height: 32,
          fit: BoxFit.contain,
          errorBuilder: (ctx, error, stackTrace) => const Icon(
            Icons.broken_image,
            color: Colors.white24,
          ),
        );
      }
    }

    // ─────────── BUNDLED ASSET ───────────
    if (iconPath.toLowerCase().endsWith('.svg')) {
      return SvgPicture.asset(
        iconPath,
        width: 32,
        height: 32,
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        placeholderBuilder: (ctx) => const Icon(
          Icons.broken_image,
          color: Colors.white24,
        ),
      );
    } else {
      return Image.asset(
        iconPath,
        width: 32,
        height: 32,
        fit: BoxFit.contain,
        errorBuilder: (ctx, error, stackTrace) => const Icon(
          Icons.broken_image,
          color: Colors.white24,
        ),
      );
    }
  }

  Future<void> _showDeleteConfirmation() async {
    // Prevent deletion of built-in board buttons
    if (widget.obfPath.startsWith('assets/')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot delete buttons from built-in boards. Please import first.'),
          ),
        );
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          'Delete Button',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Do you want to delete "${widget.initialName}"?\\n\\nIt will also delete all its children and become an empty space.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.1),
            ),
            child: const Text(
              'Confirm',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _deleteButton();
    }
  }

  Future<void> _deleteButton() async {
    setState(() => _isSaving = true);

    try {
      debugPrint('🗑️ Deleting button: buttonId="${widget.buttonId}"');
      
      await BoardEditor.deleteButton(
        obfPath: widget.obfPath,
        buttonId: widget.buttonId,
      );

      debugPrint('🎉 Delete succeeded. Popping true.');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('❌ Error deleting button: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveChanges() async {
    final newName = _nameController.text.trim();
    final changedName = newName != widget.initialName;
    final changedIcon = _selectedIconPath != widget.initialIconPath;

    debugPrint(
        '💾 Save pressed. changedName=$changedName, changedIcon=$changedIcon, chosenIcon="$_selectedIconPath"');

    if (!changedName && !changedIcon) {
      debugPrint('→ Nothing changed, showing success but staying in edit mode.');
      setState(() {
        _saveSuccess = true;
        _saveError = null;
      });
      // Clear success state after 2 seconds
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _saveSuccess = false);
        }
      });
      return;
    }

    // If user tried to rename a built‐in board (assets/...), disallow rename
    if (changedName && widget.obfPath.startsWith('assets/')) {
      setState(() {
        _saveError = 'Cannot edit built‐in board. Please import first.';
        _saveSuccess = false;
      });
      // Clear error state after 3 seconds
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _saveError = null);
        }
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _saveSuccess = false;
      _saveError = null;
    });

    try {
      // 1) Rename, if requested
      if (changedName) {
        debugPrint(
            '🔄 Calling changeButtonName: buttonId="${widget.buttonId}", newName="$newName"');
        await BoardEditor.changeButtonName(
          obfPath: widget.obfPath,
          buttonId: widget.buttonId,
          newName: newName,
        );
      }

      // 2) Change icon, if requested
      if (changedIcon) {
        debugPrint(
            '🔄 Calling changeButtonIcon: buttonId="${widget.buttonId}", newAssetPath="$_selectedIconPath"');
        await BoardEditor.changeButtonIcon(
          obfPath: widget.obfPath,
          buttonId: widget.buttonId,
          newAssetPath: _selectedIconPath,
        );
      }

      debugPrint('🎉 _saveChanges succeeded. Refreshing board but staying in edit mode.');
      if (mounted) {
        setState(() {
          _saveSuccess = true;
          _saveError = null;
        });
        // Clear success state after 2 seconds
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() => _saveSuccess = false);
          }
        });
        
        // Trigger board refresh without closing the sheet
        widget.onSaved?.call();
      }
    } catch (e) {
      debugPrint('❌ Error saving changes: $e');
      if (mounted) {
        setState(() {
          _saveError = e.toString();
          _saveSuccess = false;
        });
        // Clear error state after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() => _saveError = null);
          }
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _exitEditMode() async {
    final newName = _nameController.text.trim();
    final changedName = newName != widget.initialName;
    final changedIcon = _selectedIconPath != widget.initialIconPath;

    debugPrint('🚪 Exit edit mode pressed. changedName=$changedName, changedIcon=$changedIcon');
    debugPrint('🗑️ Discarding any unsaved changes and exiting edit mode.');
    
    // Simply exit edit mode without saving any changes
    if (mounted) Navigator.of(context).pop('exitEditMode');
  }

  @override
  Widget build(BuildContext context) {
    // Always show all matching icons (filename + enhanced metadata)
    final List<String> filtered;
    if (_searchResults.isNotEmpty) {
      // Use enhanced search results (filename + metadata)
      filtered = _searchResults
          .map((result) => result.icon.localPaths.isNotEmpty ? result.icon.localPaths.first : '')
          .where((path) => path.isNotEmpty)
          .toList();
    } else {
      // Show all icons when no search query or if search is empty
      filtered = _searchQuery.isEmpty 
          ? _allIcons.toList()
          : _allIcons.where((assetPath) => assetPath.toLowerCase().contains(_searchQuery)).toList();
    }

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
                      'Edit Mode',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  // Save button with loading/success/error states
                  TextButton(
                    onPressed: _isSaving ? null : _saveChanges,
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : _saveSuccess
                            ? const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check, color: Colors.green, size: 16),
                                  SizedBox(width: 4),
                                  Text(
                                    'Saved',
                                    style: TextStyle(color: Colors.green),
                                  ),
                                ],
                              )
                            : _saveError != null
                                ? const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.error, color: Colors.red, size: 16),
                                      SizedBox(width: 4),
                                      Text(
                                        'Error',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'Save',
                                    style: TextStyle(color: Colors.white),
                                  ),
                  ),
                  const SizedBox(width: 8),
                  // Exit edit mode button
                  TextButton(
                    onPressed: _isSaving ? null : _exitEditMode,
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.orange.withOpacity(0.2),
                    ),
                    child: const Text(
                      'Exit Edit Mode',
                      style: TextStyle(color: Colors.orange),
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
                  // ----- (1) Left panel: Preview & Delete (delete button placeholder)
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
                                      _nameController.text,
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
                              onPressed: _isSaving ? null : _showDeleteConfirmation,
                              icon: const Icon(Icons.delete, color: Colors.red),
                              label: Text(
                                'Delete ${widget.initialName}',
                                style: const TextStyle(color: Colors.red),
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
                            ),

                            const SizedBox(height: 16),

                            // ─ Icon‐search TextField ─
                            TextField(
                              controller: _searchController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                prefixIcon: _isSearching
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: Padding(
                                          padding: EdgeInsets.all(12.0),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white54),
                                          ),
                                        ),
                                      )
                                    : const Icon(Icons.search, color: Colors.white54),
                                hintText: _iconSearchService?.isReady == true 
                                    ? 'Search icons - Smart search enabled! Try "fruit", "arrow", "user"' 
                                    : 'Search icons by name',
                                hintStyle: const TextStyle(color: Colors.white54),
                                filled: true,
                                fillColor: Colors.white12,
                                border: OutlineInputBorder(
                                  borderSide: BorderSide.none,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, color: Colors.white54),
                                        onPressed: () {
                                          _searchController.clear();
                                          _performSearch('');
                                        },
                                      )
                                    : null,
                              ),
                            ),

                            const SizedBox(height: 8),

                            // ─ Search status indicator ─
                            Row(
                              children: [
                                Icon(
                                  _iconSearchService?.isReady == true 
                                      ? Icons.auto_awesome 
                                      : Icons.search,
                                  size: 16,
                                  color: _iconSearchService?.isReady == true 
                                      ? Colors.green.shade400 
                                      : Colors.blue.shade400,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _searchResults.isNotEmpty || _searchQuery.isNotEmpty
                                        ? '${_searchResults.isNotEmpty ? _searchResults.length : _allIcons.where((path) => path.toLowerCase().contains(_searchQuery)).length} icons found'
                                        : '${_allIcons.length} icons available (all styles)',
                                    style: TextStyle(
                                      color: _iconSearchService?.isReady == true 
                                          ? Colors.green.shade400 
                                          : Colors.blue.shade400,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                if (_iconSearchService?.isReady == true) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade400.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'SMART',
                                      style: TextStyle(
                                        color: Colors.green.shade400,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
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
                              debugPrint('🖱️ Icon tapped: "$assetPath" '
                                  '→ inManifest? ${_allIcons.contains(assetPath)}');
                              setState(() {
                                _selectedIconPath = assetPath;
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
                                child: _buildGridIcon(assetPath),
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