# AI Prompt Log

This document records prompts used during development, key responses, and decisions (Accepted/Rejected/Modified).

---

## 1) Prompt

**Prompt:**
> Build a mini feature that supports offline reads and offline writes with reliable sync (queue + retries). Use Hive for persistence, Firebase as backend, Riverpod for state. Requirements: local-first UX, offline writes (like/save/add note), idempotency, last-write-wins conflict strategy, retry with backoff, persistent queue, observability (logs + counters).

**Key response summary:**
- Proposed Flutter app with Hive for cache + queue, Firebase Firestore backend, Riverpod providers
- Local-first: show cached data instantly, refresh in background
- Queued actions with idempotency keys; deduplication at enqueue
- Retry once with 2s backoff; queue persists across app restart
- SyncObservability class for logs and counters

**Decision:** Accepted

**Why:** Met all requirements; structure was clear and maintainable.

---

## 2) Prompt (Iteration)

**Prompt:**
> Hive doesn't support generic Map directly. Fix the local storage to avoid type adapter issues.

**Key response summary:**
- Use JSON encode/decode with `Box<String>`; store serialized JSON strings
- Avoids need for custom Hive TypeAdapters

**Decision:** Accepted

**Why:** Simpler and avoids code generation; Hive handles String natively.

---

## 3) Prompt (Iteration)

**Prompt:**
> Add a way to simulate transient failure for retry/idempotency verification.

**Key response summary:**
- Add `simulateTransientFailure` flag and `_mockFailCount` in FirebaseBackend
- First apply attempt throws; retry succeeds
- UI button "Enable retry test" to toggle

**Decision:** Accepted

**Why:** Enables verification of retry logic and idempotency without network manipulation.

---

## 4) Prompt (Iteration)

**Prompt:**
> Add unit test for idempotency key generation and queue deduplication.

**Key response summary:**
- `idempotency_test.dart`: same article → same key for like/save; different noteIds → different keys
- `queue_deduplication_test.dart`: enqueue same action twice → only one in queue

**Decision:** Accepted

**Why:** Satisfies bonus requirement; provides regression safety.

---

## 5) Prompt (Iteration)

**Prompt:**
> Queue deduplication test fails with MissingPluginException for path_provider.

**Key response summary:**
- Mock `MethodChannel('plugins.flutter.io/path_provider')` to return temp directory path
- Use `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler`

**Decision:** Accepted

**Why:** Allows Hive.initFlutter() to run in test environment without platform plugins.

---

## 6) Prompt (Iteration)

**Prompt:**
> connectivity_plus checkConnectivity returns List<ConnectivityResult>, not single value.

**Key response summary:**
- Update `isOnline` to use `results.any((r) => onlineTypes.contains(r))`
- Consider wifi, mobile, ethernet, vpn, other as online

**Decision:** Accepted

**Why:** Matches current connectivity_plus API; handles multi-connection devices.

---

## 7) Prompt (Iteration)

**Prompt:**
> Add cache TTL for cached reads (bonus).

**Key response summary:**
- Add `_cacheTtlMinutes = 5` in LocalStorage
- In `getCachedArticles()`, filter out articles older than TTL
- `cacheArticles()` sets `cachedAt` on each article

**Decision:** Accepted

**Why:** Bonus feature; avoids serving stale data beyond 5 minutes.

---

## Summary Table

| # | Topic              | Decision   |
|---|--------------------|------------|
| 1 | Initial architecture | Accepted |
| 2 | Hive JSON storage  | Accepted |
| 3 | Transient failure simulation | Accepted |
| 4 | Idempotency + queue tests | Accepted |
| 5 | path_provider mock | Accepted |
| 6 | connectivity_plus API | Accepted |
| 7 | Cache TTL          | Accepted |
