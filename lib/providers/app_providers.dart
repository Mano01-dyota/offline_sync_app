import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/article.dart';
import '../models/note.dart';
import '../services/local_storage.dart';
import '../services/sync_observability.dart';
import '../services/sync_service.dart';

final articlesProvider = FutureProvider<List<Article>>((ref) async {
  return SyncService.getArticles();
});

final notesProvider = Provider<List<Note>>((ref) {
  return LocalStorage.getCachedNotes();
});

final pendingQueueSizeProvider = StreamProvider<int>((ref) {
  return SyncObservability.statsStream.map((_) {
    return SyncObservability.pendingQueueSize;
  });
});

final syncStatsProvider = StreamProvider<String>((ref) {
  return SyncObservability.statsStream;
});

/// Streams connectivity status and updates when it changes (e.g. going offline)
final connectivityProvider = StreamProvider<bool>((ref) async* {
  yield await SyncService.isOnline;
  await for (final results in Connectivity().onConnectivityChanged) {
    const onlineTypes = [
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.ethernet,
      ConnectivityResult.vpn,
      ConnectivityResult.other,
    ];
    yield results.isNotEmpty && results.any((r) => onlineTypes.contains(r));
  }
});
