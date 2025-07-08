import 'package:flutter/material.dart';

class SettingsButton extends StatefulWidget {
  final VoidCallback onImport;
  final VoidCallback onToggleEditMode;
  final VoidCallback onTextColor;
  final VoidCallback? onResetBuiltinBoard;
  final bool useSystemKeyboard;
  final ValueChanged<bool> onKeyboardToggle;

  const SettingsButton({
    super.key,
    required this.onImport,
    required this.onToggleEditMode,
    required this.onTextColor,
    this.onResetBuiltinBoard,
    required this.useSystemKeyboard,
    required this.onKeyboardToggle,
  });

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton> {
  late bool _currentUseSystemKeyboard;
  int _switchToggleCounter = 0;

  @override
  void initState() {
    super.initState();
    _currentUseSystemKeyboard = widget.useSystemKeyboard;
  }

  @override
  void didUpdateWidget(SettingsButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.useSystemKeyboard != widget.useSystemKeyboard) {
      // Immediately update state and force rebuild
      setState(() {
        _currentUseSystemKeyboard = widget.useSystemKeyboard;
        _switchToggleCounter++; // Force Switch widget rebuild
      });
    }
  }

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
        child: const Row(
          children: [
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
    
    // Calculate screen height and available space
    final screenHeight = MediaQuery.of(context).size.height;
    final spaceBelow = screenHeight - (pos.dy + size.height);
    
    // Approximate menu height (4 buttons + 1 toggle + spacings)
    const menuHeight = 320.0; // Estimated height
    
    // Position menu above button if not enough space below
    final menuTop = spaceBelow < menuHeight ? pos.dy - menuHeight : pos.dy;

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
              top: menuTop,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _menuButton(
                    icon: Icons.file_upload,
                    label: 'Import New Board',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onImport();
                    },
                  ),
                  const SizedBox(height: 8),
                  _menuButton(
                    icon: Icons.edit,
                    label: 'Edit Mode',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onToggleEditMode();
                    },
                  ),
                  const SizedBox(height: 8),
                  _menuButton(
                    icon: Icons.color_lens,
                    label: 'Text Color',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onTextColor();
                    },
                  ),
                  if (widget.onResetBuiltinBoard != null) ...[
                    const SizedBox(height: 8),
                    _menuButton(
                      icon: Icons.refresh,
                      label: 'Reset Built-in Board',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        widget.onResetBuiltinBoard!();
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                  _keyboardToggle(ctx),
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

  Widget _keyboardToggle(BuildContext context) {
    return Material(
      key: ValueKey('keyboard_toggle_${_currentUseSystemKeyboard}_$_switchToggleCounter'),
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: const Color.fromARGB(160, 0, 0, 0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.keyboard, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(
              'Custom',
              key: ValueKey('custom_text_${_currentUseSystemKeyboard}_$_switchToggleCounter'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _currentUseSystemKeyboard ? Colors.white54 : Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Switch(
              value: _currentUseSystemKeyboard,
              onChanged: (value) {
                // Check if widget is still mounted before calling setState
                if (!mounted) return;
                
                // Immediately update local state first
                setState(() {
                  _currentUseSystemKeyboard = value;
                });
                
                // Then notify parent - this will trigger a rebuild
                widget.onKeyboardToggle(value);
                
                // Close the settings menu
                Navigator.of(context).pop();
              },
              activeColor: Colors.white,
              activeTrackColor: Colors.green,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: Colors.grey,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 10),
            Text(
              'Native',
              key: ValueKey('native_text_${_currentUseSystemKeyboard}_$_switchToggleCounter'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _currentUseSystemKeyboard ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
