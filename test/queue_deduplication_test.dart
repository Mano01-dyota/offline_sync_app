import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:offline_sync_app/models/queued_action.dart';
import 'package:offline_sync_app/services/local_storage.dart';

/// Unit test for queue deduplication (idempotency key prevents duplicates)
void main() {
  group('Queue deduplication', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final tempDir = await Directory.systemTemp.createTemp('hive_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async {
          if (methodCall.method == 'getApplicationDocumentsDirectory') {
            return tempDir.path;
          }
          return tempDir.path;
        },
      );
      await Hive.initFlutter();
      await LocalStorage.init();
    });

    tearDown(() {
      LocalStorage.clearAll();
    });

    test('enqueueAction skips duplicate idempotency key', () async {
      final action = QueuedAction(
        idempotencyKey: 'like:a1:like',
        type: ActionType.like,
        payload: {'articleId': 'a1'},
        createdAt: DateTime.now(),
      );

      await LocalStorage.enqueueAction(action);
      await LocalStorage.enqueueAction(action); // duplicate

      final pending = LocalStorage.getPendingActions();
      expect(pending.length, equals(1));
    });

    test('hasActionWithIdempotencyKey returns true for existing key', () async {
      final action = QueuedAction(
        idempotencyKey: 'save:a2:save',
        type: ActionType.save,
        payload: {'articleId': 'a2'},
        createdAt: DateTime.now(),
      );

      expect(LocalStorage.hasActionWithIdempotencyKey('save:a2:save'), isFalse);
      await LocalStorage.enqueueAction(action);
      expect(LocalStorage.hasActionWithIdempotencyKey('save:a2:save'), isTrue);
    });
  });
}
