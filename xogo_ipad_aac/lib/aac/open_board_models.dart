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

class OpenBoardLoad {
  final String? id;
  final String? url;
  final String? dataUrl;
  final String? path;

  OpenBoardLoad({this.id, this.url, this.dataUrl, this.path});

  factory OpenBoardLoad.fromJson(Map<String, dynamic> json) {
    return OpenBoardLoad(
      id: json['id']?.toString(),
      url: json['url']?.toString(),
      dataUrl: json['data_url']?.toString(),
      path: json['path']?.toString(),
    );
  }
}

class OpenBoardButton {
  final String id;
  final String label;
  final String? imageId;
  final String? backgroundColorString;
  final OpenBoardLoad? loadBoard;

  OpenBoardButton({
    required this.id,
    required this.label,
    this.imageId,
    this.backgroundColorString,
    this.loadBoard,
  });

  factory OpenBoardButton.fromJson(Map<String, dynamic> json) {
    // If "load_board" is present, parse it; else null
    OpenBoardLoad? loadBoard;
    if (json['load_board'] != null) {
      loadBoard = OpenBoardLoad.fromJson(json['load_board']);
    }

    return OpenBoardButton(
      id: json['id']?.toString() ?? '???',
      label: json['label']?.toString() ?? '???',
      imageId: json['image_id']?.toString(),
      backgroundColorString: json['background_color']?.toString(),
      loadBoard: loadBoard,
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
