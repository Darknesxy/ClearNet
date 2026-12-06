import 'package:flutter_test/flutter_test.dart';
import 'package:adshield/main.dart';

void main() {
  testWidgets('Dashboard renders and toggles protection status', (tester) async {
    await tester.pumpWidget(const AdShieldApp());

    expect(find.text('Home Dashboard'), findsOneWidget);
    expect(find.text('Protection Off'), findsOneWidget);
    expect(find.text('Start Protection'), findsOneWidget);
    expect(find.text('Free Plan'), findsOneWidget);

    await tester.tap(find.text('Start Protection'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Protection Active'), findsOneWidget);
    expect(find.text('Stop Protection'), findsOneWidget);
  });
}
