// lib/aac/editable_builtin_board_service.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'navigation_item.dart';
import 'xogo_aac_board_service.dart';

/// Service for managing editable built-in boards
/// Copies the built-in xogo_aac_board from assets to documents directory
/// on first run, making it editable by the user
class EditableBuiltinBoardService {
  static const String _assetsBasePath = 'assets/xogo_aac_board';
  static const String _documentsBasePath = 'builtin_board';
  static const String _manifestPath = 'manifest.json';
  static const String _mainMenuObf = 'main_menu.obf';
  static const String _firstRunKey = 'builtin_board_copied';
  
  /// Copy the built-in board from assets to documents directory
  static Future<String?> _copyBuiltinBoardToDocuments() async {
    try {
      debugPrint('📋 Copying built-in board from assets to documents...');
      
      // Get documents directory
      final documentsDir = await getApplicationDocumentsDirectory();
      final targetDir = Directory('${documentsDir.path}/$_documentsBasePath');
      
      // Create target directory
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      await targetDir.create(recursive: true);
      
      // Copy manifest.json
      try {
        final manifestContent = await rootBundle.loadString('$_assetsBasePath/$_manifestPath');
        final manifestFile = File('${targetDir.path}/$_manifestPath');
        await manifestFile.writeAsString(manifestContent);
        debugPrint('✅ Copied manifest.json');
      } catch (e) {
        debugPrint('⚠️ Could not copy manifest.json: $e');
      }
      
      // Get list of all board files from assets
      final assetManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final boardFiles = assetManifest.listAssets()
          .where((asset) => asset.startsWith(_assetsBasePath) && asset.endsWith('.obf'))
          .toList();
      
      debugPrint('📋 Found ${boardFiles.length} board files to copy');
      
      // Copy each .obf file
      for (final assetPath in boardFiles) {
        try {
          final fileName = assetPath.split('/').last;
          final content = await rootBundle.loadString(assetPath);
          final targetFile = File('${targetDir.path}/$fileName');
          await targetFile.writeAsString(content);
          debugPrint('✅ Copied $fileName');
        } catch (e) {
          debugPrint('❌ Failed to copy $assetPath: $e');
        }
      }
      
      // Copy images directory
      final imageAssets = assetManifest.listAssets()
          .where((asset) => asset.startsWith('$_assetsBasePath/images/'))
          .toList();
      
      if (imageAssets.isNotEmpty) {
        final imagesDir = Directory('${targetDir.path}/images');
        await imagesDir.create(recursive: true);
        
        debugPrint('📋 Found ${imageAssets.length} image files to copy');
        
        for (final assetPath in imageAssets) {
          try {
            final fileName = assetPath.split('/').last;
            final imageData = await rootBundle.load(assetPath);
            final targetFile = File('${imagesDir.path}/$fileName');
            await targetFile.writeAsBytes(imageData.buffer.asUint8List());
            debugPrint('✅ Copied image: $fileName');
          } catch (e) {
            debugPrint('❌ Failed to copy image $assetPath: $e');
          }
        }
      }
      
      // Mark as copied in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_firstRunKey, true);
      
      debugPrint('🎯 Successfully copied built-in board to documents');
      return targetDir.path;
      
    } catch (e) {
      debugPrint('❌ Error copying built-in board to documents: $e');
      return null;
    }
  }
  
  /// Check if the built-in board has been copied to documents
  static Future<bool> _isBuiltinBoardCopied() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isCopied = prefs.getBool(_firstRunKey) ?? false;
      
      if (isCopied) {
        // Also verify that the files actually exist
        final documentsDir = await getApplicationDocumentsDirectory();
        final targetDir = Directory('${documentsDir.path}/$_documentsBasePath');
        final mainMenuFile = File('${targetDir.path}/$_mainMenuObf');
        
        if (await targetDir.exists() && await mainMenuFile.exists()) {
          return true;
        } else {
          // Files don't exist, reset the flag
          await prefs.setBool(_firstRunKey, false);
          return false;
        }
      }
      
      return false;
    } catch (e) {
      debugPrint('❌ Error checking if built-in board is copied: $e');
      return false;
    }
  }
  
  /// Get the documents path for the built-in board
  static Future<String?> _getDocumentsBasePath() async {
    try {
      final documentsDir = await getApplicationDocumentsDirectory();
      return '${documentsDir.path}/$_documentsBasePath';
    } catch (e) {
      debugPrint('❌ Error getting documents base path: $e');
      return null;
    }
  }
  
  /// Load navigation items from the editable built-in board
  /// Copies from assets to documents on first run
  static Future<List<NavigationItem>> loadEditableNavigationItems() async {
    try {
      debugPrint('🔍 Loading editable built-in navigation items...');
      
      // Check if board has been copied to documents
      bool isCopied = await _isBuiltinBoardCopied();
      String? documentsPath;
      
      if (!isCopied) {
        debugPrint('📋 First run detected, copying built-in board to documents...');
        documentsPath = await _copyBuiltinBoardToDocuments();
        if (documentsPath == null) {
          debugPrint('❌ Failed to copy built-in board, falling back to assets');
          return XogoAACBoardService.loadMainNavigationItems();
        }
      } else {
        documentsPath = await _getDocumentsBasePath();
        if (documentsPath == null) {
          debugPrint('❌ Failed to get documents path, falling back to assets');
          return XogoAACBoardService.loadMainNavigationItems();
        }
      }
      
      // Load navigation items from documents directory
      final mainMenuPath = '$documentsPath/$_mainMenuObf';
      final mainMenuFile = File(mainMenuPath);
      
      if (!await mainMenuFile.exists()) {
        debugPrint('❌ Main menu file not found in documents, falling back to assets');
        return XogoAACBoardService.loadMainNavigationItems();
      }
      
      debugPrint('🔍 Reading main menu from: $mainMenuPath');
      final mainMenuContent = await mainMenuFile.readAsString();
      final mainMenuData = json.decode(mainMenuContent) as Map<String, dynamic>;
      
      debugPrint('📖 Loaded main menu OBF with ${mainMenuData['buttons']?.length ?? 0} buttons');
      
      // Load manifest to resolve image paths
      Map<String, dynamic>? manifest;
      try {
        final manifestFile = File('$documentsPath/$_manifestPath');
        if (await manifestFile.exists()) {
          final manifestContent = await manifestFile.readAsString();
          manifest = json.decode(manifestContent) as Map<String, dynamic>;
          debugPrint('📖 Loaded manifest with ${manifest['images']?.length ?? 0} images');
        }
      } catch (e) {
        debugPrint('⚠️ Could not load manifest: $e');
      }
      
      // Extract navigation items from buttons
      final navigationItems = <NavigationItem>[];
      final buttons = mainMenuData['buttons'] as List<dynamic>? ?? [];
      
      for (final button in buttons) {
        if (button is! Map<String, dynamic>) continue;
        
        final buttonId = button['id']?.toString();
        final buttonLabel = button['label']?.toString();
        final imageId = button['image_id']?.toString();
        
        debugPrint('🔍 Processing button: $buttonLabel (ID: $buttonId)');
        
        // Handle load_board which can be either a string or an object
        String? loadBoardId;
        String? loadBoardPath;
        final loadBoard = button['load_board'];
        
        if (loadBoard is String) {
          loadBoardId = loadBoard;
        } else if (loadBoard is Map<String, dynamic>) {
          loadBoardId = loadBoard['id']?.toString();
          loadBoardPath = loadBoard['path']?.toString();
        }
        
        if (buttonId == null || buttonLabel == null || loadBoardId == null) {
          debugPrint('⚠️ Skipping incomplete button: $button');
          continue;
        }
        
        // Resolve image path - first check OBF file's embedded images, then manifest
        String? iconPath;
        if (imageId != null) {
          // 1. Check the main menu OBF's embedded images array first
          final obfImages = mainMenuData['images'] as List<dynamic>? ?? [];
          for (final image in obfImages) {
            if (image is Map<String, dynamic> && image['id']?.toString() == imageId) {
              final imagePath = image['path']?.toString();
              if (imagePath != null) {
                // Handle both relative paths (../icons/foo.svg) and direct paths (images/foo.svg)
                if (imagePath.startsWith('../')) {
                  iconPath = '$documentsPath/$imagePath';
                } else if (imagePath.startsWith('images/')) {
                  iconPath = '$documentsPath/$imagePath';
                } else {
                  iconPath = '$documentsPath/images/$imagePath';
                }
                break;
              }
            }
          }
          
          // 2. Fall back to manifest if not found in OBF
          if (iconPath == null && manifest != null) {
            final manifestImages = manifest['images'];
            if (manifestImages is Map<String, dynamic>) {
              // Handle manifest's Map structure: {"image_id": "path"}
              final imagePath = manifestImages[imageId]?.toString();
              if (imagePath != null) {
                iconPath = '$documentsPath/$imagePath';
              }
            } else if (manifestImages is List<dynamic>) {
              // Handle manifest's List structure: [{"id": "image_id", "path": "path"}]
              for (final image in manifestImages) {
                if (image is Map<String, dynamic> && image['id']?.toString() == imageId) {
                  final imagePath = image['path']?.toString();
                  if (imagePath != null) {
                    iconPath = '$documentsPath/$imagePath';
                    break;
                  }
                }
              }
            }
          }
        }
        
        // Resolve board path - prefer loadBoardPath from button, then manifest, then fallback
        String? boardPath;
        
        if (loadBoardPath != null) {
          // Use path directly from load_board object
          boardPath = '$documentsPath/$loadBoardPath';
        } else if (manifest != null) {
          // Try to resolve from manifest
          final boards = manifest['boards'] as Map<String, dynamic>? ?? {};
          final boardFile = boards[loadBoardId]?.toString();
          if (boardFile != null) {
            boardPath = '$documentsPath/$boardFile';
          }
        }
        
        // Fallback if no other path found
        boardPath ??= '$documentsPath/$loadBoardId.obf';
        
        final navItem = NavigationItem(
          id: buttonId,
          label: buttonLabel,
          iconPath: iconPath,
          boardPath: boardPath,
          folderPath: documentsPath,
          isBuiltIn: true, // Still mark as built-in since it's the default board
        );
        
        navigationItems.add(navItem);
        debugPrint('✅ Added navigation item: ${navItem.label} -> ${navItem.boardPath}');
        debugPrint('   Icon: ${navItem.iconPath}, ID: ${navItem.id}');
      }
      
      debugPrint('🎯 Loaded ${navigationItems.length} editable navigation items from documents');
      return navigationItems;
      
    } catch (e) {
      debugPrint('❌ Error loading editable navigation items: $e');
      debugPrint('🔄 Falling back to assets-based navigation');
      return XogoAACBoardService.loadMainNavigationItems();
    }
  }
  
  /// Reset the built-in board by deleting the documents copy
  /// The next app launch will re-copy from assets
  static Future<bool> resetBuiltinBoard() async {
    try {
      debugPrint('🔄 Resetting built-in board...');
      
      final documentsDir = await getApplicationDocumentsDirectory();
      final targetDir = Directory('${documentsDir.path}/$_documentsBasePath');
      
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
        debugPrint('✅ Deleted documents copy of built-in board');
      }
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_firstRunKey, false);
      
      debugPrint('🎯 Built-in board reset successfully');
      return true;
      
    } catch (e) {
      debugPrint('❌ Error resetting built-in board: $e');
      return false;
    }
  }
  
  /// Check if the editable built-in board exists in documents
  static Future<bool> editableBuiltinBoardExists() async {
    return await _isBuiltinBoardCopied();
  }
  
  /// Get the folder path for the editable built-in board
  static Future<String?> getEditableBuiltinBoardPath() async {
    if (await _isBuiltinBoardCopied()) {
      return await _getDocumentsBasePath();
    }
    return null;
  }
}