import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class LoginFormWindow extends StatefulWidget {
  const LoginFormWindow({super.key});

  @override
  _LoginFormWindowState createState() => _LoginFormWindowState();
}

class _LoginFormWindowState extends State<LoginFormWindow> {
  final TextEditingController emailController = TextEditingController();
  bool _isLoading = false;
  String _statusMessage = "";
  bool _isError = false;
  String? _loginToken;
  Timer? _pollingTimer;

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 500,
      constraints: const BoxConstraints(maxHeight: 400),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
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
            const SizedBox(height: 5),

            // Avatar icon in center
            CircleAvatar(
              radius: 40,
              backgroundColor: Colors.grey[800],
              child: const Icon(
                Icons.person,
                color: Colors.grey,
                size: 50,
              ),
            ),

            const SizedBox(height: 10),

            // "Sign In / Register" text
            const Text(
              "Sign In / Register",
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            // Email input field
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                controller: emailController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: "Enter email address",
                  hintStyle: TextStyle(color: Colors.white54),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Status message
            if (_statusMessage.isNotEmpty)
              Text(
                _statusMessage,
                style: TextStyle(color: _isError ? Colors.red : Colors.white70),
                textAlign: TextAlign.center,
              ),

            const SizedBox(height: 20),

            // Send Confirmation Email Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _onSendLoginRequest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      )
                    : const Text(
                        "Send Confirmation Email",
                        style: TextStyle(fontSize: 18, color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onSendLoginRequest() async {
    String email = emailController.text.trim();

    // Validate email format
    if (email.isEmpty || !_isValidEmail(email)) {
      setState(() {
        _statusMessage = "Please enter a valid email.";
        _isError = true;
      });
      return;
    }

    // Check if caretaker email
    bool isCaretaker = await _checkIfCaretakerEmail(email);
    if (isCaretaker) {
      setState(() {
        _statusMessage = "This email is associated with a caretaker account. Please use a different email.";
        _isError = true;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = "Sending login request...";
      _isError = false;
    });

    final url = Uri.parse('https://loginrequest-pqqffneoia-uc.a.run.app');
    final response = await http.post(url, body: {'email': email});

    setState(() {
      _isLoading = false;
    });

    if (response.statusCode == 200) {
      final responseData = jsonDecode(response.body);
      if (responseData['loginToken'] != null) {
        _loginToken = responseData['loginToken'];
        setState(() {
          _statusMessage = "Login request sent! Check your email for approval...";
          _isError = false;
        });
        _startPollingForApproval(_loginToken!);
      } else {
        setState(() {
          _statusMessage = "Login token not received.";
          _isError = true;
        });
      }
    } else {
      setState(() {
        _statusMessage = "Error sending login request: ${response.body}";
        _isError = true;
      });
    }
  }

  bool _isValidEmail(String email) {
    // Simple regex for email validation
    final regex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
    return regex.hasMatch(email);
  }

  Future<bool> _checkIfCaretakerEmail(String email) async {
    // Query Firestore caretaker_accounts
    final snapshot = await FirebaseFirestore.instance
        .collection('caretaker_accounts')
        .where('email', isEqualTo: email)
        .get();

    return snapshot.docs.isNotEmpty;
  }

  void _startPollingForApproval(String loginToken) {
    // Poll Firestore every 5 seconds for approval
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _checkApprovalStatus(loginToken);
    });
  }

  Future<void> _checkApprovalStatus(String loginToken) async {
    DocumentSnapshot doc = await FirebaseFirestore.instance
        .collection('loginSessions')
        .doc(loginToken)
        .get();

    if (doc.exists) {
      var data = doc.data() as Map<String, dynamic>;
      bool approved = data['approved'] == true;
      if (approved) {
        // Approval detected
        _pollingTimer?.cancel();
        _pollingTimer = null;
        setState(() {
          _statusMessage = "Approval detected. Getting custom token...";
          _isError = false;
        });
        await _getCustomTokenAndSignIn(loginToken);
      }
    }
  }

  Future<void> _getCustomTokenAndSignIn(String loginToken) async {
    try {
      HttpsCallable getCustomTokenFunc =
          FirebaseFunctions.instance.httpsCallable('getCustomToken');
      final result = await getCustomTokenFunc.call({'token': loginToken});
      final data = result.data as Map<String, dynamic>;
      if (data.containsKey('customToken')) {
        String customToken = data['customToken'];

        setState(() {
          _statusMessage = "Signing in...";
          _isError = false;
        });

        UserCredential cred =
            await FirebaseAuth.instance.signInWithCustomToken(customToken);
        setState(() {
          _statusMessage = "User logged in: ${cred.user?.email ?? cred.user?.uid}";
          _isError = false;
        });
        // After sign-in, FirebaseAuth instance is updated,
        // causing parent LoginWindow to rebuild and show logged-in view.
      } else {
        setState(() {
          _statusMessage = "Custom token not found in function result.";
          _isError = true;
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = "Error getting custom token: $e";
        _isError = true;
      });
    }
  }
}
