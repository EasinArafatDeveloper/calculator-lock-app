import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:calculator_lock/providers/vault_provider.dart';
import 'package:calculator_lock/services/storage_service.dart';
import 'package:calculator_lock/screens/setup_screen.dart';
import 'package:calculator_lock/screens/calculator_screen.dart';

void main() {
  // Ensure Flutter framework binding is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => VaultProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calculator Lock',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.deepPurpleAccent,
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      // Use FutureBuilder to check if passcode is set on app launch
      home: FutureBuilder<bool>(
        future: StorageService.isPasscodeSet(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: Color(0xFF121214),
              body: Center(
                child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
              ),
            );
          }
          if (snapshot.data == true) {
            return const CalculatorScreen();
          } else {
            return const SetupScreen();
          }
        },
      ),
    );
  }
}
