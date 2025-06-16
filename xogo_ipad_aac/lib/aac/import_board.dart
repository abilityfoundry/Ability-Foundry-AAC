// import_board.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the result of a board import: folder, .obf path, name and ID
class BoardImportResult {
  final String id;
  final String name;
  final String folderPath;
  final String obfPath;

  BoardImportResult({
    required this.id,
    required this.name,
    required this.folderPath, 
    required this.obfPath
  });

  /// Convert to/from JSON for persistence
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'folderPath': folderPath,
    'obfPath': obfPath,
  };

  static BoardImportResult fromJson(Map<String, dynamic> json) => BoardImportResult(
    id: json['id'],
    name: json['name'],
    folderPath: json['folderPath'],
    obfPath: json['obfPath'],
  );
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

    // 3. Prepare unique destination directory with timestamp
    final docDir = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final boardId = 'imported_board_$timestamp';
    final destDir = Directory(p.join(docDir.path, 'imported_boards', boardId));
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

    // 5. Determine root from manifest.json and extract board name
    final manifestFile = File(p.join(destDir.path, 'manifest.json'));
    String rootName;
    String boardName = 'Imported Board';
    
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

    // 6. Locate the .obf file and extract board name
    final obfPath = p.join(destDir.path, rootName);
    final obfFile = File(obfPath);
    if (!await obfFile.exists()) {
      debugPrint('⚠️ Root board $rootName not found! Looking at $obfPath');
      return null;
    }

    // 7. Try to extract board name from the OBF file
    try {
      final obfContent = await obfFile.readAsString();
      final obfJson = json.decode(obfContent) as Map<String, dynamic>;
      if (obfJson.containsKey('name')) {
        boardName = obfJson['name'] as String;
      }
      debugPrint('📝 Board name: $boardName');
    } catch (e) {
      debugPrint('⚠️ Could not extract board name from OBF: $e');
      // Use filename as fallback
      boardName = p.basenameWithoutExtension(pickedPath);
    }

    debugPrint('🔧 Creating BoardImportResult...');
    final importResult = BoardImportResult(
      id: boardId,
      name: boardName,
      folderPath: destDir.path,
      obfPath: obfFile.path,
    );

    debugPrint('💾 Saving to persistent storage...');
    // Save to persistent storage with retry logic
    try {
      await _saveImportedBoard(importResult);
      debugPrint('✅ Import completed successfully');
    } catch (e) {
      debugPrint('⚠️ Failed to save to SharedPreferences: $e');
      debugPrint('⚠️ Continuing with import anyway - will retry save later');
      // Don't fail the import just because of SharedPreferences issues
    }
    
    return importResult;
  }

  /// Save imported board info to SharedPreferences with retry logic
  static Future<void> _saveImportedBoard(BoardImportResult board) async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      try {
        debugPrint('💾 Getting SharedPreferences instance (attempt $attempt)...');
        final prefs = await SharedPreferences.getInstance();
        
        debugPrint('💾 Loading existing imported boards...');
        final importedBoards = await getImportedBoards();
        
        debugPrint('💾 Adding new board to list (current count: ${importedBoards.length})...');
        importedBoards.add(board);
        
        debugPrint('💾 Converting to JSON...');
        final boardsJson = importedBoards.map((b) => b.toJson()).toList();
        
        debugPrint('💾 Saving to SharedPreferences...');
        await prefs.setString('imported_boards', json.encode(boardsJson));
        
        debugPrint('💾 Save completed successfully!');
        return; // Success, exit retry loop
        
      } catch (e) {
        debugPrint('⚠️ SharedPreferences attempt $attempt failed: $e');
        if (attempt == 3) {
          debugPrint('❌ All SharedPreferences attempts failed, giving up');
          rethrow; // Rethrow on final attempt
        }
        
        // Wait a bit before retrying
        await Future.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
  }

  /// Get all imported boards from SharedPreferences with fallback to filesystem scan
  static Future<List<BoardImportResult>> getImportedBoards() async {
    try {
      debugPrint('📖 Getting SharedPreferences for loading boards...');
      final prefs = await SharedPreferences.getInstance();
      
      debugPrint('📖 Getting boards JSON string...');
      final boardsJson = prefs.getString('imported_boards');
      
      if (boardsJson == null) {
        debugPrint('📖 No existing boards found in SharedPreferences, scanning filesystem...');
        return await _scanFilesystemForBoards();
      }
      
      debugPrint('📖 Parsing JSON...');
      final boardsList = json.decode(boardsJson) as List;
      
      debugPrint('📖 Converting to BoardImportResult objects...');
      final results = boardsList.map((b) => BoardImportResult.fromJson(b)).toList();
      
      debugPrint('📖 Loaded ${results.length} existing boards from SharedPreferences');
      return results;
    } catch (e) {
      debugPrint('⚠️ Error loading from SharedPreferences: $e');
      debugPrint('🔄 Falling back to filesystem scan...');
      return await _scanFilesystemForBoards();
    }
  }

  /// Fallback method to scan filesystem for imported boards when SharedPreferences fails
  static Future<List<BoardImportResult>> _scanFilesystemForBoards() async {
    try {
      debugPrint('🔍 Scanning filesystem for imported boards...');
      final docDir = await getApplicationDocumentsDirectory();
      final importedBoardsDir = Directory(p.join(docDir.path, 'imported_boards'));
      
      if (!await importedBoardsDir.exists()) {
        debugPrint('📂 No imported_boards directory found');
        return [];
      }

      final results = <BoardImportResult>[];
      
      await for (final entity in importedBoardsDir.list()) {
        if (entity is Directory) {
          try {
            final boardId = p.basename(entity.path);
            debugPrint('🔍 Scanning board directory: $boardId');
            
            // Look for manifest.json to get the root board
            final manifestFile = File(p.join(entity.path, 'manifest.json'));
            String rootObfName = 'main_menu.obf'; // fallback
            
            if (await manifestFile.exists()) {
              final manifestContent = await manifestFile.readAsString();
              final manifestJson = json.decode(manifestContent) as Map<String, dynamic>;
              rootObfName = manifestJson['root'] as String? ?? 'main_menu.obf';
            }
            
            final obfFile = File(p.join(entity.path, rootObfName));
            if (await obfFile.exists()) {
              // Try to extract board name
              String boardName = 'Imported Board';
              try {
                final obfContent = await obfFile.readAsString();
                final obfJson = json.decode(obfContent) as Map<String, dynamic>;
                boardName = obfJson['name'] as String? ?? boardName;
              } catch (e) {
                debugPrint('⚠️ Could not extract name from $rootObfName: $e');
              }
              
              final boardResult = BoardImportResult(
                id: boardId,
                name: boardName,
                folderPath: entity.path,
                obfPath: obfFile.path,
              );
              
              results.add(boardResult);
              debugPrint('✅ Found board: $boardName at ${entity.path}');
            }
          } catch (e) {
            debugPrint('⚠️ Error processing directory ${entity.path}: $e');
          }
        }
      }
      
      debugPrint('🔍 Filesystem scan complete: found ${results.length} boards');
      return results;
    } catch (e) {
      debugPrint('❌ Filesystem scan failed: $e');
      return [];
    }
  }

  /// Delete an imported board by ID
  static Future<bool> deleteImportedBoard(String boardId) async {
    try {
      // 1. Get current boards list
      final importedBoards = await getImportedBoards();
      final matchingBoards = importedBoards.where((b) => b.id == boardId);
      
      if (matchingBoards.isEmpty) {
        debugPrint('⚠️ Board with ID $boardId not found');
        return false;
      }
      
      final boardToDelete = matchingBoards.first;

      // 2. Delete the board directory
      final boardDir = Directory(boardToDelete.folderPath);
      if (await boardDir.exists()) {
        await boardDir.delete(recursive: true);
        debugPrint('🗑️ Deleted board directory: ${boardToDelete.folderPath}');
      }

      // 3. Remove from the list and save
      importedBoards.removeWhere((b) => b.id == boardId);
      
      final prefs = await SharedPreferences.getInstance();
      if (importedBoards.isEmpty) {
        await prefs.remove('imported_boards');
      } else {
        final boardsJson = importedBoards.map((b) => b.toJson()).toList();
        await prefs.setString('imported_boards', json.encode(boardsJson));
      }

      debugPrint('✅ Successfully deleted board: ${boardToDelete.name}');
      return true;
    } catch (e) {
      debugPrint('❌ Error deleting board $boardId: $e');
      return false;
    }
  }

  /// Clean up orphaned board directories
  static Future<void> cleanupOrphanedBoards() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final importedBoardsDir = Directory(p.join(docDir.path, 'imported_boards'));
      
      if (!await importedBoardsDir.exists()) return;

      final validBoardIds = (await getImportedBoards()).map((b) => b.id).toSet();
      
      await for (final entity in importedBoardsDir.list()) {
        if (entity is Directory) {
          final dirName = p.basename(entity.path);
          if (!validBoardIds.contains(dirName)) {
            await entity.delete(recursive: true);
            debugPrint('🧹 Cleaned up orphaned directory: $dirName');
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error during cleanup: $e');
    }
  }
}
