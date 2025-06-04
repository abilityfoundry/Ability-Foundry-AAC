import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Utility class for editing an OpenBoard “.obf” JSON on disk.
/// Now contains both "changeButtonName" and "changeButtonIcon",
/// with extra logging to trace each step.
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
}
