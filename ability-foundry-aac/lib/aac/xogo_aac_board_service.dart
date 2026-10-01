// lib/aac/xogo_aac_board_service.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'navigation_item.dart';

/// Service for reading and managing the Xogo AAC board structure
class XogoAACBoardService {
  static const String _basePath = 'assets/xogo_aac_board';
  static const String _manifestPath = '$_basePath/manifest.json';
  static const String _mainMenuObf = '$_basePath/main_menu.obf';

  /// Load the main navigation items from the root board
  static Future<List<NavigationItem>> loadMainNavigationItems() async {
    try {
      debugPrint('🔍 Loading main navigation from $_basePath...');
      debugPrint('🔍 Attempting to read file: $_mainMenuObf');
      
      // Read the main menu OBF file
      final mainMenuContent = await rootBundle.loadString(_mainMenuObf);
      debugPrint('📖 Successfully loaded main menu content (${mainMenuContent.length} characters)');
      
      final mainMenuData = json.decode(mainMenuContent) as Map<String, dynamic>;
      
      debugPrint('📖 Loaded main menu OBF with ${mainMenuData['buttons']?.length ?? 0} buttons');
      
      // Load manifest to resolve image paths
      Map<String, dynamic>? manifest;
      try {
        final manifestContent = await rootBundle.loadString(_manifestPath);
        manifest = json.decode(manifestContent) as Map<String, dynamic>;
        debugPrint('📖 Loaded manifest with ${manifest['images']?.length ?? 0} images');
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
        
        // Resolve image path from manifest
        String? iconPath;
        if (imageId != null && manifest != null) {
          final images = manifest['images'] as List<dynamic>? ?? [];
          for (final image in images) {
            if (image is Map<String, dynamic> && image['id']?.toString() == imageId) {
              final imagePath = image['path']?.toString();
              if (imagePath != null) {
                iconPath = '$_basePath/$imagePath';
                break;
              }
            }
          }
        }
        
        // Resolve board path - prefer loadBoardPath from button, then manifest, then fallback
        String? boardPath;
        
        if (loadBoardPath != null) {
          // Use path directly from load_board object
          boardPath = '$_basePath/$loadBoardPath';
        } else if (manifest != null) {
          // Try to resolve from manifest
          final boards = manifest['boards'] as Map<String, dynamic>? ?? {};
          final boardFile = boards[loadBoardId]?.toString();
          if (boardFile != null) {
            boardPath = '$_basePath/$boardFile';
          }
        }
        
        // Fallback if no other path found
        boardPath ??= '$_basePath/$loadBoardId.obf';
        
        final navItem = NavigationItem(
          id: buttonId,
          label: buttonLabel,
          iconPath: iconPath,
          boardPath: boardPath,
          folderPath: _basePath,
          isBuiltIn: true,
        );
        
        navigationItems.add(navItem);
        debugPrint('✅ Added navigation item: ${navItem.label} -> ${navItem.boardPath}');
        debugPrint('   Icon: ${navItem.iconPath}, ID: ${navItem.id}');
      }
      
      debugPrint('🎯 Loaded ${navigationItems.length} navigation items from main menu');
      return navigationItems;
      
    } catch (e) {
      debugPrint('❌ Error loading main navigation: $e');
      // Return fallback navigation items if loading fails
      return _getFallbackNavigationItems();
    }
  }
  
  /// Get an icon for a navigation item based on its label
  static FaIconData getIconForNavigationItem(NavigationItem item) {
    final label = item.label.toLowerCase();
    
    // Map common labels to appropriate icons
    if (label.contains('food') || label.contains('drink') || label.contains('eat')) {
      return FontAwesomeIcons.utensils;
    } else if (label.contains('medication') || label.contains('medicine') || label.contains('pill')) {
      return FontAwesomeIcons.pills;
    } else if (label.contains('play') || label.contains('game') || label.contains('entertainment')) {
      return FontAwesomeIcons.gamepad;
    } else if (label.contains('personal') || label.contains('care') || label.contains('hygiene')) {
      return FontAwesomeIcons.shower;
    } else if (label.contains('emotion') || label.contains('feeling')) {
      return FontAwesomeIcons.heart;
    } else if (label.contains('place') || label.contains('location')) {
      return FontAwesomeIcons.locationDot;
    } else if (label.contains('people') || label.contains('person') || label.contains('family')) {
      return FontAwesomeIcons.users;
    } else if (label.contains('time') || label.contains('clock')) {
      return FontAwesomeIcons.clock;
    } else if (label.contains('color')) {
      return FontAwesomeIcons.palette;
    } else if (label.contains('number') || label.contains('count')) {
      return FontAwesomeIcons.calculator;
    }
    
    // Default icon
    return FontAwesomeIcons.square;
  }
  
  /// Fallback navigation items if the main loading fails
  static List<NavigationItem> _getFallbackNavigationItems() {
    debugPrint('🔄 Using fallback navigation items');
    return [
      const NavigationItem(
        id: 'food_drinks',
        label: 'Food & Drink',
        boardPath: 'assets/boards/food_drinks.obf',
        folderPath: 'assets/boards',
      ),
      const NavigationItem(
        id: 'medication',
        label: 'Medication',
        boardPath: 'assets/boards/medication.obf',
        folderPath: 'assets/boards',
      ),
      const NavigationItem(
        id: 'play',
        label: 'Play',
        boardPath: 'assets/boards/play.obf',
        folderPath: 'assets/boards',
      ),
      const NavigationItem(
        id: 'personal_care',
        label: 'Personal Care',
        boardPath: 'assets/boards/personal_care.obf',
        folderPath: 'assets/boards',
      ),
    ];
  }
  
  /// Get the base path for xogo_aac_board
  static String get basePath => _basePath;
  
  /// Check if a board file exists in the bundle
  static Future<bool> boardExists(String boardPath) async {
    try {
      await rootBundle.loadString(boardPath);
      return true;
    } catch (e) {
      return false;
    }
  }
}