import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:redhope/screens/extra/signinandup.dart';

import 'package:redhope/widgets/bot_nav.dart';



class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // User is logged in
          if (snapshot.hasData) {
            return const BotNav();
          }
          // User is NOT logged in
          else {
            return const SignUpAndIn();
          }
        },
      ),
    );
  }
}
