import 'package:url_launcher/url_launcher.dart';
import '../widgets/ui.dart';
import 'editor.dart';

class Details extends StatefulWidget {
  final String id;
  const Details(this.id, {super.key});
  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  String code = '', input = '';
  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final f = s.foods.where((f) => f.id == widget.id).firstOrNull;
    if (f == null)
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Listing removed')),
      );
    final owner = f.owner == s.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Pickup details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          photo(f, size: 202),
          gap,
          Row(
            children: [
              Expanded(child: title(f.name)),
              IconButton(
                tooltip: s.saved.contains(f.id)
                    ? 'Remove from saved'
                    : 'Save listing',
                onPressed: () => s.toggleSaved(f.id),
                icon: Icon(
                  s.saved.contains(f.id)
                      ? Icons.favorite
                      : Icons.favorite_outline,
                  color: Theme.of(c).colorScheme.primary,
                ),
              ),
            ],
          ),
          gap,
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              badge(f.status),
              badge(f.data['category']),
              for (final t in f.data['tags']) badge(t),
            ],
          ),
          gap,
          Text(f.data['description']),
          gap,
          Card(
            elevation: 0,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: Text('${f.count} servings'),
                ),
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: Text(
                    f.remaining,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: f.status == 'Expired'
                          ? Theme.of(c).colorScheme.error
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    '${MaterialLocalizations.of(c).formatMediumDate(DateTime.fromMillisecondsSinceEpoch(f.end))} · ${TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(f.end)).format(c)}',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(f.data['address']),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.directions_rounded),
                  label: const Text('Get directions'),
                  onPressed: () async {
                    try {
                      final opened = await launchUrl(
                        Uri.https('www.google.com', '/maps/dir/', {
                          'api': '1',
                          'destination': '${f.lat},${f.lng}',
                        }),
                        mode: LaunchMode.externalApplication,
                      );
                      if (!opened)
                        message(
                          'Open a map app and search for the pickup address.',
                        );
                    } catch (_) {
                      message(
                        'Could not open maps. Search for the pickup address manually.',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          gap,
          if (f.status != 'Expired') ...[
            Row(
              children: [
                for (final step in ['Available', 'Claimed', 'Completed'])
                  Expanded(
                    child: Column(
                      children: [
                        LinearProgressIndicator(
                          value:
                              [
                                    'Available',
                                    'Claimed',
                                    'Completed',
                                  ].indexOf(step) <=
                                  [
                                    'Available',
                                    'Claimed',
                                    'Completed',
                                  ].indexOf(f.status)
                              ? 1
                              : 0,
                        ),
                        const SizedBox(height: 6),
                        Text(step, style: Theme.of(c).textTheme.bodySmall),
                      ],
                    ),
                  ),
              ],
            ),
            gap,
          ],
          const SafetyGuide(),
          if (f.status == 'Claimed' && (owner || s.uid == f.recipient))
            ExpansionTile(
              title: Text(owner ? 'Contact recipient' : 'Contact donor'),
              leading: const Icon(Icons.phone_outlined),
              children: [
                const Text(
                  'Only share your number if you are comfortable being contacted. Access in the app ends with this reservation.',
                ),
                ActionButton('Share my profile number', () async {
                  final phone = (s.profile['phone'] as String? ?? '')
                      .replaceAll(RegExp(r'[ ()-]'), '');
                  if (phone.isEmpty)
                    throw 'Save a phone number in Profile first.';
                  if (await confirm(c, 'Share $phone for this pickup?')) {
                    await s.contact(f, share: phone);
                    message('Number shared');
                  }
                }),
                ActionButton('Open dialer', () async {
                  final number = await s.contact(f);
                  if (number.isEmpty)
                    throw 'The other person has not shared a number yet.';
                  if (!await launchUrl(Uri(scheme: 'tel', path: number)))
                    message('Cannot open dialer');
                }),
              ],
            ),
          if (f.status == 'Available' && !owner && !s.donor && !s.admin)
            ActionButton('Claim food', () async {
              final pin = await s.action(f, 'claim');
              if (mounted) setState(() => code = pin);
              message('Reserved. Show your PIN at pickup.');
            }),
          if (f.status == 'Claimed' && s.uid == f.recipient) ...[
            ActionButton('Cancel reservation', () async {
              if (!await confirm(c, 'Release this meal for someone else?'))
                return;
              await s.action(f, 'cancel');
              if (mounted) setState(() => code = '');
              message('Reservation cancelled');
            }),
            if (code.isEmpty)
              ActionButton('Show pickup PIN', () async {
                final pin = await s.action(f, 'pin');
                if (mounted) setState(() => code = pin);
              })
            else
              Center(child: title('Pickup PIN   $code')),
            gap,
            const Text(
              'Share this PIN with the donor only when collecting the food.',
            ),
          ],
          if (f.status == 'Claimed' && owner) ...[
            TextField(
              maxLength: 4,
              keyboardType: TextInputType.number,
              onChanged: (v) => input = v,
              decoration: const InputDecoration(
                labelText: 'Recipient’s four-digit PIN',
              ),
            ),
            ActionButton('Confirm handoff', () async {
              if (input.length != 4) throw 'Enter four digits';
              await s.action(f, 'complete', input);
              if (c.mounted) {
                Navigator.of(c).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => PickupSuccess(f)),
                );
              }
            }),
          ],
          if (f.status == 'Available' && owner)
            ActionButton('Edit donation', () async {
              await open(c, Editor(food: f));
            }),
          if (s.admin || owner && ['Available', 'Expired'].contains(f.status))
            TextButton(
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: c,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete this listing?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (yes == true) {
                  try {
                    await s.action(f, 'delete');
                    if (c.mounted) Navigator.pop(c);
                  } catch (e) {
                    message(e.toString());
                  }
                }
              },
              child: const Text('Delete listing'),
            ),
        ],
      ),
    );
  }
}

Future<bool> confirm(BuildContext c, String question) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;

class PickupSuccess extends StatelessWidget {
  final Food meal;
  const PickupSuccess(this.meal, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pickup receipt')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutBack,
                tween: Tween(begin: 0.6, end: 1.0),
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: const CircleAvatar(
                  radius: 54,
                  backgroundColor: mint,
                  child: Icon(Icons.check_rounded, size: 70, color: green),
                ),
              ),
              gap,
              title('Pickup complete'),
              gap,
              Text(
                meal.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${meal.count} ${meal.count == 1 ? "serving" : "servings"} shared',
              ),
              gap,
              const Text(
                'Thank you for sharing food with your community. You can see your updated totals in Profile.',
                textAlign: TextAlign.center,
              ),
              gap,
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
