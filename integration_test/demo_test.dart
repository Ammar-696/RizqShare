import 'package:rizqshare/screens/details.dart';
import 'package:rizqshare/widgets/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rizqshare/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

import '../test/workflow_test.dart' as workflows;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  workflows.main();

  testWidgets('Local demo opens with both roles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await app.main();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Recipient'), findsOneWidget);
    expect(find.text('Donor'), findsOneWidget);
    await tester.tap(find.text('Donor'));
    await tester.pumpAndSettle();

    expect(find.text('Chicken Biryani'), findsOneWidget);
    await tester.tap(find.byTooltip('Save listing').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Saved listings'));
    await tester.pumpAndSettle();
    expect(find.text('Saved · 1'), findsOneWidget);
    await tester.tap(find.text('Donate'));
    await tester.pumpAndSettle();
    expect(find.text('Food information'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('About RizqShare'));
    await tester.tap(find.text('About RizqShare'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Air University'), findsOneWidget);
    Navigator.pop(tester.element(find.textContaining('Air University')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dark mode'));
    await tester.tap(find.text('Dark mode'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Switch role'));
    await tester.tap(find.text('Switch role'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recipient'));
    await tester.pumpAndSettle();
    expect(find.text('Find a meal'), findsOneWidget);
    await tester.tap(find.text('Chicken Biryani').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get directions'));
    expect(find.text('Get directions'), findsOneWidget);
    final s = store(tester.element(find.byType(Details)));
    final meal = s.available.firstWhere((f) => f.name == 'Chicken Biryani');
    final pin = await s.action(meal, 'claim');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await s.login('', '', 'Donor', '', false);
    await tester.pumpAndSettle();
    open(tester.element(find.byType(NavigationBar)), Details(meal.id));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Confirm handoff'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField).last, pin);
    await tester.ensureVisible(find.text('Confirm handoff'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm handoff'));
    await tester.pumpAndSettle();
    expect(find.text('Pickup complete'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  });
}
