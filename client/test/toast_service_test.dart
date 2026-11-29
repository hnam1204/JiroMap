import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:client/core/utils/toast_service.dart';

void main() {
  testWidgets('notification toast toggles and auto dismisses after five seconds',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => ToastService.toggle(
                context,
                message: 'Không có thông báo mới',
              ),
              child: const Text('Thông báo'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Thông báo'));
    await tester.pump();
    expect(find.text('Không có thông báo mới'), findsOneWidget);

    await tester.tap(find.text('Thông báo'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Không có thông báo mới'), findsNothing);

    await tester.tap(find.text('Thông báo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Không có thông báo mới'), findsNothing);
  });
}
