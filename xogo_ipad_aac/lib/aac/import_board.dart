// import_board.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Holds the result of a board import: folder and .obf path
class BoardImportResult {
  final String folderPath;
  final String obfPath;

  BoardImportResult({required this.folderPath, required this.obfPath});
}

/// Utility to pick, unzip, parse manifest, and load an OpenBoard package
class BoardImporter {
  /// Prompts user for a .obz or .zip file, extracts it, reads manifest.json,
  /// determines the root .obf, and returns paths.
  static Future<BoardImportResult?> importBoard(BuildContext context) async {
    // 1. File picker: use ANY to include .obz on iOS
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    if (result == null) {
      debugPrint('Import cancelled by user');
      return null;
    }
    final pickedPath = result.files.single.path!;
    final ext = p.extension(pickedPath).toLowerCase();
    if (ext != '.zip' && ext != '.obz') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select a .zip or .obz file.'))
      );
      return null;
    }
    debugPrint('📂 Selected archive: $pickedPath');

    // 2. Decode zip bytes
    final bytes = await File(pickedPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // 3. Prepare destination directory
    final docDir = await getApplicationDocumentsDirectory();
    final destDir = Directory(p.join(docDir.path, 'imported_board'));
    if (await destDir.exists()) {
      await destDir.delete(recursive: true);
    }
    await destDir.create(recursive: true);
    debugPrint('📦 Extracting to: ${destDir.path}');

    // 4. Extract files
    for (final file in archive) {
      final outPath = p.join(destDir.path, file.name);
      if (file.isFile) {
        final outFile = File(outPath);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
        //debugPrint('  ✨ Wrote $outPath');
      } else {
        await Directory(outPath).create(recursive: true);
      }
    }

    // 5. Determine root from manifest.json
    final manifestFile = File(p.join(destDir.path, 'manifest.json'));
    String rootName;
    if (await manifestFile.exists()) {
      try {
        final manifestJson = json.decode(await manifestFile.readAsString()) as Map<String, dynamic>;
        rootName = manifestJson['root'] as String;
        debugPrint('📖 Found manifest root: $rootName');
      } catch (e) {
        debugPrint('⚠️ Failed to parse manifest.json: $e');
        return null;
      }
    } else {
      debugPrint('⚠️ manifest.json not found, falling back to main_menu.obf');
      rootName = 'main_menu.obf';
    }

    // 6. Locate the .obf file
    final obfPath = p.join(destDir.path, rootName);
    final obfFile = File(obfPath);
    if (!await obfFile.exists()) {
      debugPrint('⚠️ Root board $rootName not found! Looking at $obfPath');
      return null;
    }

    return BoardImportResult(
      folderPath: destDir.path,
      obfPath: obfFile.path,
    );
  }
}
