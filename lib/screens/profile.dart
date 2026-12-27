import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import '../widgets/ui.dart';

class Profile extends StatefulWidget {
  const Profile({super.key});
  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  final key = GlobalKey<FormState>();
  final name = TextEditingController(),
      phone = TextEditingController(),
      address = TextEditingController();
  List people = [], notes = [];
  @override
  void initState() {
    super.initState();
    final p = store(context).profile;
    name.text = p['name'];
    phone.text = p['phone'] ?? '';
    address.text = p['address'] ?? '';
  }

  @override
  void dispose() {
    for (final t in [name, phone, address]) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final photo = s.prefs.getString(s.photoKey);
    final meals = s.mine
        .where((f) => f.status == 'Completed')
        .fold<int>(0, (a, f) => a + f.count);
    return Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
        children: [
          Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'Profile picture',
                onSelected: (action) async {
                  try {
                    if (action == 'remove') {
                      await s.avatar(null);
                      return;
                    }
                    final file = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 420,
                      maxHeight: 420,
                      imageQuality: 75,
                    );
                    if (file != null && mounted) await s.avatar(file.path);
                  } catch (e) {
                    message(friendlyError(e));
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'choose',
                    child: Text('Choose picture on this device'),
                  ),
                  if (photo != null)
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove picture'),
                    ),
                ],
                child: Badge(
                  label: const Icon(Icons.edit, size: 14, color: green),
                  backgroundColor: mint,
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: mint,
                    backgroundImage: photo == null
                        ? null
                        : MemoryImage(base64Decode(photo)),
                    child: photo == null
                        ? const Icon(Icons.person_outline, color: green)
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: title(s.profile['name'])),
            ],
          ),
          gap,
          section('Your impact'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Row(
                children: [
                  for (final item in [
                    (meals, s.donor ? 'Meals shared' : 'Meals rescued'),
                    (
                      s.mine.where((f) => f.status == 'Completed').length,
                      'Pickups completed',
                    ),
                    (
                      s.mine.where((f) => f.status == 'Claimed').length,
                      'Reserved pickups',
                    ),
                  ])
                    Expanded(
                      child: Column(
                        children: [
                          title('${item.$1}'),
                          Text(item.$2, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          gap,
          if (meals > 0) ...[
            Text(
              'Servings rescued by category',
              style: Theme.of(c).textTheme.titleMedium,
            ),
            for (final category in categories) ...impactBar(s, category, meals),
          ] else
            const Text(
              'Complete your first pickup to see servings rescued by food category.',
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark mode'),
            value: s.dark,
            onChanged: s.setDark,
          ),
          gap,
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: const Text('About RizqShare'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showAboutDialog(
              context: c,
              applicationName: 'RizqShare',
              applicationVersion: '1.1.0',
              applicationIcon: const Icon(
                Icons.volunteer_activism,
                color: green,
              ),
              children: const [
                Text(
                  'Share extra food with people nearby. Choose Donor to offer a meal or Recipient to reserve one. Switch anytime using the top bar.',
                ),
                gap,
                Text(
                  'Asia Batool Naqvi, Ammar Arif and Anabia Khan\nAir University | BSIT Semester 3\nMobile Computing',
                ),
              ],
            ),
          ),
          section('Personal details'),
          if (s.profile['verified'] == true) badge('Verified charity'),
          field('Name', name),
          field('Phone', phone, optional: true),
          field('Default address', address, optional: true),
          ActionButton('Save profile', () async {
            if (key.currentState!.validate()) {
              await s.updateProfile({
                'name': name.text.trim(),
                'address': address.text.trim(),
                'phone': phone.text.trim(),
              });
              message('Profile saved');
            }
          }),
          gap,
          if (cloud && !spark && !s.donor && !s.admin)
            ActionButton('Use current location for nearby alerts', () async {
              await s.locate();
              await s.updateProfile({'lat': s.lat, 'lng': s.lng});
              message('Saved for alerts within 10 km');
            }),
          gap,
          if (!s.admin)
            OutlinedButton.icon(
              onPressed: () => s.selectMode(null),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Switch role'),
            ),
          if (cloud)
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await s.logout();
                } catch (e) {
                  message(friendlyError(e));
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          if (s.admin) ...[
            gap,
            ActionButton('Review members and feedback', () async {
              final data = await s.call('review');
              if (mounted)
                setState(() {
                  people = data['people'];
                  notes = data['notes'];
                });
            }),
            for (final p in people)
              ListTile(
                title: Text(p['name']),
                subtitle: Text(p['phone'] ?? ''),
                trailing: TextButton(
                  onPressed: () async {
                    try {
                      await s.call('verify', {'id': p['id']});
                      if (mounted) setState(() => p['verified'] = true);
                    } catch (e) {
                      message(e.toString());
                    }
                  },
                  child: Text(p['verified'] == true ? 'Verified' : 'Verify'),
                ),
              ),
            for (final n in notes) ListTile(title: Text(n['text'])),
          ],
        ],
      ),
    );
  }
}

List<Widget> impactBar(Store s, String category, int total) {
  final servings = s.mine
      .where((f) => f.status == 'Completed' && f.data['category'] == category)
      .fold<int>(0, (n, f) => n + f.count);
  return servings == 0
      ? []
      : [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(category),
            trailing: Text('$servings'),
            subtitle: LinearProgressIndicator(value: servings / total),
          ),
        ];
}
