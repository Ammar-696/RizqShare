import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rizqshare/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Spark donor and recipient complete a pickup on local emulators',
    (tester) async {
      expect(spark, isTrue, reason: 'Run with --dart-define=SPARK=true');
      await Firebase.initializeApp();
      await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8188);
      SharedPreferences.setMockInitialValues({});
      final store = Store(await SharedPreferences.getInstance());
      addTearDown(store.dispose);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      Future<void> login(String role, bool create) => store.login(
        '$role$stamp@example.test',
        'Local-$stamp',
        role,
        role,
        create,
      );
      Future<void> waitFor(bool Function() ready) async {
        for (var i = 0; i < 60; i++) {
          if (ready()) return;
          await tester.pump(const Duration(milliseconds: 200));
        }
        fail(store.error ?? 'Timed out waiting for Firestore');
      }

      await login('Donor', true);
      await waitFor(() => !store.loading && !store.cached);
      final db = FirebaseFirestore.instance;
      await db.disableNetwork();
      try {
        await waitFor(() => store.cached);
        await expectLater(
          store.save({}, null, null),
          throwsA(contains('Reconnect')),
        );
      } finally {
        await db.enableNetwork();
      }
      await waitFor(() => !store.cached);
      await store.updateProfile({
        'name': 'Test donor',
        'address': 'Market',
        'phone': '',
      });
      final restored = Store(await SharedPreferences.getInstance());
      await restored.restoreSession();
      expect(restored.uid, store.uid);
      expect(restored.mode, isNull);
      restored.selectMode('Recipient');
      expect(restored.uid, store.uid);
      restored.selectMode('Donor');
      expect(restored.donor, isTrue);
      expect(restored.profile['name'], 'Test donor');
      restored.dispose();
      await store.save(
        {
          'name': 'Rice $stamp',
          'address': 'Market',
          'description': 'Rice',
          'count': 2,
          'category': 'Meals',
          'tags': ['Halal'],
          'end': stamp + 3600000,
          'lat': 33.7,
          'lng': 73.0,
        },
        null,
        null,
      );
      await waitFor(() => store.mine.any((f) => f.name == 'Rice $stamp'));
      final own = store.mine.firstWhere((f) => f.name == 'Rice $stamp');
      final original = store.uid;
      store.selectMode('Recipient');
      expect(store.uid, original);
      expect(store.available, isNot(contains(own)));
      expect(store.mine, isEmpty);
      await expectLater(store.action(own, 'claim'), throwsA(anything));
      store.selectMode('Donor');
      expect(store.mine, contains(own));
      await store.logout();
      await login('Recipient', true);
      await waitFor(
        () =>
            !store.cached &&
            store.available.any((f) => f.name == 'Rice $stamp'),
      );
      final meal = store.available.firstWhere((f) => f.name == 'Rice $stamp');
      final pin = await store.action(meal, 'claim');
      expect(await store.action(meal, 'pin'), pin);
      await store.logout();
      await login('Donor', false);
      await waitFor(() => !store.loading && !store.cached);
      await expectLater(
        store.action(meal, 'complete', '0000'),
        throwsA(anything),
      );
      await store.action(meal, 'complete', pin);
      await waitFor(
        () => store.mine.any((f) => f.id == meal.id && f.status == 'Completed'),
      );
      await store.logout();
    },
  );
}
