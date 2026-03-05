import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_sync_app/main.dart';

void main() {
  testWidgets('App loads and shows home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: OfflineSyncApp()));
    await tester.pumpAndSettle();

    expect(find.text('Offline Sync Demo'), findsOneWidget);
  });
}
