#!/usr/bin/env dart

import 'dart:io';
import 'dart:async';

/// Professional Flutter build runner with FontAwesome icon synchronization
/// 
/// This tool automatically fetches the latest FontAwesome icons and metadata
/// before each build to ensure the app has access to the most current icon set.
class FontAwesomeBuildRunner {
  static const String _scriptsPath = 'scripts/fetch_fontawesome_metadata.js';
  static const String _metadataPath = 'assets/icon_metadata.json';
  static const String _svgsPath = 'assets/svgs';
  
  /// Runs the complete build process with icon synchronization
  static Future<void> run(List<String> arguments) async {
    print('🚀 Starting FontAwesome-enabled Flutter build...');
    
    try {
      // Step 1: Check if Node.js is available
      await _checkNodeJs();
      
      // Step 2: Fetch latest FontAwesome icons and metadata
      if (await _shouldUpdateIcons()) {
        await _fetchFontAwesomeIcons();
      } else {
        print('✅ FontAwesome icons are up to date');
      }
      
      // Step 3: Proceed with Flutter build
      await _runFlutterBuild(arguments);
      
      print('🎉 Build completed successfully!');
      
    } catch (e) {
      print('❌ Build failed: $e');
      exit(1);
    }
  }
  
  /// Checks if Node.js is available for running the fetch script
  static Future<void> _checkNodeJs() async {
    try {
      final result = await Process.run('node', ['--version']);
      if (result.exitCode == 0) {
        print('✅ Node.js detected: ${result.stdout.toString().trim()}');
      } else {
        throw Exception('Node.js not available');
      }
    } catch (e) {
      throw Exception('Node.js is required for FontAwesome icon fetching. Please install Node.js.');
    }
  }
  
  /// Determines if icons should be updated based on cache age and environment
  static Future<bool> _shouldUpdateIcons() async {
    // Always update in CI/CD environments
    if (Platform.environment.containsKey('CI') || 
        Platform.environment.containsKey('GITHUB_ACTIONS')) {
      print('🔄 CI environment detected - forcing icon update');
      return true;
    }
    
    // Check if metadata file exists
    final metadataFile = File(_metadataPath);
    if (!await metadataFile.exists()) {
      print('🔄 Icon metadata not found - fetching icons');
      return true;
    }
    
    // Check if SVGs directory exists
    final svgsDir = Directory(_svgsPath);
    if (!await svgsDir.exists()) {
      print('🔄 SVG directory not found - fetching icons');
      return true;
    }
    
    // Check file age (update if older than 7 days)
    final lastModified = await metadataFile.lastModified();
    final daysSinceUpdate = DateTime.now().difference(lastModified).inDays;
    
    if (daysSinceUpdate > 7) {
      print('🔄 Icon cache is $daysSinceUpdate days old - updating');
      return true;
    }
    
    print('ℹ️  Icon cache is fresh ($daysSinceUpdate days old)');
    return false;
  }
  
  /// Executes the FontAwesome icon fetching script
  static Future<void> _fetchFontAwesomeIcons() async {
    print('📥 Fetching latest FontAwesome icons and metadata...');
    
    final stopwatch = Stopwatch()..start();
    
    try {
      final result = await Process.run(
        'node', 
        [_scriptsPath],
        workingDirectory: Directory.current.path,
      );
      
      if (result.exitCode == 0) {
        stopwatch.stop();
        print('✅ FontAwesome icons fetched successfully in ${stopwatch.elapsed.inSeconds}s');
        
        // Print any output from the script
        if (result.stdout.toString().isNotEmpty) {
          print('📋 Script output:');
          print(result.stdout);
        }
      } else {
        throw Exception('FontAwesome fetch failed with exit code ${result.exitCode}\\n${result.stderr}');
      }
      
    } catch (e) {
      throw Exception('Failed to execute FontAwesome fetch script: $e');
    }
  }
  
  /// Runs the Flutter build command with the provided arguments
  static Future<void> _runFlutterBuild(List<String> arguments) async {
    print('🔨 Running Flutter build...');
    
    // Default to 'flutter build apk' if no arguments provided
    List<String> buildArgs = arguments.isNotEmpty ? arguments : ['build', 'apk'];
    
    // Ensure 'flutter' is the first command
    if (buildArgs.first != 'flutter' && !buildArgs.contains('build')) {
      buildArgs = ['build', ...buildArgs];
    }
    
    try {
      final result = await Process.run(
        'flutter',
        buildArgs,
        workingDirectory: Directory.current.path,
      );
      
      // Print build output
      if (result.stdout.toString().isNotEmpty) {
        print(result.stdout);
      }
      
      if (result.stderr.toString().isNotEmpty) {
        print(result.stderr);
      }
      
      if (result.exitCode != 0) {
        throw Exception('Flutter build failed with exit code ${result.exitCode}');
      }
      
    } catch (e) {
      throw Exception('Flutter build execution failed: $e');
    }
  }
}

/// Entry point for the build runner
void main(List<String> arguments) async {
  await FontAwesomeBuildRunner.run(arguments);
}