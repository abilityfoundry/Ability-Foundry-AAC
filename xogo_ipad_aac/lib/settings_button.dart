import 'package:flutter/material.dart';

class SettingsButton extends StatelessWidget {
  final VoidCallback onImport;
  final VoidCallback onToggleEditMode;
  final VoidCallback onTextColor;
  final VoidCallback? onResetBuiltinBoard;

  const SettingsButton({
    Key? key,
    required this.onImport,
    required this.onToggleEditMode,
    required this.onTextColor,
    this.onResetBuiltinBoard,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.black26,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        ),
        onPressed: () => _showMenu(context),
        child: Row(
          children: const [
            Icon(Icons.settings, size: 20),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMenu(BuildContext context) {
    final renderBox = context.findRenderObject() as RenderBox;
    final pos = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Settings Menu',
      barrierColor: Colors.black.withOpacity(0.3),
      pageBuilder: (ctx, a1, a2) {
        return Stack(
          children: [
            Positioned(
              left: pos.dx + size.width,
              top: pos.dy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _menuButton(
                    icon: Icons.file_upload,
                    label: 'Import New Board',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      onImport();
                    },
                  ),
                  const SizedBox(height: 8),
                  _menuButton(
                    icon: Icons.edit,
                    label: 'Edit Mode',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      onToggleEditMode();
                    },
                  ),
                  const SizedBox(height: 8),
                  _menuButton(
                    icon: Icons.color_lens,
                    label: 'Text Color',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      onTextColor();
                    },
                  ),
                  if (onResetBuiltinBoard != null) ...[
                    const SizedBox(height: 8),
                    _menuButton(
                      icon: Icons.refresh,
                      label: 'Reset Built-in Board',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        onResetBuiltinBoard!();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _menuButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color.fromARGB(160, 0, 0, 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
      ),
    );
  }
}
