import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/article.dart';
import '../models/note.dart';
import '../models/queued_action.dart';
import 'sync_observability.dart';

/// Firebase Firestore backend - can run in mock mode when not configured
class FirebaseBackend {
  static FirebaseFirestore? _firestore;
  static bool _mockMode = false;

  static bool get isMockMode => _mockMode;

  static void init({bool mockMode = false}) {
    _mockMode = mockMode;
    if (!mockMode) {
      try {
        _firestore = FirebaseFirestore.instance;
      } catch (e) {
        SyncObservability.log('Firebase not configured, using mock mode: $e');
        _mockMode = true;
      }
    }
  }

  static CollectionReference<Map<String, dynamic>>? get _articlesCol =>
      _firestore?.collection('articles');
  static CollectionReference<Map<String, dynamic>>? get _notesCol =>
      _firestore?.collection('notes');
  static CollectionReference<Map<String, dynamic>>? get _likesCol =>
      _firestore?.collection('likes');
  static CollectionReference<Map<String, dynamic>>? get _savesCol =>
      _firestore?.collection('saves');

  /// Fetch articles from Firebase, including like/save state from likes & saves collections
  static Future<List<Article>> fetchArticles() async {
    if (_mockMode) {
      return _mockFetchArticles();
    }
    try {
      final snapshot = await _articlesCol!.get();
      final articles = snapshot.docs.map((d) {
        final data = d.data();
        data['id'] = d.id;
        return Article.fromJson(data);
      }).toList();

      // Merge like/save state from separate collections (likes & saves use articleId as doc ID)
      final articlesWithState = await Future.wait(articles.map((article) async {
        final likeDoc = await _likesCol!.doc(article.id).get();
        final saveDoc = await _savesCol!.doc(article.id).get();
        return article.copyWith(
          isLiked: likeDoc.exists,
          isSaved: saveDoc.exists,
        );
      }));

      return articlesWithState;
    } catch (e) {
      SyncObservability.log('Firebase fetchArticles error: $e');
      rethrow;
    }
  }

  /// Apply queued action to Firebase (idempotent)
  static Future<bool> applyAction(QueuedAction action) async {
    if (_mockMode) {
      return _mockApplyAction(action);
    }
    try {
      switch (action.type) {
        case ActionType.like:
          await _likesCol!.doc(action.payload['articleId']).set({
            'userId': action.payload['userId'] ?? 'default',
            'articleId': action.payload['articleId'],
            'idempotencyKey': action.idempotencyKey,
          });
          break;
        case ActionType.unlike:
          await _likesCol!.doc(action.payload['articleId']).delete();
          break;
        case ActionType.save:
          await _savesCol!.doc(action.payload['articleId']).set({
            'userId': action.payload['userId'] ?? 'default',
            'articleId': action.payload['articleId'],
            'idempotencyKey': action.idempotencyKey,
          });
          break;
        case ActionType.unsave:
          await _savesCol!.doc(action.payload['articleId']).delete();
          break;
        case ActionType.addNote:
          await _notesCol!.doc(action.payload['id']).set({
            'id': action.payload['id'],
            'articleId': action.payload['articleId'],
            'content': action.payload['content'],
            'createdAt': (action.payload['createdAt'] as String),
          });
          break;
      }
      return true;
    } catch (e) {
      SyncObservability.log('Firebase applyAction error: $e');
      rethrow;
    }
  }

  static Future<List<Note>> fetchNotes() async {
    if (_mockMode) {
      return _mockFetchNotes();
    }
    try {
      final snapshot = await _notesCol!.get();
      return snapshot.docs.map((d) {
        final data = d.data();
        data['id'] = d.id;
        return Note.fromJson(data);
      }).toList();
    } catch (e) {
      SyncObservability.log('Firebase fetchNotes error: $e');
      return [];
    }
  }

  // --- Mock implementation for when Firebase is not configured ---
  static final List<Article> _mockArticles = [
    Article(id: '1', title: 'Getting Started with Flutter', content: 'Learn Flutter basics...'),
    Article(id: '2', title: 'Offline-First Architecture', content: 'Build resilient apps...'),
    Article(id: '3', title: 'Sync Strategies', content: 'Last-write-wins and merge...'),
  ];

  static Future<List<Article>> _mockFetchArticles() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.from(_mockArticles);
  }

  /// Set to true to simulate transient failure (for retry/idempotency verification)
  static bool simulateTransientFailure = false;
  static int _mockFailCount = 0;

  static Future<bool> _mockApplyAction(QueuedAction action) async {
    await Future.delayed(const Duration(milliseconds: 200));
    if (simulateTransientFailure && _mockFailCount < 1) {
      _mockFailCount++;
      SyncObservability.log('Mock: SIMULATING transient failure for ${action.idempotencyKey}');
      throw Exception('Simulated transient failure');
    }
    SyncObservability.log('Mock: applied ${action.type.name} key=${action.idempotencyKey}');
    return true;
  }

  /// Reset mock failure counter (call when enabling retry test)
  static void resetMockFailureCounter() {
    _mockFailCount = 0;
  }

  static Future<List<Note>> _mockFetchNotes() async {
    await Future.delayed(const Duration(milliseconds: 100));
    return [];
  }
}
