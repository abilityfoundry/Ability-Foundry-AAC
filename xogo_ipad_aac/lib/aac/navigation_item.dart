// lib/aac/navigation_item.dart

/// Represents a navigation item in the left sidebar
class NavigationItem {
  final String id;
  final String label;
  final String? iconPath; // Path to the icon asset
  final String boardPath; // Path to the .obf file
  final String folderPath; // Base folder path for assets
  final bool isBuiltIn; // Whether this is a built-in board or imported
  
  const NavigationItem({
    required this.id,
    required this.label,
    this.iconPath,
    required this.boardPath,
    required this.folderPath,
    this.isBuiltIn = true,
  });

  @override
  String toString() {
    return 'NavigationItem(id: $id, label: $label, boardPath: $boardPath)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NavigationItem && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}