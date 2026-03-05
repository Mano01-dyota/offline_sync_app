# Verification Evidence

This document provides evidence for the required verification scenarios.

---

## 1. Offline Scenarios

### Scenario A: Offline Add Note

**Steps:**
1. Run app with mock backend
2. Disconnect network (airplane mode or disable WiFi)
3. Open article "Getting Started with Flutter"
4. Add note: "Test note offline"
5. Observe UI and logs

**Expected:**
- Note appears immediately in the notes list (local-first)
- Observability panel shows `Pending queue: 1`
- Log: `Enqueued action: addNote key=addNote:1:<noteId>`

**After reconnecting:**
- Within ~5 seconds, queue processes
- `Pending queue: 0`
- Log: `Sync SUCCESS | action=addNote:1:<noteId>`

---

### Scenario B: Offline Like + Save

**Steps:**
1. Disconnect network
2. Tap like on article 1
3. Tap save on article 2
4. Observe

**Expected:**
- Heart and bookmark icons update immediately
- `Pending queue: 2`
- Logs show two enqueued actions

**After reconnecting:**
- Queue drains to 0
- `sync_success` count increases by 2

---

## 2. Retry Scenario (Transient Failure + Idempotency)

**Steps:**
1. Run app with mock backend (no Firebase config)
2. Tap "Enable retry test (simulate 1 failure)" in observability panel
3. Disconnect network
4. Like an article
5. Reconnect network
6. Watch console logs

**Expected Log Sequence:**
```
[OBSERVABILITY] Enqueued action: like key=like:1:like
[OBSERVABILITY] Processing queue: 1 pending
Mock: SIMULATING transient failure for like:1:like
[OBSERVABILITY] Sync FAIL | total_fail=1 | action=like:1:like | reason=Exception: Simulated transient failure
... (2 second delay - backoff)
Mock: applied like key=like:1:like
[OBSERVABILITY] Sync SUCCESS | total_success=1 | action=like:1:like
[OBSERVABILITY] Pending queue size: 0
```

**Idempotency:** The like action is applied exactly once on retry; no duplicate like is created.

---

## 3. Queue Size and Sync Outcome Logs

**Sample console output during sync:**

```
💡 [OBSERVABILITY] Pending queue size: 2
💡 Enqueued action: like key=like:1:like
💡 Enqueued action: save key=save:2:save
💡 Processing queue: 2 pending
💡 [OBSERVABILITY] Sync SUCCESS | total_success=1 | action=like:1:like
💡 [OBSERVABILITY] Sync SUCCESS | total_success=2 | action=save:2:save
💡 [OBSERVABILITY] Pending queue size: 0
```

---

## 4. Unit Test Results

### Idempotency Key Generation

```bash
$ flutter test test/idempotency_test.dart
00:00 +6: All tests passed!
```

**Tests:**
- Same article like → same key
- Like vs unlike → different keys
- Same article save → same key
- Different noteIds → different keys
- Same noteId → same key (idempotent retry)
- Different articles → different keys

### Queue Deduplication

```bash
$ flutter test test/queue_deduplication_test.dart
00:00 +2: All tests passed!
```

**Tests:**
- Enqueue same action twice → only 1 in queue (deduplication)
- `hasActionWithIdempotencyKey` returns true for existing key

---

## 5. Edge Cases

| Edge Case | Handling |
|-----------|----------|
| Duplicate enqueue (same idempotency key) | Rejected; log "Deduplication: skipping duplicate" |
| App restart with pending queue | Queue loaded from Hive; sync resumes when online |
| Cache TTL expired | Articles older than 5 min excluded from `getCachedArticles()` |
| No network on startup | Cached data shown; queue waits for connectivity |
| Transient failure | Retry after 2s backoff; idempotency prevents duplicate apply |

---

## 6. Screenshots (Manual)

For interview demo, capture:
1. **Offline state**: Observability showing "Offline" and `Pending queue: 1+`
2. **After sync**: `Pending queue: 0`, `sync_success` incremented
3. **Retry test**: Log showing "SIMULATING transient failure" followed by "Sync SUCCESS"
