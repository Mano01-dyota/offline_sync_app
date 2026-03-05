import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:uuid/uuid.dart';
import '../models/article.dart';
import '../models/note.dart';
import '../models/queued_action.dart';
import 'firebase_backend.dart';
import 'idempotency.dart';
import 'local_storage.dart';
import 'sync_observability.dart';

/// Sync service: processes queue with retry + basic backoff
/// Retry once with 2s backoff; queue persists across app restart
class SyncService {
  static Timer? _pollTimer;
  static const _retryBackoffMs = 2000;
  static const _maxRetries = 1;

  static bool _isOnline = true;

  static Future<bool> get isOnline async {
    try {
      final results = await Connectivity()
          .checkConnectivity()
          .timeout(const Duration(seconds: 5), onTimeout: () => [ConnectivityResult.none]);
      const onlineTypes = [
        ConnectivityResult.wifi,
        ConnectivityResult.mobile,
        ConnectivityResult.ethernet,
        ConnectivityResult.vpn,
        ConnectivityResult.other,
      ];
      _isOnline = results.isNotEmpty && results.any((r) => onlineTypes.contains(r));
    } catch (e) {
      // On error, assume offline to avoid false "Online" when actually disconnected
      _isOnline = false;
    }
    return _isOnline;
  }

  static void startBackgroundSync() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (await isOnline) {
        await processQueue();
        await refreshFromServer();
      }
    });
    SyncObservability.log('Background sync started');
  }

  static void stopBackgroundSync() {
    _pollTimer?.cancel();
  }

  /// Local-first: get cached data instantly, refresh in background
  static Future<List<Article>> getArticles() async {
    final cached = LocalStorage.getCachedArticles();
    if (cached.isNotEmpty) {
      SyncObservability.log('Returning ${cached.length} cached articles (local-first)');
    }
    unawaited(refreshFromServer());
    return cached.isNotEmpty ? cached : await _fetchAndCacheArticles();
  }

  /// Force refresh from server (e.g. pull-to-refresh) - fetches fresh data including likes/saves
  static Future<List<Article>> forceRefreshArticles() async {
    await refreshFromServer();
    return LocalStorage.getCachedArticles();
  }

  static Future<List<Article>> _fetchAndCacheArticles() async {
    try {
      final articles = await FirebaseBackend.fetchArticles();
      LocalStorage.cacheArticles(articles);
      return articles;
    } catch (e) {
      SyncObservability.log('Fetch articles failed: $e');
      return LocalStorage.getCachedArticles();
    }
  }

  static Future<void> refreshFromServer() async {
    if (!await isOnline) return;
    try {
      final articles = await FirebaseBackend.fetchArticles();
      LocalStorage.cacheArticles(articles);
      final notes = await FirebaseBackend.fetchNotes();
      LocalStorage.cacheNotes(notes);
      SyncObservability.log('Background refresh completed');
    } catch (e) {
      SyncObservability.log('Background refresh failed: $e');
    }
  }

  /// Process pending queue with retry + backoff
  static Future<void> processQueue() async {
    final pending = LocalStorage.getPendingActions();
    if (pending.isEmpty) return;

    SyncObservability.log('Processing queue: ${pending.length} pending');
    for (final action in pending) {
      try {
        final success = await FirebaseBackend.applyAction(action);
        if (success) {
          await LocalStorage.removeQueuedAction(action.idempotencyKey);
          SyncObservability.recordSyncSuccess(action.idempotencyKey);
        }
      } catch (e) {
        SyncObservability.recordSyncFail(action.idempotencyKey, e.toString());
        if (action.retryCount < _maxRetries) {
          await Future.delayed(const Duration(milliseconds: _retryBackoffMs));
          final updated = action.incrementRetry();
          await LocalStorage.updateQueuedAction(updated);
          try {
            final retrySuccess = await FirebaseBackend.applyAction(updated);
            if (retrySuccess) {
              await LocalStorage.removeQueuedAction(updated.idempotencyKey);
              SyncObservability.recordSyncSuccess(updated.idempotencyKey);
            }
          } catch (retryE) {
            SyncObservability.recordSyncFail(
              updated.idempotencyKey,
              'Retry failed: $retryE',
            );
          }
        }
      }
    }
    SyncObservability.emitStats();
  }

  /// Offline write: like - queues and applies locally
  static Future<void> likeArticle(String articleId) async {
    final article = LocalStorage.getArticle(articleId);
    if (article == null) return;

    final payload = {'articleId': articleId, 'userId': 'default'};
    final key = generateIdempotencyKey(ActionType.like, payload);
    final action = QueuedAction(
      idempotencyKey: key,
      type: ActionType.like,
      payload: payload,
      createdAt: DateTime.now(),
    );

    LocalStorage.updateArticleLocally(article.copyWith(isLiked: true));
    await LocalStorage.enqueueAction(action);

    if (await isOnline) {
      await processQueue();
    }
  }

  static Future<void> unlikeArticle(String articleId) async {
    final article = LocalStorage.getArticle(articleId);
    if (article == null) return;

    final payload = {'articleId': articleId};
    final key = generateIdempotencyKey(ActionType.unlike, payload);
    final action = QueuedAction(
      idempotencyKey: key,
      type: ActionType.unlike,
      payload: payload,
      createdAt: DateTime.now(),
    );

    LocalStorage.updateArticleLocally(article.copyWith(isLiked: false));
    await LocalStorage.enqueueAction(action);

    if (await isOnline) {
      await processQueue();
    }
  }

  static Future<void> saveArticle(String articleId) async {
    final article = LocalStorage.getArticle(articleId);
    if (article == null) return;

    final payload = {'articleId': articleId, 'userId': 'default'};
    final key = generateIdempotencyKey(ActionType.save, payload);
    final action = QueuedAction(
      idempotencyKey: key,
      type: ActionType.save,
      payload: payload,
      createdAt: DateTime.now(),
    );

    LocalStorage.updateArticleLocally(article.copyWith(isSaved: true));
    await LocalStorage.enqueueAction(action);

    if (await isOnline) {
      await processQueue();
    }
  }

  static Future<void> unsaveArticle(String articleId) async {
    final article = LocalStorage.getArticle(articleId);
    if (article == null) return;

    final payload = {'articleId': articleId};
    final key = generateIdempotencyKey(ActionType.unsave, payload);
    final action = QueuedAction(
      idempotencyKey: key,
      type: ActionType.unsave,
      payload: payload,
      createdAt: DateTime.now(),
    );

    LocalStorage.updateArticleLocally(article.copyWith(isSaved: false));
    await LocalStorage.enqueueAction(action);

    if (await isOnline) {
      await processQueue();
    }
  }

  /// Offline write: add note
  static Future<void> addNote(String articleId, String content) async {
    final noteId = const Uuid().v4();
    final now = DateTime.now();
    final note = Note(
      id: noteId,
      articleId: articleId,
      content: content,
      createdAt: now,
    );

    LocalStorage.addNoteLocally(note);

    final payload = {
      'id': noteId,
      'articleId': articleId,
      'content': content,
      'createdAt': now.toIso8601String(),
    };
    final key = generateNoteIdempotencyKey(noteId, articleId, content);
    final action = QueuedAction(
      idempotencyKey: key,
      type: ActionType.addNote,
      payload: payload,
      createdAt: now,
    );

    await LocalStorage.enqueueAction(action);

    if (await isOnline) {
      await processQueue();
    }
  }
}
