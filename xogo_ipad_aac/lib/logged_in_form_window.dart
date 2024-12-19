import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class LoggedInFormWindow extends StatelessWidget {
  final String userName;
  final String userId;
  final VoidCallback onLogout;
  final VoidCallback onSwitchAccount;

  const LoggedInFormWindow({
    super.key,
    required this.userName,
    required this.userId,
    required this.onLogout,
    required this.onSwitchAccount,
  });

  String _appendTimestampToUrl(String url) {
    String separator = url.contains('?') ? '&' : '?';
    return '$url${separator}ts=${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<String?> _getAvatarURL() async {
    // Fetch the Firestore document to check if avatar_url is set
    DocumentSnapshot doc = await FirebaseFirestore.instance
        .collection('client_accounts')
        .doc(userId)
        .get();

    if (!doc.exists) {
      return null;
    }

    var data = doc.data() as Map<String, dynamic>;
    String? avatarUrlField = data['avatar_url'];
    if (avatarUrlField == null || avatarUrlField.isEmpty) {
      return null;
    }

    // If avatar_url is set in Firestore, fetch the actual download URL from Firebase Storage
    try {
      final ref = FirebaseStorage.instance.ref().child('avatars/$userId.jpg');
      String url = await ref.getDownloadURL();
      return _appendTimestampToUrl(url);
    } catch (e) {
      print("Error fetching avatar from Storage: $e");
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _getAvatarURL(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // Still loading avatar info
          return const Center(child: CircularProgressIndicator());
        }

        String? finalAvatarUrl = snapshot.data;

        Widget avatarWidget;
        if (finalAvatarUrl != null && finalAvatarUrl.isNotEmpty) {
          // Use NetworkImage with timestamped URL
          avatarWidget = CircleAvatar(
            radius: 40,
            backgroundColor: Colors.grey[800],
            backgroundImage: NetworkImage(finalAvatarUrl),
          );
        } else {
          // No avatar URL, show default Icon
          avatarWidget = CircleAvatar(
            radius: 40,
            backgroundColor: Colors.grey[800],
            child: const Icon(
              Icons.person,
              color: Colors.grey,
              size: 50,
            ),
          );
        }

        return Container(
          width: 500,
          constraints: const BoxConstraints(
            maxHeight: 400,
          ),
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Row: Logo on the left
              Row(
                children: [
                  Image.asset(
                    'assets/images/Xogo-Logo-New-Colors.png',
                    height: 40,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Avatar with checkmark icon if avatar exists
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  avatarWidget,
                  // The green checkmark overlay
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black87, width: 2),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Greeting text
              Text(
                "Hi, $userName",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 30),

              // Switch Account button (hollow style)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: onSwitchAccount,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    "Switch Account",
                    style: TextStyle(color: Colors.white, fontSize: 18),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Log Out button (green filled)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: onLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    "Log Out",
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
