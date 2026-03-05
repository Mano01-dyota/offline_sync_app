import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/article.dart';
import '../models/note.dart';
import '../models/queued_action.dart';
import 'sync_observability.dart';

/// Hive-based local storage: cache + persistent sync queue
/// Cache TTL: 5 minutes (bonus feature)
const _cacheTtlMinutes = 5;
const _articlesBox = 'articles';
const _notesBox = 'notes';
const _queueBox = 'sync_queue';

class LocalStorage {
  static Box<String>? _articles;
  static Box<String>? _notes;
  static Box<String>? _queue;

  static Future<void> init() async {
    await Hive.initFlutter();
    _articles = await Hive.openBox<String>(_articlesBox);
    _notes = await Hive.openBox<String>(_notesBox);
    _queue = await Hive.openBox<String>(_queueBox);
    SyncObservability.setPendingQueueSize(_queue!.length);
    SyncObservability.log('LocalStorage initialized');
  }

  // --- Articles (cache with TTL) ---
  static List<Article> getCachedArticles() {
    final now = DateTime.now();
    final articles = <Article>[];
    for (final entry in _articles!.toMap().entries) {
      try {
        final article = Article.fromJson(
          jsonDecode(entry.value) as Map<String, dynamic>,
        );
        final cachedAt = article.cachedAt;
        if (cachedAt != null) {
          final age = now.difference(cachedAt).inMinutes;
          if (age <= _cacheTtlMinutes) {
            articles.add(article);
          }
        } else {
          articles.add(article);
        }
      } catch (_) {}
    }
    return articles
      ..sort((a, b) =>
          (b.cachedAt ?? DateTime(0)).compareTo(a.cachedAt ?? DateTime(0)));
  }

  static void cacheArticles(List<Article> articles) {
    final now = DateTime.now();
    for (final a in articles) {
      _articles!.put(
        a.id,
        jsonEncode(a.copyWith(cachedAt: now).toJson()),
      );
    }
    SyncObservability.log('Cached ${articles.length} articles');
  }

  static void updateArticleLocally(Article article) {
    _articles!.put(article.id, jsonEncode(article.toJson()));
  }

  static Article? getArticle(String id) {
    final data = _articles!.get(id);
    return data != null
        ? Article.fromJson(jsonDecode(data) as Map<String, dynamic>)
        : null;
  }

  // --- Notes ---
  static List<Note> getCachedNotes() {
    return _notes!.values.map((s) {
      return Note.fromJson(jsonDecode(s) as Map<String, dynamic>);
    }).toList();
  }

  static void cacheNotes(List<Note> notes) {
    for (final n in notes) {
      _notes!.put(n.id, jsonEncode(n.toJson()));
    }
  }

  static void addNoteLocally(Note note) {
    _notes!.put(note.id, jsonEncode(note.toJson()));
  }

  // --- Sync Queue (persists across app restart) ---
  static List<QueuedAction> getPendingActions() {
    final actions = _queue!.values.map((s) {
      return QueuedAction.fromJson(jsonDecode(s) as Map<String, dynamic>);
    }).toList();
    actions.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    SyncObservability.setPendingQueueSize(actions.length);
    return actions;
  }

  static bool hasActionWithIdempotencyKey(String key) {
    return _queue!.containsKey(key);
  }

  static Future<void> enqueueAction(QueuedAction action) async {
    if (hasActionWithIdempotencyKey(action.idempotencyKey)) {
      SyncObservability.log(
        'Deduplication: skipping duplicate idempotency key ${action.idempotencyKey}',
      );
      return;
    }
    await _queue!.put(action.idempotencyKey, jsonEncode(action.toJson()));
    SyncObservability.setPendingQueueSize(_queue!.length);
    SyncObservability.log(
      'Enqueued action: ${action.type.name} key=${action.idempotencyKey}',
    );
  }

  static Future<void> updateQueuedAction(QueuedAction action) async {
    await _queue!.put(action.idempotencyKey, jsonEncode(action.toJson()));
  }

  static Future<void> removeQueuedAction(String idempotencyKey) async {
    await _queue!.delete(idempotencyKey);
    SyncObservability.setPendingQueueSize(_queue!.length);
  }

  static void clearAll() {
    _articles?.clear();
    _notes?.clear();
    _queue?.clear();
    SyncObservability.setPendingQueueSize(0);
  }
}
