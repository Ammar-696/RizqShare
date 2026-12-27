import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rizqshare/models/food.dart';
import 'package:rizqshare/services/store.dart';

void main() {
  late Store s;
  Future<void> login(String role) => s.login('', '', role, '', false);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    s = Store(await SharedPreferences.getInstance());
  });
  tearDown(() => s.dispose());
  test(
    'Cancel clears PIN and contact, then allows another reservation',
    () async {
      await login('Recipient');
      s.order = 'Expiring soon';
      final meal = s.sorted.first;
      expect(meal.name, 'Vegetable Rice');
      await s.action(meal, 'claim');
      expect(s.notices.single.$3, 'Reservation confirmed');
      s.markRead();
      expect(s.seen, contains(s.notices.single.$2));
      await s.contact(meal, share: '+923001234567');
      await s.logout();
      await login('Donor');
      expect(await s.contact(meal), '+923001234567');
      await expectLater(s.action(meal, 'cancel'), throwsA(anything));
      await s.logout();
      await login('Recipient');
      await s.action(meal, 'cancel');
      expect(meal.status, 'Available');
      expect(meal.data.containsKey('pin'), false);
      expect(meal.recipient, isNull);
      expect(s.notices, isEmpty);
      await s.action(meal, 'claim');
      await s.logout();
      await login('Donor');
      expect(await s.contact(meal), '');
    },
  );
  test('Claim once, reject wrong PIN, complete and restore', () async {
    await login('Recipient');
    final f = s.available.first;
    final pin = await s.action(f, 'claim');
    expect(pin.length, 4);
    expect(s.available.contains(f), false);
    await expectLater(s.action(f, 'claim'), throwsA(anything));
    await s.logout();
    await login('Donor');
    await expectLater(s.action(f, 'complete', '0000'), throwsA(anything));
    expect(f.status, 'Claimed');
    await s.action(f, 'complete', pin);
    s.loadDemo();
    expect(s.foods.first.status, 'Completed');
  });
  test('Create, search, edit and delete', () async {
    await login('Donor');
    await s.save(
      {'lat': 33.7, 'lng': 73.0, 'name': 'Test Meal', 'end': now + 3600000},
      null,
      null,
    );
    s.search('TEST');
    final f = s.available.single;
    await s.save({'name': 'Rice'}, null, f);
    expect(s.available, isEmpty);
    await s.action(f, 'delete');
    expect(s.foods.length, 3);
  });
  test('Expired food and distance filters', () async {
    await login('Recipient');
    final f = s.available.first;
    expect(f.matches('bir', 'Meals', 'Halal', 4, 3, 2), false);
    f.data['end'] = now - 1;
    expect(f.status, 'Expired');
    await expectLater(s.action(f, 'claim'), throwsA(anything));
  });
}
