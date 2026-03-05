/// Queued action for offline sync - persisted across app restarts
enum ActionType { like, unlike, save, unsave, addNote }

class QueuedAction {
  final String idempotencyKey;
  final ActionType type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retryCount;
  final DateTime? lastRetryAt;

  const QueuedAction({
    required this.idempotencyKey,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.lastRetryAt,
  });

  factory QueuedAction.fromJson(Map<String, dynamic> json) {
    return QueuedAction(
      idempotencyKey: json['idempotencyKey'] as String,
      type: ActionType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ActionType.addNote,
      ),
      payload: Map<String, dynamic>.from(json['payload'] as Map),
      createdAt: DateTime.parse(json['createdAt'] as String),
      retryCount: json['retryCount'] as int? ?? 0,
      lastRetryAt: json['lastRetryAt'] != null
          ? DateTime.tryParse(json['lastRetryAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'idempotencyKey': idempotencyKey,
      'type': type.name,
      'payload': payload,
      'createdAt': createdAt.toIso8601String(),
      'retryCount': retryCount,
      'lastRetryAt': lastRetryAt?.toIso8601String(),
    };
  }

  QueuedAction incrementRetry() {
    return QueuedAction(
      idempotencyKey: idempotencyKey,
      type: type,
      payload: payload,
      createdAt: createdAt,
      retryCount: retryCount + 1,
      lastRetryAt: DateTime.now(),
    );
  }
}
