/// Professional icon search service with local caching and fuzzy search
/// 
/// This service loads FontAwesome icon metadata from a local JSON file
/// and provides fast, offline fuzzy search capabilities.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'icon_metadata.dart';

/// Exception thrown when icon search service encounters an error
class IconSearchException implements Exception {
  final String message;
  final dynamic originalError;

  const IconSearchException(this.message, [this.originalError]);

  @override
  String toString() => 'IconSearchException: $message';
}

/// Service for searching FontAwesome icons with advanced fuzzy matching
class IconSearchService {
  static IconSearchService? _instance;
  static final Completer<IconSearchService> _initCompleter = Completer<IconSearchService>();

  IconMetadataCollection? _metadataCollection;
  Map<String, IconMetadata>? _iconIndex;
  Map<String, List<IconMetadata>>? _categoryIndex;
  Map<String, List<IconMetadata>>? _keywordIndex;
  
  bool _isInitialized = false;
  bool _isInitializing = false;

  /// Private constructor for singleton pattern
  IconSearchService._();

  /// Gets the singleton instance, initializing if necessary
  static Future<IconSearchService> getInstance() async {
    if (_instance != null && _instance!._isInitialized) {
      return _instance!;
    }

    if (_initCompleter.isCompleted) {
      return _initCompleter.future;
    }

    _instance ??= IconSearchService._();
    
    if (!_instance!._isInitializing) {
      _instance!._isInitializing = true;
      try {
        await _instance!._initialize();
        _instance!._isInitialized = true;
        _initCompleter.complete(_instance!);
      } catch (error) {
        _instance!._isInitializing = false;
        _initCompleter.completeError(error);
        throw IconSearchException('Failed to initialize icon search service', error);
      }
    }

    return _initCompleter.future;
  }

  /// Synchronously gets the instance if already initialized
  static IconSearchService? get instanceIfInitialized {
    return _instance?._isInitialized == true ? _instance : null;
  }

  /// Checks if the service is ready to use
  bool get isReady => _isInitialized && _metadataCollection != null;

  /// Gets the number of available icons
  int get totalIconCount => _metadataCollection?.totalIcons ?? 0;

  /// Gets the metadata collection version
  String get version => _metadataCollection?.version ?? 'unknown';

  /// Gets the metadata generation date
  DateTime? get generatedDate => _metadataCollection?.generated;

  /// Initializes the service by loading metadata from assets
  Future<void> _initialize() async {
    try {
      debugPrint('🔍 Initializing IconSearchService...');
      
      await _loadMetadata();
      await _buildIndices();
      
      debugPrint('✅ IconSearchService initialized successfully');
      debugPrint('📊 Loaded $totalIconCount icons from version $version');
      
    } catch (error) {
      debugPrint('❌ Failed to initialize IconSearchService: $error');
      rethrow;
    }
  }

  /// Loads icon metadata from the JSON asset file
  Future<void> _loadMetadata() async {
    try {
      debugPrint('📁 Loading icon metadata from assets...');
      
      final String jsonString = await rootBundle.loadString('assets/icon_metadata.json');
      _metadataCollection = IconMetadataCollection.fromJsonString(jsonString);
      
      debugPrint('✅ Metadata loaded: ${_metadataCollection!.totalIcons} icons');
      
    } catch (error) {
      if (error is FlutterError && error.message.contains('Unable to load asset')) {
        throw IconSearchException(
          'Icon metadata file not found. Please run: node scripts/fetch_fontawesome_metadata.js',
          error,
        );
      }
      throw IconSearchException('Failed to load icon metadata', error);
    }
  }

  /// Builds search indices for fast lookups
  Future<void> _buildIndices() async {
    if (_metadataCollection == null) return;

    debugPrint('🔨 Building search indices...');
    
    final icons = _metadataCollection!.icons;
    
    // Build icon ID index
    _iconIndex = {
      for (final icon in icons) icon.id: icon,
    };

    // Build category index
    _categoryIndex = <String, List<IconMetadata>>{};
    for (final icon in icons) {
      for (final category in icon.categories) {
        _categoryIndex!.putIfAbsent(category.toLowerCase(), () => []).add(icon);
      }
    }

    // Build keyword index for faster searches
    _keywordIndex = <String, List<IconMetadata>>{};
    for (final icon in icons) {
      for (final keyword in icon.keywords) {
        _keywordIndex!.putIfAbsent(keyword.toLowerCase(), () => []).add(icon);
      }
      for (final term in icon.searchTerms) {
        _keywordIndex!.putIfAbsent(term.toLowerCase(), () => []).add(icon);
      }
    }
    
    debugPrint('✅ Indices built: ${_iconIndex!.length} icons, ${_categoryIndex!.length} categories, ${_keywordIndex!.length} keywords');
  }

  /// Searches for icons using fuzzy matching
  Future<List<IconSearchResult>> searchIcons(
    String query, {
    IconSearchOptions options = IconSearchOptions.defaultOptions,
  }) async {
    if (!isReady) {
      throw IconSearchException('Service not initialized. Call getInstance() first.');
    }

    if (query.trim().isEmpty) {
      return _getAllIcons(options);
    }

    return _performSearch(query.trim(), options);
  }

  /// Gets all icons with optional filtering
  List<IconSearchResult> _getAllIcons(IconSearchOptions options) {
    final icons = _metadataCollection!.icons
        .where((icon) => _passesFilters(icon, options))
        .map((icon) => IconSearchResult(
              icon: icon,
              relevanceScore: 0.5, // Neutral score for all icons
              matchedTerms: [],
            ))
        .toList();

    if (options.sortByRelevance) {
      icons.sort((a, b) => a.icon.label.compareTo(b.icon.label));
    }

    return icons.take(options.maxResults).toList();
  }

  /// Performs the actual search with ranking
  List<IconSearchResult> _performSearch(String query, IconSearchOptions options) {
    final lowercaseQuery = query.toLowerCase();
    final results = <IconSearchResult>[];

    // Step 1: Fast keyword index lookup
    final candidateIcons = <IconMetadata>{};
    
    // Check exact keyword matches
    _keywordIndex!.forEach((keyword, icons) {
      if (keyword.contains(lowercaseQuery)) {
        candidateIcons.addAll(icons);
      }
    });

    // Step 2: Fallback to full search if no keyword matches
    if (candidateIcons.isEmpty) {
      candidateIcons.addAll(_metadataCollection!.icons);
    }

    // Step 3: Score and filter candidates
    for (final icon in candidateIcons) {
      if (!_passesFilters(icon, options)) continue;

      final score = icon.calculateRelevanceScore(query);
      if (score >= options.minRelevanceScore) {
        results.add(IconSearchResult.fromIconAndQuery(icon, query));
      }
    }

    // Step 4: Sort by relevance and limit results
    if (options.sortByRelevance) {
      results.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));
    }

    return results.take(options.maxResults).toList();
  }

  /// Checks if an icon passes the given filters
  bool _passesFilters(IconMetadata icon, IconSearchOptions options) {
    // Check pro/free filter
    if (!options.includeProIcons && icon.isPro && !icon.isFree) {
      return false;
    }

    // Check category filter
    if (options.filterByCategories != null && options.filterByCategories!.isNotEmpty) {
      final hasMatchingCategory = icon.categories.any(
        (category) => options.filterByCategories!.contains(category.toLowerCase()),
      );
      if (!hasMatchingCategory) return false;
    }

    // Check style filter
    if (options.filterByStyles != null && options.filterByStyles!.isNotEmpty) {
      final hasMatchingStyle = icon.availableStyles.any(
        (style) => options.filterByStyles!.contains(style.toLowerCase()),
      );
      if (!hasMatchingStyle) return false;
    }

    return true;
  }

  /// Gets an icon by its exact ID
  IconMetadata? getIconById(String iconId) {
    if (!isReady) return null;
    return _iconIndex![iconId];
  }

  /// Gets all available categories
  List<String> getAvailableCategories() {
    if (!isReady) return [];
    return _categoryIndex!.keys.toList()..sort();
  }

  /// Gets icons in a specific category
  List<IconMetadata> getIconsByCategory(String category) {
    if (!isReady) return [];
    return _categoryIndex![category.toLowerCase()] ?? [];
  }

  /// Gets icon suggestions based on partial input
  Future<List<String>> getSuggestions(String partialQuery, {int maxSuggestions = 10}) async {
    if (!isReady || partialQuery.trim().isEmpty) return [];

    final query = partialQuery.toLowerCase().trim();
    final suggestions = <String>{};

    // Get suggestions from keywords
    for (final keyword in _keywordIndex!.keys) {
      if (keyword.startsWith(query) && keyword != query) {
        suggestions.add(keyword);
        if (suggestions.length >= maxSuggestions) break;
      }
    }

    // Get suggestions from categories
    for (final category in _categoryIndex!.keys) {
      if (category.startsWith(query) && category != query) {
        suggestions.add(category);
        if (suggestions.length >= maxSuggestions) break;
      }
    }

    return suggestions.take(maxSuggestions).toList()..sort();
  }

  /// Preloads common search terms for better performance
  Future<void> preloadCommonSearches() async {
    if (!isReady) return;

    final commonTerms = [
      'arrow', 'user', 'file', 'home', 'settings', 'search', 'heart',
      'star', 'food', 'animal', 'transport', 'technology', 'business',
      'medical', 'sports', 'weather', 'music', 'communication'
    ];

    for (final term in commonTerms) {
      await searchIcons(term, options: const IconSearchOptions(maxResults: 5));
    }

    debugPrint('✅ Preloaded ${commonTerms.length} common search terms');
  }

  /// Clears all cached data and reinitializes
  Future<void> refresh() async {
    _metadataCollection = null;
    _iconIndex = null;
    _categoryIndex = null;
    _keywordIndex = null;
    _isInitialized = false;
    _isInitializing = false;

    await _initialize();
  }

  /// Gets debug information about the service
  Map<String, dynamic> getDebugInfo() {
    return {
      'isInitialized': _isInitialized,
      'isReady': isReady,
      'totalIcons': totalIconCount,
      'version': version,
      'generatedDate': generatedDate?.toIso8601String(),
      'categoriesCount': _categoryIndex?.length ?? 0,
      'keywordsCount': _keywordIndex?.length ?? 0,
    };
  }
}