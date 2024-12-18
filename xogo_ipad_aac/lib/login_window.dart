import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class LoginWindow extends StatefulWidget {
  const LoginWindow({Key? key}) : super(key: key);

  @override
  _LoginWindowState createState() => _LoginWindowState();
}

class _LoginWindowState extends State<LoginWindow> {
  final TextEditingController _emailController = TextEditingController();

  bool _isLoading = false;
  String _statusMessage = "";
  String? _loginToken;
  Timer? _pollingTimer;

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    User? user = FirebaseAuth.instance.currentUser;
    return Container(
      width: 300,
      child: user != null ? _buildLoggedInView(user) : _buildLoginForm(),
    );
  }

  Widget _buildLoginForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Login",
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 20),
        TextField(
          controller: _emailController,
          decoration: InputDecoration(
            labelText: "Email",
            border: OutlineInputBorder(),
          ),
          style: TextStyle(
            color: Colors.white, 
            fontSize: 16, 
          ),
        ),
        SizedBox(height: 20),
        _isLoading
            ? CircularProgressIndicator()
            : ElevatedButton(
                onPressed: _onSendLoginRequest,
                child: Text("Send Login Request"),
              ),
        SizedBox(height: 20),
        Text(_statusMessage, style: TextStyle(color: Colors.white)),
      ],
    );
  }

  Widget _buildLoggedInView(User user) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "User logged in: ${user.email ?? user.uid}",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        SizedBox(height: 20),
        ElevatedButton(
          onPressed: _signOut,
          child: Text("Sign Out"),
        ),
      ],
    );
  }

  Future<void> _onSendLoginRequest() async {
    String email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _statusMessage = "Please enter a valid email.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = "Sending login request...";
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
        _statusMessage = "Login request sent! Check your email for approval...";
        _startPollingForApproval(_loginToken!);
      } else {
        _statusMessage = "Login token not received.";
      }
    } else {
      _statusMessage = "Error sending login request: ${response.body}";
    }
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
    _pollingTimer = Timer.periodic(Duration(seconds: 5), (timer) {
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
        });

        UserCredential cred =
            await FirebaseAuth.instance.signInWithCustomToken(customToken);
        setState(() {
          _statusMessage =
              "User logged in: ${cred.user?.email ?? cred.user?.uid}";
        });
      } else {
        setState(() {
          _statusMessage = "Custom token not found in function result.";
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = "Error getting custom token: $e";
      });
    }
  }

  void _signOut() async {
    await FirebaseAuth.instance.signOut();
    setState(() {
      _statusMessage = "";
      _emailController.clear();
    });
  }
}
