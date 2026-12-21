import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shilphub/app.dart';

/// Cross-platform integration test entry point (Android device/emulator or Web).
/// Run once Android SDK & device/emulator are available:
///   flutter test integration_test/app_test.dart
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ShilpHub app boots cleanly into home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ShilpHubApp()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
