import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'services/firebase_backend.dart';
import 'services/local_storage.dart';
import 'services/sync_service.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase: use mock mode if not configured or Firestore API is disabled
  bool useMock = true;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseBackend.init(mockMode: false);
    // Verify Firestore is usable (API enabled, etc.); fall back to mock if not
    try {
      await FirebaseBackend.fetchArticles()
          .timeout(const Duration(seconds: 15), onTimeout: () {
        throw TimeoutException('Firestore check timed out');
      });
      useMock = false;
    } catch (_) {
      FirebaseBackend.init(mockMode: true);
    }
  } catch (_) {
    FirebaseBackend.init(mockMode: true);
  }

  await LocalStorage.init();
  SyncService.startBackgroundSync();

  runApp(ProviderScope(
    child: OfflineSyncApp(useMockBackend: useMock),
  ));
}

class OfflineSyncApp extends StatelessWidget {
  final bool useMockBackend;

  const OfflineSyncApp({super.key, this.useMockBackend = true});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline Sync Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              if (useMockBackend)
                Container(
                  color: Colors.amber.shade100,
                  padding: const EdgeInsets.all(8),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Running with mock backend (Firebase not configured)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              const Expanded(child: HomeScreen()),
            ],
          ),
        ),
      ),
    );
  }
}
