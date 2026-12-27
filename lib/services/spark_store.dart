import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/food.dart';

// Spark uses Firestore rules instead of the paid Cloud Functions backend.
class SparkStore {
  final db = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Data> get users => db.collection('users');
  CollectionReference<Data> get foods => db.collection('foods');

  Future<dynamic> call(String action, Data data) async {
    final user = users.doc(uid);
    switch (action) {
      case 'register':
        return user.set(data);
      case 'profile':
        return user.update(data);
      case 'feedback':
        if (data['text'].isEmpty) throw 'Enter feedback first.';
        return db.collection('feedback').add({...data, 'author': uid});
      case 'review':
        final people = await users
            .where('role', whereIn: ['Member', 'Recipient', 'Donor'])
            .get();
        final notes = await db.collection('feedback').get();
        return {
          'people': [
            for (final p in people.docs) {...p.data(), 'id': p.id},
          ],
          'notes': [for (final n in notes.docs) n.data()],
        };
      case 'verify':
        return users.doc(data['id']).update({'verified': true});
      case 'save':
        final food = foods.doc(data['id']);
        final Data fields = data['fields'];
        if (data['id'] != null) return food.update(fields);
        return food.set({
          ...fields,
          'id': food.id,
          'owner': uid,
          'created': FieldValue.serverTimestamp(),
          'status': 'Available',
        });
    }

    final food = foods.doc(data['id']);
    final secret = db.collection('pickupPins').doc(food.id);
    final batch = db.batch();
    switch (action) {
      case 'contact':
        final f = (await food.get(
          const GetOptions(source: Source.server),
        )).data()!;
        if (f['reservedAt'] != data['reservedAt']) throw 'Reservation changed.';
        final other = f['owner'] == uid ? f['recipient'] : f['owner'];
        final contacts = food.collection('contacts');
        if (data.containsKey('phone')) {
          await contacts.doc(uid).set({
            'phone': data['phone'],
            'reservedAt': f['reservedAt'],
          });
          return data['phone'];
        }
        return (await contacts
                    .doc(other)
                    .get(const GetOptions(source: Source.server)))
                .data()?['phone'] ??
            '';
      case 'cancel':
        batch.update(food, {
          'status': 'Available',
          'recipient': FieldValue.delete(),
          'reservedAt': FieldValue.delete(),
        });
        batch.delete(secret);
        await batch.commit();
        return '';
      case 'claim':
        final pin = (1000 + Random.secure().nextInt(9000)).toString();
        batch.update(food, {
          'reservedAt': FieldValue.serverTimestamp(),
          'recipient': uid,
          'status': 'Claimed',
        });
        batch.set(secret, {'pin': pin, 'recipient': uid});
        await batch.commit();
        return pin;
      case 'pin':
        return (await secret.get(
          const GetOptions(source: Source.server),
        )).get('pin');
      case 'complete':
        // Rules check the submitted PIN without exposing it to the donor.
        batch.update(secret, {'proof': data['pin']});
        batch.update(food, {'status': 'Completed'});
        try {
          await batch.commit();
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied')
            throw 'Incorrect PIN or pickup unavailable.';
          rethrow;
        }
        return '';
      case 'delete':
        return food.delete();
      default:
        throw 'Unknown action';
    }
  }
}
