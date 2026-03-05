import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_app/models/queued_action.dart';
import 'package:offline_sync_app/services/idempotency.dart';

/// Unit test for idempotency key generation and queue deduplication logic
void main() {
  group('Idempotency key generation', () {
    test('like action - same article produces same key', () {
      final key1 = generateIdempotencyKey(ActionType.like, {'articleId': 'a1'});
      final key2 = generateIdempotencyKey(ActionType.like, {'articleId': 'a1'});
      expect(key1, equals(key2));
      expect(key1, contains('like'));
      expect(key1, contains('a1'));
    });

    test('like vs unlike - different keys for same article', () {
      final likeKey = generateIdempotencyKey(ActionType.like, {'articleId': 'a1'});
      final unlikeKey = generateIdempotencyKey(ActionType.unlike, {'articleId': 'a1'});
      expect(likeKey, isNot(equals(unlikeKey)));
    });

    test('save action - same article produces same key', () {
      final key1 = generateIdempotencyKey(ActionType.save, {'articleId': 'a2'});
      final key2 = generateIdempotencyKey(ActionType.save, {'articleId': 'a2'});
      expect(key1, equals(key2));
    });

    test('addNote - different noteIds produce different keys (deduplication by instance)', () {
      final key1 = generateNoteIdempotencyKey('n1', 'a1', 'content');
      final key2 = generateNoteIdempotencyKey('n2', 'a1', 'content');
      expect(key1, isNot(equals(key2)));
    });

    test('addNote - same noteId produces same key (idempotent retry)', () {
      final key1 = generateNoteIdempotencyKey('n1', 'a1', 'content');
      final key2 = generateNoteIdempotencyKey('n1', 'a1', 'content');
      expect(key1, equals(key2));
    });

    test('different articles produce different keys', () {
      final key1 = generateIdempotencyKey(ActionType.like, {'articleId': 'a1'});
      final key2 = generateIdempotencyKey(ActionType.like, {'articleId': 'a2'});
      expect(key1, isNot(equals(key2)));
    });
  });
}
