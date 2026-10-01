import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ability_foundry_aac/aac/board_editor.dart';
import 'package:ability_foundry_aac/services/icon_search_service.dart';
import 'package:ability_foundry_aac/services/icon_metadata.dart';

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
  IconSearchService? _iconSearchService;
  List<IconSearchResult> _searchResults = [];
  bool _isSearching = false;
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
        _performSearch(_searchController.text);
      });
    _allIcons = <String>{};
    _loadAvailableIcons();
    _initializeSearchService();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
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

  /// Load all available icons from ALL sources
  Future<void> _loadAvailableIcons() async {
    final allIcons = <String>{};
    
    // Load icons from asset manifest (all FontAwesome styles)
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
    
    // Also load icons from board's images directory (for custom/imported icons)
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

    if (mounted) {
      setState(() {
        _allIcons = allIcons;
        // Set default icon if available
        if (_allIcons.isNotEmpty && _selectedIconPath.isEmpty) {
          _selectedIconPath = _allIcons.first;
        }
      });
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
    if (path.startsWith('images/')) {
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

  Widget _buildGridIcon(String iconPath) {
    // If path starts with 'images/', it's a board image - resolve to full path
    String fullPath = iconPath;
    if (iconPath.startsWith('images/')) {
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