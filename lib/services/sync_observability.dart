import 'dart:async';
import 'package:logger/logger.dart';

/// Observability: logs + counters for sync success/fail, pending queue size
class SyncObservability {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(methodCount: 0),
  );

  static int _syncSuccessCount = 0;
  static int _syncFailCount = 0;
  static int _pendingQueueSize = 0;

  static int get syncSuccessCount => _syncSuccessCount;
  static int get syncFailCount => _syncFailCount;
  static int get pendingQueueSize => _pendingQueueSize;

  static void setPendingQueueSize(int size) {
    _pendingQueueSize = size;
    _logger.i('[OBSERVABILITY] Pending queue size: $size');
  }

  static void recordSyncSuccess(String actionId) {
    _syncSuccessCount++;
    _logger.i('[OBSERVABILITY] Sync SUCCESS | total_success=$_syncSuccessCount | action=$actionId');
  }

  static void recordSyncFail(String actionId, String reason) {
    _syncFailCount++;
    _logger.w('[OBSERVABILITY] Sync FAIL | total_fail=$_syncFailCount | action=$actionId | reason=$reason');
  }

  static void log(String message, {Level level = Level.info}) {
    _logger.log(level, message);
  }

  static String getStats() {
    return 'sync_success=$_syncSuccessCount, sync_fail=$_syncFailCount, pending_queue=$_pendingQueueSize';
  }

  static Stream<String> get statsStream => _statsController.stream;
  static final StreamController<String> _statsController = StreamController<String>.broadcast();

  static void emitStats() {
    _statsController.add(getStats());
  }
}
