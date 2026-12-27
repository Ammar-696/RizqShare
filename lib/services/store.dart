import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geolocator/geolocator.dart';
import '../models/food.dart';

import 'spark_store.dart';

const spark = bool.fromEnvironment('SPARK');
const cloud = spark || bool.fromEnvironment('CLOUD');
const maps = bool.fromEnvironment('MAPS');
final messenger = GlobalKey<ScaffoldMessengerState>();
String friendlyError(Object e) {
  if (e is TimeoutException || e is SocketException)
    return 'Connection interrupted. Check your internet and retry.';
  if (e is! FirebaseException) return e.toString();
  return switch (e.code) {
    'email-already-in-use' =>
      'This email is registered. Sign in or reset your password.',
    'invalid-email' => 'Enter a valid email address.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'Check your email and password and try again.',
    'too-many-requests' => 'Too many attempts. Please wait a few minutes.',
    'weak-password' => 'Choose a stronger password.',
    'permission-denied' =>
      'You don’t have access to this action. Check your account or refresh.',
    'unavailable' ||
    'network-request-failed' => 'Check your internet connection and try again.',
    _ => e.message ?? 'Something went wrong. Please try again.',
  };
}

void message(String s) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));
}

Store store(BuildContext c) => c.read<Store>();

class Store extends ChangeNotifier {
  final SharedPreferences prefs;
  bool get dark => prefs.getBool('dark') ?? false;
  void setDark(bool value) {
    prefs.setBool('dark', value);
    notifyListeners();
  }

  String get _savedKey => 'saved-$uid';
  List<String> get saved => prefs.getStringList(_savedKey) ?? [];
  void toggleSaved(String id) {
    final ids = saved;
    if (!ids.remove(id)) ids.add(id);
    prefs.setStringList(_savedKey, ids);
    notifyListeners();
  }

  Future<void> refreshListings() async {
    if (cloud) {
      try {
        await FirebaseFirestore.instance
            .collection('foods')
            .orderBy('created', descending: true)
            .get(const GetOptions(source: Source.server));
      } catch (e) {
        message(friendlyError(e));
      }
    } else {
      if (prefs.containsKey("demo")) loadDemo();
    }
    notifyListeners();
  }

  Future<void> restoreSession() async {
    if (!cloud) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 8));
      if (doc.exists) startFeed(user.uid, doc.data()!);
    } catch (_) {
      message('Please sign in again to continue.');
    }
  }

  Store(this.prefs) {
    final f = prefs.getString('filters');
    if (f != null) {
      final a = jsonDecode(f);
      category = a[0];
      tag = a[1];
      hours = a[2];
      radius = a[3];
    }
    if (!cloud) loadDemo();
    timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => notifyListeners(),
    );
    if (cloud && !spark)
      alerts = FirebaseMessaging.onMessage.listen(
        (m) => message(m.notification?.title ?? 'New activity'),
      );
  }
  late Timer timer;
  StreamSubscription? feed, alerts, refresh;
  String? uid;
  Data profile = {};
  String? mode;
  bool get donor => mode == 'Donor';
  void selectMode(String? value) {
    mode = admin ? 'Admin' : value;
    query = '';
    notifyListeners();
  }

  bool get admin => profile['role'] == 'Admin';
  List<Food> foods = [];
  bool loading = false;
  bool cached = false;
  String? error;
  String order = 'Newest';
  List<Food> get sorted {
    final list = available;
    if (order == 'Nearest')
      list.sort((a, b) => distance(a).compareTo(distance(b)));
    if (order == 'Expiring soon') list.sort((a, b) => a.end.compareTo(b.end));
    return list;
  }

  String get photoKey => 'avatar-$uid';
  Future<void> avatar(String? path) async {
    if (path == null) {
      await prefs.remove(photoKey);
    } else {
      final bytes = await File(path).readAsBytes();
      if (bytes.length > 300000) throw 'Choose a smaller picture.';
      await prefs.setString(photoKey, base64Encode(bytes));
    }
    notifyListeners();
  }

  List<(Food, String, String)> get notices => [
    for (final f in mine) ...[
      if (f.status == 'Claimed')
        (
          f,
          'claim-${f.id}-${f.recipient}-${f.data['reservedAt']}',
          donor ? 'Donation claimed' : 'Reservation confirmed',
        ),
      if (f.status == 'Completed') (f, 'done-${f.id}', 'Pickup completed'),
      if (f.status == 'Expired')
        (f, 'expired-${f.id}-${f.end}', 'Pickup expired'),
      if (['Available', 'Claimed'].contains(f.status) && f.end - now <= 1800000)
        (f, 'soon-${f.id}-${f.end}', 'Pickup ends soon'),
    ],
  ];
  List<String> get seen => prefs.getStringList('seen-$uid') ?? [];
  void markOpened() => notifyListeners();
  void markRead() {
    prefs.setStringList('seen-$uid', notices.map((n) => n.$2).toList());
    notifyListeners();
  }

  Future<String> contact(Food f, {String? share}) async {
    if (f.status != 'Claimed' || (uid != f.owner && uid != f.recipient))
      throw 'Pickup unavailable';
    if (share != null && !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(share))
      throw 'Save a phone number with 7 to 15 digits in Profile first.';
    if (cloud) {
      final reserved = f.data['reservedAt'];
      if (reserved == null) throw 'Contact sharing requires a new reservation.';
      final result = await call('contact', {
        'id': f.id,
        'reservedAt': reserved,
        if (share != null) 'phone': share,
      });
      return result == 'unshared' ? '' : result as String;
    }
    if (share != null) {
      f.data['contact-$uid'] = share;
      await persist();
      return share;
    }
    return f.data['contact-${donor ? f.recipient : f.owner}'] ?? '';
  }

  String query = '', category = 'All', tag = 'All';
  int radius = 0, hours = 0;
  double? lat, lng;
  double distance(Food f) => lat == null
      ? double.infinity
      : Geolocator.distanceBetween(lat!, lng!, f.lat, f.lng) / 1000;
  List<Food> get available => foods
      .where(
        (f) =>
            (donor || f.owner != uid) &&
            f.matches(query, category, tag, hours, distance(f), radius),
      )
      .toList();
  List<Food> get mine =>
      foods.where((f) => donor ? f.owner == uid : f.recipient == uid).toList();
  void search(String s) {
    query = s;
    notifyListeners();
  }

  void filter(String c, String t, int h, int r) {
    category = c;
    tag = t;
    hours = h;
    radius = r;
    prefs.setString('filters', jsonEncode([c, t, h, r]));
    notifyListeners();
  }

  Future<void> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'Turn on Location in device settings and try again.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw 'Allow location access in Settings > Apps > RizqShare > Permissions.';
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw 'Location permission is required to use GPS.';
    }
    final p = await Geolocator.getCurrentPosition().timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw 'GPS timed out. Try again with a clearer signal.',
    );
    lat = p.latitude;
    lng = p.longitude;
    notifyListeners();
  }

  void loadDemo() {
    final raw = prefs.getString('demo');
    if (raw != null) {
      foods = [for (final d in jsonDecode(raw)) Food(d)];
      return;
    }
    for (int i = 0; i < 3; i++) {
      foods.add(
        Food({
          'id': 'sample$i',
          'owner': 'Donor',
          'name': ['Chicken Biryani', 'Fresh Bread', 'Vegetable Rice'][i],
          'address': ['F-8, Islamabad', 'G-9, Islamabad', 'F-10, Islamabad'][i],
          'lat': [33.711, 33.691, 33.696][i],
          'lng': [73.043, 73.032, 73.013][i],
          'count': [5, 10, 3][i],
          'category': i == 1 ? 'Bakery' : 'Meals',
          'description': [
            'Rice with chicken and spices',
            'Whole wheat loaves',
            'Rice with mixed vegetables',
          ][i],
          'tags': [
            ['Halal'],
            ['Contains gluten'],
            ['Vegetarian'],
          ][i],
          'status': 'Available',
          'end': now + [2, 4, 1][i] * 3600000,
        }),
      );
    }
    persist();
  }

  Future<void> persist() async {
    await prefs.setString(
      'demo',
      jsonEncode(foods.map((f) => f.data).toList()),
    );
  }

  Future<dynamic> call(String action, [Data fields = const {}]) async => spark
      ? SparkStore().call(action, fields)
      : (await FirebaseFunctions.instance.httpsCallable('operate').call({
          'action': action,
          ...fields,
        })).data;
  Future<void> login(
    String email,
    String pass,
    String role,
    String name,
    bool register,
  ) async {
    if (!cloud) {
      uid = role;
      profile = jsonDecode(
        prefs.getString(role) ?? jsonEncode({'name': role, 'role': role}),
      );
      lat = 33.705;
      lng = 73.04;
    } else {
      final auth = FirebaseAuth.instance;
      if (register) {
        await auth.createUserWithEmailAndPassword(email: email, password: pass);
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      }
      final id = auth.currentUser!.uid;
      final doc = FirebaseFirestore.instance.collection('users').doc(id);
      final snapshot = await doc.get(const GetOptions(source: Source.server));
      final data =
          snapshot.data() ??
          {
            'role': 'Member',
            'name': name.isEmpty ? email.split('@').first : name,
          };
      if (!snapshot.exists) await call('register', data);
      startFeed(id, data);
    }
    selectMode(role);
  }

  void startFeed(String id, Data data) {
    profile = data;
    mode = admin ? 'Admin' : null;
    uid = id;
    loading = true;
    cached = false;
    error = null;
    feed = FirebaseFirestore.instance
        .collection('foods')
        .orderBy('created', descending: true)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (s) {
            cached = s.metadata.isFromCache;
            if (!s.metadata.hasPendingWrites)
              foods = s.docs.map((d) => Food(d.data())).toList();
            loading = false;
            error = null;
            notifyListeners();
          },
          onError: (e) {
            loading = false;
            error = friendlyError(e);
            notifyListeners();
          },
        );
    if (!spark) unawaited(enableAlerts(id));
    notifyListeners();
  }

  Future<void> enableAlerts(String id) async {
    try {
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      final token = await m.getToken();
      if (uid != id) return;
      if (token != null) await call('token', {'token': token});
      if (uid == id)
        refresh = m.onTokenRefresh.listen((t) => call('token', {'token': t}));
    } catch (_) {
      message('Push alerts unavailable. Check device permissions.');
    }
  }

  Future<void> logout() async {
    if (cloud) {
      await refresh?.cancel();
      await feed?.cancel();
      try {
        if (!spark) await call('token', {'token': ''});
      } catch (_) {}
      await FirebaseAuth.instance.signOut();
      foods = [];
    }
    order = 'Newest';
    uid = null;
    mode = null;
    profile = {};
    query = '';
    lat = null;
    lng = null;
    notifyListeners();
  }

  Future<void> updateProfile(Data fields) async {
    if (cloud) await call('profile', fields);
    profile.addAll(fields);
    if (!cloud) await prefs.setString(uid!, jsonEncode(profile));
    notifyListeners();
  }

  Future<void> save(Data fields, String? path, Food? old) async {
    if (cloud && cached) throw 'Reconnect and refresh before posting.';
    if (!donor) throw 'Switch to Donor to post food.';
    if (path != null) {
      if (cloud && !spark) {
        final ref = FirebaseStorage.instance.ref('photos/$uid/$now.jpg');
        await ref.putFile(
          File(path),
          SettableMetadata(contentType: 'image/jpeg'),
        );
        fields['photo'] = await ref.getDownloadURL();
      } else {
        final bytes = await File(path).readAsBytes();
        if (spark && bytes.length > 300000)
          throw 'Choose a smaller photo (300 KB maximum).';
        fields['photo'] = base64Encode(bytes);
      }
    }
    if (cloud) {
      await call('save', {'fields': fields, 'id': old?.id});
      return;
    }
    if (old == null) {
      foods.insert(
        0,
        Food({...fields, 'owner': uid, 'id': '$now', 'status': 'Available'}),
      );
    } else {
      if (old.owner != uid || old.status != 'Available')
        throw 'Listing unavailable';
      old.data.addAll(fields);
    }
    await persist();
    notifyListeners();
  }

  Future<String> action(Food f, String op, [String pin = '']) async {
    if (op == 'claim' && (f.owner == uid || donor || admin))
      throw 'Choose another donation.';
    if (cloud && cached)
      throw 'Reconnect and refresh before changing a pickup.';
    if (cloud) return (await call(op, {'id': f.id, 'pin': pin})).toString();
    if (!foods.contains(f)) throw 'Listing removed';
    final d = f.data;
    if (op == 'claim' && f.status == 'Available' && uid == 'Recipient') {
      d['reservedAt'] = now;
      d['recipient'] = uid;
      d['status'] = 'Claimed';
      d['pin'] = (1000 + Random.secure().nextInt(9000)).toString();
    } else if (op == 'cancel' && f.status == 'Claimed' && uid == f.recipient) {
      d.remove('recipient');
      d.remove('reservedAt');
      d.remove('pin');
      d.removeWhere((k, v) => k.startsWith('contact-'));
      d['status'] = 'Available';
    } else if (op == 'complete' && f.owner == uid && f.status == 'Claimed') {
      if (pin != d['pin']) throw 'Incorrect pickup PIN';
      d.removeWhere((k, v) => k.startsWith('contact-'));
      d['status'] = 'Completed';
      d.remove('pin');
    } else if (op == 'pin' && f.recipient == uid && f.status == 'Claimed') {
      return d['pin'];
    } else if (op == 'delete' &&
        f.owner == uid &&
        ['Available', 'Expired'].contains(f.status)) {
      foods.remove(f);
    } else {
      throw 'This action is no longer available';
    }
    await persist();
    notifyListeners();
    return d['pin'] ?? '';
  }

  @override
  void dispose() {
    timer.cancel();
    feed?.cancel();
    alerts?.cancel();
    refresh?.cancel();
    super.dispose();
  }
}
