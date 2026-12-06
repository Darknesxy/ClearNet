import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adshield/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('com.clearnet.adshield/vpn_control');
  const eventChannel = MethodChannel('com.clearnet.adshield/vpn_events');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (MethodCall call) async {
      switch (call.method) {
        case 'startProtection':
        case 'stopProtection':
          return true;
        case 'getProtectionStatus':
          return 'disconnected';
        default:
          return null;
      }
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eventChannel, (MethodCall call) async {
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eventChannel, null);
  });

  testWidgets('Dashboard renders and toggles Start/Stop Protection', (tester) async {
    await tester.pumpWidget(const AdShieldApp());

    expect(find.text('Home Dashboard'), findsOneWidget);
    expect(find.text('Protection Off'), findsOneWidget);
    expect(find.text('Start Protection'), findsOneWidget);
    expect(find.text('Free Plan'), findsOneWidget);

    await tester.tap(find.text('Start Protection'));
    await tester.pumpAndSettle();

    expect(find.text('Protection Active'), findsOneWidget);
    expect(find.text('Stop Protection'), findsOneWidget);

    await tester.tap(find.text('Stop Protection'));
    await tester.pumpAndSettle();

    expect(find.text('Protection Off'), findsOneWidget);
    expect(find.text('Start Protection'), findsOneWidget);
  });
}
