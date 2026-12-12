import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socai/core/routing/app_router.dart';

void main() {
  const homeIndex = 2;
  const exitHint = 'Nhấn Back lần nữa để thoát';

  late int exitCount;
  late int returnHomeCount;

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  setUp(() {
    exitCount = 0;
    returnHomeCount = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') exitCount++;
          return null;
        });
  });

  Widget buildScope({required int currentIndex}) {
    return MaterialApp(
      home: Scaffold(
        body: HomeTabBackScope(
          currentIndex: currentIndex,
          homeIndex: homeIndex,
          onReturnHome: () => returnHomeCount++,
          child: const Center(child: Text('tab content')),
        ),
      ),
    );
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets(
    'back on a non-home tab returns to the home tab instead of exiting',
    (tester) async {
      await tester.pumpWidget(buildScope(currentIndex: 0));

      await pressBack(tester);

      expect(returnHomeCount, 1);
      expect(exitCount, 0);
      expect(find.text(exitHint), findsNothing);
    },
  );

  testWidgets('first back on the home tab shows the exit hint, no exit', (
    tester,
  ) async {
    await tester.pumpWidget(buildScope(currentIndex: homeIndex));

    await pressBack(tester);

    expect(returnHomeCount, 0);
    expect(exitCount, 0);
    expect(find.text(exitHint), findsOneWidget);
  });

  testWidgets('second back on the home tab within 2s exits the app', (
    tester,
  ) async {
    await tester.pumpWidget(buildScope(currentIndex: homeIndex));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(exitCount, 1);
    expect(returnHomeCount, 0);
  });

  testWidgets(
    'second back after the 2s window expires only shows the hint again',
    (tester) async {
      await tester.pumpWidget(buildScope(currentIndex: homeIndex));

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 2400));

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(exitCount, 0);
      expect(find.text(exitHint), findsOneWidget);
    },
  );
}
