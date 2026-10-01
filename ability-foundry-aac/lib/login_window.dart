import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ability_foundry_aac/login_form_window.dart';
import 'package:ability_foundry_aac/logged_in_form_window.dart';

class LoginWindow extends StatefulWidget {
  const LoginWindow({super.key});

  @override
  _LoginWindowState createState() => _LoginWindowState();
}

class _LoginWindowState extends State<LoginWindow> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.active) {
          User? user = userSnapshot.data;
          if (user != null) {
            final userName = user.email ?? user.uid;
            // Just pass the userName and userId to LoggedInFormWindow
            return LoggedInFormWindow(
              userName: userName,
              userId: user.uid,
              onLogout: _signOut,
              onSwitchAccount: () {
                // Currently does nothing
              },
            );
          } else {
            return const LoginFormWindow();
          }
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }

  void _signOut() async {
    await FirebaseAuth.instance.signOut();
    // StreamBuilder rebuilds on auth change
  }
}
