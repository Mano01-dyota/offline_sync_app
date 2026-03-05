import '../models/queued_action.dart';

/// Idempotency key generation - ensures same logical action maps to same key
/// Format: {type}:{entityId}:{deterministicPayloadHash}
/// For like/save: type:articleId:userId (same user liking same article = same key)
/// For addNote: type:articleId:noteId (unique per note instance)

String generateIdempotencyKey(ActionType type, Map<String, dynamic> payload) {
  switch (type) {
    case ActionType.like:
    case ActionType.unlike:
      return '${type.name}:${payload['articleId']}:like';
    case ActionType.save:
    case ActionType.unsave:
      return '${type.name}:${payload['articleId']}:save';
    case ActionType.addNote:
      // Use articleId + content hash for notes - same note = same key
      final content = payload['content'] as String? ?? '';
      final articleId = payload['articleId'] as String? ?? '';
      return '${type.name}:$articleId:${content.hashCode}';
  }
}

/// For addNote, we need a unique key per note instance (user can add same content twice)
/// Use client-generated id when creating new note
String generateNoteIdempotencyKey(String noteId, String articleId, String content) {
  return 'addNote:$articleId:$noteId';
}
