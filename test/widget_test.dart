import 'package:flutter_test/flutter_test.dart';
import 'package:travis_ai/main.dart';

void main() {
  testWidgets('shows setup guidance when Firebase is not configured',
      (tester) async {
    await tester.pumpWidget(
      const TravisApp(firebaseReady: false, adsReady: false),
    );

    expect(find.text('TRAVIS AI'), findsOneWidget);
    expect(
      find.text(
        'Firebase client settings are missing. Add the Firebase app values to the build configuration to enable secure sign-in.',
      ),
      findsOneWidget,
    );
  });
}
