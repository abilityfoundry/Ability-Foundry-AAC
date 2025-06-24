// lib/aac/board_editor.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Utility class for editing an OpenBoard “.obf” JSON on disk.
/// Now contains "changeButtonName", "changeButtonIcon", and a new "addButton".
class BoardEditor {
  /// Change the “label” of the button with the given [buttonId] inside
  /// the .obf file located at [obfPath]. Throws if not found.
  static Future<void> changeButtonName({
    required String obfPath,
    required String buttonId,
    required String newName,
  }) async {
    final file = File(obfPath);
    if (!await file.exists()) {
      throw Exception('Board file not found at: $obfPath');
    }

    // 1) Read the JSON
    final contents = await file.readAsString();
    Map<String, dynamic> data;
    try {
      data = json.decode(contents) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to parse JSON in $obfPath: $e');
    }

    // 2) Ensure “buttons” is a List
    if (data['buttons'] is! List) {
      throw Exception('Invalid board format: "buttons" field is missing or not a list.');
    }

    final buttons = data['buttons'] as List<dynamic>;

    // 3) Find the button whose “id” (converted to String) matches [buttonId]
    bool found = false;
    for (final item in buttons) {
      if (item is Map<String, dynamic> && item['id'].toString() == buttonId) {
        debugPrint('🔧 Renaming button ID=$buttonId from "${item['label']}" to "$newName"');
        item['label'] = newName;
        found = true;
        break;
      }
    }

    if (!found) {
      throw Exception('Button with ID "$buttonId" not found in $obfPath');
    }

    // 4) Write the JSON back (pretty‐print with 2‐space indent)
    final encoder = const JsonEncoder.withIndent('  ');
    final updatedJson = encoder.convert(data);
    await file.writeAsString(updatedJson);
    debugPrint('✅ changeButtonName: Wrote updated JSON to $obfPath');
  }

  /// Copy a chosen asset (e.g. "assets/svgs/foo.svg") into the board’s icons/ folder
  /// and update (or create) the corresponding “images” entry in the .obf JSON.
  static Future<void> changeButtonIcon({
    required String obfPath,
    required String buttonId,
    required String newAssetPath,
  }) async {
    debugPrint('🔄 changeButtonIcon called for buttonId="$buttonId", newAsset="$newAssetPath"');

    final file = File(obfPath);
    if (!await file.exists()) {
      throw Exception('Board file not found at: $obfPath');
    }

    // 1) Read the existing JSON
    final contents = await file.readAsString();
    Map<String, dynamic> data;
    try {
      data = json.decode(contents) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to parse JSON in $obfPath: $e');
    }

    // 2) Find the button entry by ID (compare item['id'].toString() to buttonId)
    if (data['buttons'] is! List) {
      throw Exception('Invalid board format: "buttons" field is missing or not a list.');
    }
    final buttons = data['buttons'] as List<dynamic>;
    Map<String, dynamic>? targetButton;
    for (final item in buttons) {
      if (item is Map<String, dynamic> && item['id'].toString() == buttonId) {
        targetButton = item;
        break;
      }
    }
    if (targetButton == null) {
      throw Exception('Button with ID "$buttonId" not found in $obfPath');
    }

    // 3) Determine where to copy this asset on disk:
    // If obfPath is ".../imported_board/boards/whatever.obf", then
    //   boardDir = parent of whatever.obf = ".../imported_board/boards"
    //   iconsDir = parent of boardDir + "/icons" = ".../imported_board/icons"
    final boardDir = file.parent; // e.g. ".../imported_board/boards"
    final iconsDir = Directory(p.join(boardDir.parent.path, 'icons'));
    if (!await iconsDir.exists()) {
      debugPrint('📂 icons folder does not exist; creating: ${iconsDir.path}');
      await iconsDir.create(recursive: true);
    } else {
      debugPrint('📂 icons folder exists: ${iconsDir.path}');
    }

    // 4) Copy from asset bundle into that icons folder
    final baseName = p.basename(newAssetPath); // e.g. "foo.svg" or "bar.png"
    final destFile = File(p.join(iconsDir.path, baseName));
    debugPrint('📋 Loading asset bytes from "$newAssetPath" → will write to "${destFile.path}"');

    // Load from rootBundle
    ByteData byteData;
    try {
      byteData = await rootBundle.load(newAssetPath);
    } catch (e) {
      throw Exception('Failed to load asset "$newAssetPath": $e');
    }

    final bytes = byteData.buffer.asUint8List();
    await destFile.writeAsBytes(bytes);
    debugPrint('💾 Wrote ${bytes.length} bytes to "${destFile.path}"');

    // 5) Compute relative path from boardDir, e.g. "../icons/foo.svg"
    final relativePath = p.relative(destFile.path, from: boardDir.path);
    debugPrint('🛣 Relative path from boardDir="$boardDir": $relativePath');

    // Check file existence one more time
    final existsNow = await destFile.exists();
    debugPrint('✅ Destination file exists? $existsNow');

    // 6) Update (or create) an entry in data['images']
    if (data['images'] is! List) {
      debugPrint('⚙️ "images" field missing or not a list; creating new list.');
      data['images'] = <Map<String, dynamic>>[];
    }
    final images = data['images'] as List<dynamic>;
    final existingImageId = targetButton['image_id']?.toString();
    debugPrint('🔍 Existing image_id on button: ${existingImageId ?? "[none]"}');

    if (existingImageId != null) {
      // If that imageId already exists in images[], just patch its "path"
      bool foundImage = false;
      for (final imgEntry in images) {
        if (imgEntry is Map<String, dynamic> && imgEntry['id'].toString() == existingImageId) {
          debugPrint('✏️ Found existing image entry with id="$existingImageId", updating path to "$relativePath"');
          imgEntry['path'] = relativePath;
          foundImage = true;
          break;
        }
      }
      if (!foundImage) {
        // Fallback: create a brand-new image entry
        final newImageId = p.basenameWithoutExtension(baseName);
        debugPrint('➕ No existing image entry found, creating new image id="$newImageId" → path="$relativePath"');
        images.add(<String, dynamic>{
          'id': newImageId,
          'path': relativePath,
        });
        targetButton['image_id'] = newImageId;
        debugPrint('🔄 Assigned new image_id="$newImageId" to button');
      }
    } else {
      // Button previously had no image_id → create one
      final newImageId = p.basenameWithoutExtension(baseName);
      debugPrint('➕ Button had no image_id; creating new id="$newImageId" → path="$relativePath"');
      images.add(<String, dynamic>{
        'id': newImageId,
        'path': relativePath,
      });
      targetButton['image_id'] = newImageId;
      debugPrint('🔄 Assigned new image_id="$newImageId" to button');
    }

    // 7) Write updated JSON back to disk
    final encoder = const JsonEncoder.withIndent('  ');
    final updatedJson = encoder.convert(data);
    await file.writeAsString(updatedJson);
    debugPrint('✅ changeButtonIcon: Wrote updated JSON to $obfPath');
  }

  /// Add a brand‐new button to the front (index 0) of the grid.
  ///  • [label]: the new button label.
  ///  • [newAssetPath]: e.g. "assets/svgs/foo.svg".
  /// This uses the same icon‐copy logic as changeButtonIcon, then:
  /// 1) assigns a new integer ID = (max existing integer ID)+1,
  /// 2) creates a new “buttons” entry,
  /// 3) copies the SVG into icons/,
  /// 4) inserts the new ID at the very beginning of grid.order, shifting everything right/down.
  static Future<void> addButton({
    required String obfPath,
    required String label,
    required String newAssetPath,
  }) async {
    debugPrint('🔄 addButton called with label="$label", asset="$newAssetPath"');

    final file = File(obfPath);
    if (!await file.exists()) {
      throw Exception('Board file not found at: $obfPath');
    }

    // 1) Read the existing JSON
    final contents = await file.readAsString();
    Map<String, dynamic> data;
    try {
      data = json.decode(contents) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to parse JSON in $obfPath: $e');
    }

    // 2) Compute a new integer ID
    if (data['buttons'] is! List) {
      throw Exception('Invalid board format: "buttons" field is missing or not a list.');
    }
    final buttons = data['buttons'] as List<dynamic>;

    int maxId = 0;
    for (final btn in buttons) {
      final dynamic rawId = (btn as Map<String, dynamic>)['id'];
      final parsed = int.tryParse(rawId.toString());
      if (parsed != null && parsed > maxId) maxId = parsed;
    }
    final newId = maxId + 1;
    debugPrint('➕ Assigning new button ID = $newId');

    // 3) Copy the SVG just like changeButtonIcon
    final boardDir = file.parent;
    final iconsDir = Directory(p.join(boardDir.parent.path, 'icons'));
    if (!await iconsDir.exists()) {
      debugPrint('📂 icons folder does not exist; creating: ${iconsDir.path}');
      await iconsDir.create(recursive: true);
    } else {
      debugPrint('📂 icons folder exists: ${iconsDir.path}');
    }

    final baseName = p.basename(newAssetPath);
    final destFile = File(p.join(iconsDir.path, baseName));
    
    Uint8List bytes;
    
    if (newAssetPath.startsWith('assets/')) {
      // Icon is an asset in the app bundle
      debugPrint('📋 Loading asset bytes from "$newAssetPath" → will write to "${destFile.path}"');
      ByteData byteData;
      try {
        byteData = await rootBundle.load(newAssetPath);
      } catch (e) {
        throw Exception('Failed to load asset "$newAssetPath": $e');
      }
      bytes = byteData.buffer.asUint8List();
    } else {
      // Icon is a file relative to the board's folder (for editable built-in boards)
      final sourceFile = File(p.join(boardDir.path, newAssetPath));
      debugPrint('📋 Loading file bytes from "${sourceFile.path}" → will write to "${destFile.path}"');
      
      if (!await sourceFile.exists()) {
        throw Exception('Source icon file not found at: ${sourceFile.path}');
      }
      
      try {
        bytes = await sourceFile.readAsBytes();
      } catch (e) {
        throw Exception('Failed to read icon file "$newAssetPath": $e');
      }
    }
    
    await destFile.writeAsBytes(bytes);
    debugPrint('💾 Wrote ${bytes.length} bytes to "${destFile.path}"');
    final relativePath = p.relative(destFile.path, from: boardDir.path);
    debugPrint('🛣 Computed relative path = "$relativePath"');

    // 4) Insert a new “images” entry (id = newId.toString())
    if (data['images'] is! List) {
      data['images'] = <Map<String, dynamic>>[];
    }
    final images = data['images'] as List<dynamic>;
    final newImageId = newId.toString();
    debugPrint('➕ Adding new image entry id="$newImageId" → path="$relativePath"');
    images.add(<String, dynamic>{
      'id': newImageId,
      'path': relativePath,
    });

    // 5) Create a new button entry:
    final newButton = <String, dynamic>{
      'id': newId,
      'label': label,
      // You can supply default colors or inherit any style you like.
      // Here we hardcode a light‐gray border & white background.
      'border_color': 'rgb(128,128,128)',
      'background_color': 'rgb(255,255,255)',
      'image_id': newImageId,
    };
    debugPrint('➕ Adding new button entry: $newButton');
    buttons.add(newButton);

    // 6) Modify grid.order: flatten, insert newId at index 0, shift everything right/down, drop overflow
    if (data['grid'] is! Map<String, dynamic>) {
      throw Exception('Invalid board format: missing "grid" object.');
    }
    final grid = data['grid'] as Map<String, dynamic>;
    if (grid['order'] is! List || grid['rows'] == null || grid['columns'] == null) {
      throw Exception('Invalid grid format in $obfPath.');
    }

    final int rows = (grid['rows'] as num).toInt();
    final int cols = (grid['columns'] as num).toInt();

    // Flatten existing order:
    final List<dynamic> flat = [];
    for (final rowList in (grid['order'] as List<dynamic>)) {
      if (rowList is List<dynamic>) {
        flat.addAll(rowList);
      }
    }
    // Insert newId at front:
    flat.insert(0, newId);
    // If overflow, drop the last element
    if (flat.length > rows * cols) {
      flat.removeLast();
    }
    // Re‐build a new 2D array of size rows×cols
    final List<List<dynamic>> newOrder2D = [];
    int idx = 0;
    for (int r = 0; r < rows; r++) {
      final List<dynamic> rowList = [];
      for (int c = 0; c < cols; c++) {
        rowList.add(flat[idx]);
        idx++;
      }
      newOrder2D.add(rowList);
    }
    grid['order'] = newOrder2D;
    debugPrint('🔄 Updated grid.order with newId at index 0.');

    // 7) Write updated JSON back to disk
    final encoder = const JsonEncoder.withIndent('  ');
    final updatedJson = encoder.convert(data);
    await file.writeAsString(updatedJson);
    debugPrint('✅ addButton: Wrote updated JSON to $obfPath');
  }

  /// Delete a button by setting its grid position to null and removing it from the buttons array.
  /// This creates a blank/empty cell without shifting other buttons.
  static Future<void> deleteButton({
    required String obfPath,
    required String buttonId,
  }) async {
    debugPrint('🗑️ deleteButton called for buttonId="$buttonId"');

    final file = File(obfPath);
    if (!await file.exists()) {
      throw Exception('Board file not found at: $obfPath');
    }

    // 1) Read the existing JSON
    final contents = await file.readAsString();
    Map<String, dynamic> data;
    try {
      data = json.decode(contents) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to parse JSON in $obfPath: $e');
    }

    // 2) Find and remove the button from the buttons array
    if (data['buttons'] is! List) {
      throw Exception('Invalid board format: "buttons" field is missing or not a list.');
    }
    final buttons = data['buttons'] as List<dynamic>;
    
    // Find the button to get its details before removal
    Map<String, dynamic>? targetButton;
    for (final item in buttons) {
      if (item is Map<String, dynamic> && item['id'].toString() == buttonId) {
        targetButton = item;
        break;
      }
    }
    
    if (targetButton == null) {
      throw Exception('Button with ID "$buttonId" not found in $obfPath');
    }

    debugPrint('🗑️ Found button to delete: ${targetButton['label']}');

    // Remove the button from the buttons array
    buttons.removeWhere((item) => 
      item is Map<String, dynamic> && item['id'].toString() == buttonId);

    // 3) Set the grid position to null
    if (data['grid'] is! Map<String, dynamic>) {
      throw Exception('Invalid board format: missing "grid" object.');
    }
    final grid = data['grid'] as Map<String, dynamic>;
    if (grid['order'] is! List) {
      throw Exception('Invalid grid format in $obfPath.');
    }

    final gridOrder = grid['order'] as List<dynamic>;
    
    // Find and nullify the button's position in the grid
    bool foundInGrid = false;
    for (int r = 0; r < gridOrder.length; r++) {
      if (gridOrder[r] is List<dynamic>) {
        final row = gridOrder[r] as List<dynamic>;
        for (int c = 0; c < row.length; c++) {
          if (row[c].toString() == buttonId) {
            debugPrint('🗑️ Setting grid position [$r][$c] to null');
            row[c] = null;
            foundInGrid = true;
            break;
          }
        }
        if (foundInGrid) break;
      }
    }

    if (!foundInGrid) {
      debugPrint('⚠️ Warning: Button ID "$buttonId" not found in grid order');
    }

    // 4) Optionally clean up the associated image if it's not used by other buttons
    final imageId = targetButton['image_id']?.toString();
    if (imageId != null && data['images'] is List) {
      final images = data['images'] as List<dynamic>;
      
      // Check if any other button uses this image
      bool imageUsedElsewhere = false;
      for (final btn in buttons) {
        if (btn is Map<String, dynamic> && 
            btn['image_id']?.toString() == imageId) {
          imageUsedElsewhere = true;
          break;
        }
      }
      
      if (!imageUsedElsewhere) {
        debugPrint('🗑️ Removing unused image entry: $imageId');
        images.removeWhere((img) => 
          img is Map<String, dynamic> && img['id']?.toString() == imageId);
      }
    }

    // 5) Write updated JSON back to disk
    final encoder = const JsonEncoder.withIndent('  ');
    final updatedJson = encoder.convert(data);
    await file.writeAsString(updatedJson);
    debugPrint('✅ deleteButton: Wrote updated JSON to $obfPath');
  }

  /// Update the grid order in the OBF file to reflect drag-and-drop rearrangement
  static Future<void> reorderGrid({
    required String obfPath,
    required List<List<dynamic>> newGridOrder,
  }) async {
    debugPrint('🔄 reorderGrid called for $obfPath');

    final file = File(obfPath);
    if (!await file.exists()) {
      throw Exception('Board file not found at: $obfPath');
    }

    // 1) Read the existing JSON
    final contents = await file.readAsString();
    Map<String, dynamic> data;
    try {
      data = json.decode(contents) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to parse JSON in $obfPath: $e');
    }

    // 2) Validate grid structure
    if (data['grid'] is! Map<String, dynamic>) {
      throw Exception('Invalid board format: missing "grid" object.');
    }
    final grid = data['grid'] as Map<String, dynamic>;

    // 3) Update the grid order
    grid['order'] = newGridOrder;
    debugPrint('🔄 Updated grid order with ${newGridOrder.length} rows');

    // 4) Write updated JSON back to disk
    final encoder = const JsonEncoder.withIndent('  ');
    final updatedJson = encoder.convert(data);
    await file.writeAsString(updatedJson);
    debugPrint('✅ reorderGrid: Wrote updated JSON to $obfPath');
  }
}
