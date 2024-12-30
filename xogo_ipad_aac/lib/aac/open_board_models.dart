class OpenBoard {
  final String id;
  final String name;
  final List<OpenBoardButton> buttons;
  final OpenBoardGrid grid;
  final List<OpenBoardImage> images;

  OpenBoard({
    required this.id,
    required this.name,
    required this.buttons,
    required this.grid,
    required this.images,
  });

  factory OpenBoard.fromJson(Map<String, dynamic> json) {
    return OpenBoard(
      // Safely turn id into a string
      id: json['id']?.toString() ?? '???',
      name: json['name']?.toString() ?? 'Unnamed Board',
      buttons: (json['buttons'] as List)
          .map((b) => OpenBoardButton.fromJson(b as Map<String, dynamic>))
          .toList(),
      grid: OpenBoardGrid.fromJson(json['grid'] as Map<String, dynamic>),
      images: (json['images'] as List)
          .map((i) => OpenBoardImage.fromJson(i as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OpenBoardButton {
  final String id;
  final String label;
  final String? imageId;
  final String? backgroundColorString;   // e.g. "rgb(255, 255, 170)" or "rgba(200, 255, 255, 0.2)"

  OpenBoardButton({
    required this.id,
    required this.label,
    this.imageId,
    this.backgroundColorString,
  });

  factory OpenBoardButton.fromJson(Map<String, dynamic> json) {
    return OpenBoardButton(
      // Force ID to a string
      id: json['id']?.toString() ?? '???',
      label: json['label']?.toString() ?? '???',
      imageId: json['image_id']?.toString(),
      backgroundColorString: json['background_color']?.toString(),
    );
  }
}

class OpenBoardGrid {
  final int rows;
  final int columns;
  final List<List<String?>> order;

  OpenBoardGrid({
    required this.rows,
    required this.columns,
    required this.order,
  });

  factory OpenBoardGrid.fromJson(Map<String, dynamic> json) {
    final rawOrder = json['order'] as List<dynamic>;
    final orderList = rawOrder.map((row) {
      final rowItems = row as List<dynamic>;
      return rowItems.map((item) => item?.toString()).toList();
    }).toList();

    return OpenBoardGrid(
      rows: (json['rows'] as num).toInt(),
      columns: (json['columns'] as num).toInt(),
      order: orderList,
    );
  }
}

class OpenBoardImage {
  final String id;
  final String? path;
  final String? url;

  OpenBoardImage({
    required this.id,
    this.path,
    this.url,
  });

  factory OpenBoardImage.fromJson(Map<String, dynamic> json) {
    return OpenBoardImage(
      id: json['id']?.toString() ?? '???',
      path: json['path']?.toString(),
      url: json['url']?.toString(),
    );
  }

  get contentType => null;
}
