import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/main.dart' as app;
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/main_menu_screen.dart';
import 'package:ship_wreck_king/screens/region_select_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app launches, loads, opens the main menu and starts a battle', (
    tester,
  ) async {
    app.main();
    // Real start-up: save, audio and art warm-up, then the intro duel.
    for (
      var i = 0;
      i < 300 && find.byType(MainMenuScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      if (i == 40) await tester.tapAt(const Offset(30, 600)); // skip intro
    }
    expect(find.byType(MainMenuScreen), findsOneWidget);

    await tester.tap(find.text('Start Game'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(RegionSelectScreen), findsOneWidget);

    await tester.tap(find.text('Set Sail!').first);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(GameplayScreen), findsOneWidget);
  });
}
