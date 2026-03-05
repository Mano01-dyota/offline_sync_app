# Offline Sync App

A mini Flutter feature demonstrating **offline reads**, **offline writes**, and **reliable sync** with queue, retries, and idempotency.

## Approach

### Architecture
- **Local-first UX**: Hive caches articles/notes; UI shows cached data instantly and refreshes in background
- **Offline write queue**: Actions (like, save, add note) are persisted to Hive queue when offline; sync runs when online
- **Idempotency**: Each queued action has an idempotency key; duplicates are rejected at enqueue time
- **Conflict strategy**: **Last-write-wins** — we apply queued actions in order; the last action for an entity wins. Chosen for simplicity; merge would require operational transforms (OT) or CRDTs for multi-user scenarios.
- **Retry**: One retry with 2s backoff; queue persists across app restarts

### Tech Stack
- **Persistence**: Hive (local cache + sync queue)
- **Backend**: Firebase Firestore (mock mode when not configured)
- **State**: Riverpod
- **Connectivity**: connectivity_plus

### Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| Last-write-wins | Simpler to implement; sufficient for single-user or low-conflict scenarios |
| Idempotency key per action | Prevents duplicate application on retries |
| Hive for queue | Persists across restarts; no SQL setup |
| 5-min cache TTL | Bonus: avoids stale reads; configurable |

## Tradeoffs

- **Last-write-wins vs merge**: LWW is simpler but can overwrite concurrent edits. Merge/OT would be better for collaborative editing.
- **Single retry**: Production would use exponential backoff with more retries.
- **Connectivity check**: `connectivity_plus` can be unreliable (e.g., captive portals); consider actual HTTP ping for production.

## Limitations

- Mock backend when Firebase is not configured
- No multi-user conflict resolution
- Single retry only
- Cache TTL is fixed (5 min)

## Next Steps

1. Add exponential backoff (e.g., 2s, 4s, 8s)
2. Implement merge/OT for notes
3. Add Firebase configuration for production
4. Use `dio` or similar for connectivity check via HTTP
5. Add integration tests for full offline→online flow

---

## Run Instructions

### Prerequisites
- Flutter SDK (3.8+)
- Android Studio / Xcode (for mobile) or VS Code

### Run (Mock Backend)
```bash
cd offline_sync_app
flutter pub get
flutter run
```

### Run with Firebase
1. Create a Firebase project at [Firebase Console](https://console.firebase.google.com)
2. Add Android/iOS apps and download `google-services.json` (Android) / `GoogleService-Info.plist` (iOS)
3. Place config files in `android/app/` and `ios/Runner/`
4. Run `flutter run`

### Run Tests
```bash
flutter test
```

---

## Verification Evidence

### 1. Offline Scenarios

#### Scenario A: Offline Add Note
1. Turn off network (airplane mode or disconnect WiFi)
2. Open an article → Add note "Test note offline"
3. **Expected**: Note appears immediately in list (local-first)
4. **Expected**: Observability shows `pending_queue: 1`
5. Turn network back on
6. **Expected**: Within ~5s, queue drains; `pending_queue: 0`; `sync_success` increments

#### Scenario B: Offline Like + Save
1. Turn off network
2. Like article 1, Save article 2
3. **Expected**: Icons update instantly; `pending_queue: 2`
4. Turn network on
5. **Expected**: Queue drains; sync success count increases

### 2. Retry Scenario (Idempotency)

1. Ensure mock backend (no Firebase config)
2. Enable "Enable retry test (simulate 1 failure)" in the observability panel
3. Turn off network, Like an article
4. Turn network on
5. **Expected**: First sync attempt fails (see logs: "SIMULATING transient failure")
6. **Expected**: After 2s backoff, retry succeeds
7. **Expected**: No duplicate like (idempotency key ensures single application)

### 3. Logs Proving Queue and Sync

Example console output:
```
[OBSERVABILITY] Pending queue size: 2
[OBSERVABILITY] Sync SUCCESS | total_success=1 | action=like:a1:like
[OBSERVABILITY] Sync SUCCESS | total_success=2 | action=save:a2:save
[OBSERVABILITY] Pending queue size: 0
```

### 4. Unit Tests

- `test/idempotency_test.dart`: Idempotency key generation
- `test/queue_deduplication_test.dart`: Queue deduplication (duplicate key rejected)

```bash
flutter test test/idempotency_test.dart
flutter test test/queue_deduplication_test.dart
```

---

## AI Prompt Log

See [AI_PROMPT_LOG.md](AI_PROMPT_LOG.md).

---

## Project Structure

```
lib/
├── main.dart
├── models/
│   ├── article.dart
│   ├── note.dart
│   └── queued_action.dart
├── providers/
│   └── app_providers.dart
├── screens/
│   ├── home_screen.dart
│   └── article_detail_screen.dart
└── services/
    ├── firebase_backend.dart
    ├── idempotency.dart
    ├── local_storage.dart
    ├── sync_observability.dart
    └── sync_service.dart
test/
├── idempotency_test.dart
├── queue_deduplication_test.dart
└── widget_test.dart
```
