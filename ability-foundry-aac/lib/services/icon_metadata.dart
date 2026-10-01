/// Icon metadata models for FontAwesome icons
/// 
/// These models represent the structure of icon metadata fetched from
/// FontAwesome's GraphQL API and cached locally for offline search.

import 'dart:convert';

/// Represents the complete icon metadata dataset
class IconMetadataCollection {
  final String version;
  final DateTime generated;
  final int totalIcons;
  final List<IconMetadata> icons;

  const IconMetadataCollection({
    required this.version,
    required this.generated,
    required this.totalIcons,
    required this.icons,
  });

  factory IconMetadataCollection.fromJson(Map<String, dynamic> json) {
    return IconMetadataCollection(
      version: json['version'] as String,
      generated: DateTime.parse(json['generated'] as String),
      totalIcons: json['totalIcons'] as int,
      icons: (json['icons'] as List<dynamic>)
          .map((item) => IconMetadata.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'generated': generated.toIso8601String(),
      'totalIcons': totalIcons,
      'icons': icons.map((icon) => icon.toJson()).toList(),
    };
  }

  /// Creates a collection from JSON string
  factory IconMetadataCollection.fromJsonString(String jsonString) {
    final Map<String, dynamic> json = jsonDecode(jsonString);
    return IconMetadataCollection.fromJson(json);
  }

  /// Converts collection to JSON string
  String toJsonString() {
    return jsonEncode(toJson());
  }
}

/// Represents metadata for a single icon
class IconMetadata {
  final String id;
  final String label;
  final String? unicode;
  final List<String> styles;
  final List<String> keywords;
  final List<String> categories;
  final List<String> tags;
  final List<String> aliases;
  final List<String> searchTerms;
  final List<String> availableStyles;
  final List<String> localPaths;
  final bool isFree;
  final bool isPro;

  const IconMetadata({
    required this.id,
    required this.label,
    this.unicode,
    required this.styles,
    required this.keywords,
    required this.categories,
    required this.tags,
    required this.aliases,
    required this.searchTerms,
    required this.availableStyles,
    required this.localPaths,
    required this.isFree,
    required this.isPro,
  });

  factory IconMetadata.fromJson(Map<String, dynamic> json) {
    return IconMetadata(
      id: json['id'] as String,
      label: json['label'] as String,
      unicode: json['unicode'] as String?,
      styles: List<String>.from(json['styles'] as List? ?? []),
      keywords: List<String>.from(json['keywords'] as List? ?? []),
      categories: List<String>.from(json['categories'] as List? ?? []),
      tags: List<String>.from(json['tags'] as List? ?? []),
      aliases: List<String>.from(json['aliases'] as List? ?? []),
      searchTerms: List<String>.from(json['searchTerms'] as List? ?? []),
      availableStyles: List<String>.from(json['availableStyles'] as List? ?? []),
      localPaths: List<String>.from(json['localPaths'] as List? ?? []),
      isFree: json['isFree'] as bool? ?? false,
      isPro: json['isPro'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'unicode': unicode,
      'styles': styles,
      'keywords': keywords,
      'categories': categories,
      'tags': tags,
      'aliases': aliases,
      'searchTerms': searchTerms,
      'availableStyles': availableStyles,
      'localPaths': localPaths,
      'isFree': isFree,
      'isPro': isPro,
    };
  }

  /// Gets all searchable text for this icon
  List<String> get allSearchableText {
    final Set<String> searchable = <String>{};
    
    // Add primary identifiers
    searchable.add(id);
    searchable.add(label);
    
    // Add all keyword lists
    searchable.addAll(keywords);
    searchable.addAll(categories);
    searchable.addAll(tags);
    searchable.addAll(aliases);
    searchable.addAll(searchTerms);
    
    return searchable.toList();
  }

  /// Gets the best local SVG path for this icon
  String? get primaryLocalPath {
    if (localPaths.isEmpty) return null;
    
    // Prefer solid style, then regular, then any available
    for (final path in localPaths) {
      if (path.contains('/solid/')) return path;
    }
    for (final path in localPaths) {
      if (path.contains('/regular/')) return path;
    }
    
    return localPaths.first;
  }

  /// Gets local path for a specific style
  String? getLocalPathForStyle(String style) {
    return localPaths.firstWhere(
      (path) => path.contains('/$style/'),
      orElse: () => primaryLocalPath ?? '',
    );
  }

  /// Checks if this icon matches a search query
  bool matchesQuery(String query) {
    if (query.isEmpty) return true;
    
    final lowercaseQuery = query.toLowerCase().trim();
    
    // Check if any searchable text contains the query
    return allSearchableText.any(
      (text) => text.toLowerCase().contains(lowercaseQuery),
    );
  }

  /// Calculates relevance score for a search query (0.0 to 1.0)
  double calculateRelevanceScore(String query) {
    if (query.isEmpty) return 0.0;
    
    final lowercaseQuery = query.toLowerCase().trim();
    double score = 0.0;
    
    // Exact ID match gets highest score
    if (id.toLowerCase() == lowercaseQuery) return 1.0;
    
    // Exact label match gets very high score
    if (label.toLowerCase() == lowercaseQuery) return 0.95;
    
    // Exact alias match gets high score
    if (aliases.any((alias) => alias.toLowerCase() == lowercaseQuery)) {
      return 0.9;
    }
    
    // Check for starts-with matches (higher score)
    if (id.toLowerCase().startsWith(lowercaseQuery)) score += 0.8;
    if (label.toLowerCase().startsWith(lowercaseQuery)) score += 0.7;
    
    // Check categories and tags (medium score)
    if (categories.any((cat) => cat.toLowerCase().contains(lowercaseQuery))) {
      score += 0.6;
    }
    if (tags.any((tag) => tag.toLowerCase().contains(lowercaseQuery))) {
      score += 0.5;
    }
    
    // Check keywords and search terms (lower score)
    if (keywords.any((keyword) => keyword.toLowerCase().contains(lowercaseQuery))) {
      score += 0.4;
    }
    if (searchTerms.any((term) => term.toLowerCase().contains(lowercaseQuery))) {
      score += 0.3;
    }
    
    // General contains match (lowest score)
    if (allSearchableText.any((text) => text.toLowerCase().contains(lowercaseQuery))) {
      score += 0.1;
    }
    
    return score.clamp(0.0, 1.0);
  }

  @override
  String toString() {
    return 'IconMetadata(id: $id, label: $label, keywords: ${keywords.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is IconMetadata && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Represents a search result with relevance scoring
class IconSearchResult {
  final IconMetadata icon;
  final double relevanceScore;
  final List<String> matchedTerms;

  const IconSearchResult({
    required this.icon,
    required this.relevanceScore,
    required this.matchedTerms,
  });

  /// Creates a search result from an icon and query
  factory IconSearchResult.fromIconAndQuery(IconMetadata icon, String query) {
    final score = icon.calculateRelevanceScore(query);
    final matchedTerms = _findMatchedTerms(icon, query);
    
    return IconSearchResult(
      icon: icon,
      relevanceScore: score,
      matchedTerms: matchedTerms,
    );
  }

  /// Finds which terms in the icon matched the query
  static List<String> _findMatchedTerms(IconMetadata icon, String query) {
    if (query.isEmpty) return [];
    
    final lowercaseQuery = query.toLowerCase().trim();
    final matchedTerms = <String>[];
    
    for (final text in icon.allSearchableText) {
      if (text.toLowerCase().contains(lowercaseQuery)) {
        matchedTerms.add(text);
      }
    }
    
    return matchedTerms;
  }

  @override
  String toString() {
    return 'IconSearchResult(icon: ${icon.id}, score: ${relevanceScore.toStringAsFixed(2)})';
  }
}

/// Search options for customizing icon search behavior
class IconSearchOptions {
  final int maxResults;
  final double minRelevanceScore;
  final bool includeProIcons;
  final List<String>? filterByCategories;
  final List<String>? filterByStyles;
  final bool sortByRelevance;

  const IconSearchOptions({
    this.maxResults = 50,
    this.minRelevanceScore = 0.1,
    this.includeProIcons = true,
    this.filterByCategories,
    this.filterByStyles,
    this.sortByRelevance = true,
  });

  /// Default search options for most use cases
  static const IconSearchOptions defaultOptions = IconSearchOptions();

  /// Search options optimized for free icons only
  static const IconSearchOptions freeOnly = IconSearchOptions(
    includeProIcons: false,
  );

  /// Search options for getting top results only
  static const IconSearchOptions topResults = IconSearchOptions(
    maxResults: 20,
    minRelevanceScore: 0.3,
  );
}