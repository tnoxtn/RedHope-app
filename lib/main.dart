import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Required for status bar customization
import 'package:redhope/core/theme.dart';
import 'package:redhope/firebase_options.dart';
import 'package:redhope/services/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Set the status bar style for the entire app
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent, // Make status bar transparent
    statusBarIconBrightness: Brightness.dark, // Make status bar icons dark
  ));

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RedHope Auth',
      theme: ThemeData(
        extensions: <ThemeExtension<dynamic>>[
          AppColors(AppPalette.light()),
        ],
      ),
      home: const AuthGate(),
    );
  }
}

