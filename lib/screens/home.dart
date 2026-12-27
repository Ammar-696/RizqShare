import '../widgets/ui.dart';
import 'editor.dart';
import 'details.dart';
import 'profile.dart';
import 'map.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final seen = s.seen.toSet();
    final unread = s.notices.where((n) => !seen.contains(n.$2)).length;
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'RizqShare',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -1),
          ),
        ),
        actions: [
          if (index == 0)
            IconButton(
              tooltip: 'Update nearby distances',
              onPressed: () async {
                try {
                  await s.locate();
                  message('Distances updated');
                } catch (e) {
                  message(friendlyError(e));
                }
              },
              icon: Icon(
                s.lat == null ? Icons.location_searching : Icons.my_location,
                size: 20,
              ),
            ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => open(c, const Notices()),
            icon: Badge.count(
              count: unread,
              isLabelVisible: unread > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          if (s.admin)
            badge('Admin')
          else
            TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: Theme.of(c).colorScheme.primaryContainer,
                foregroundColor: Theme.of(c).colorScheme.onPrimaryContainer,
              ),
              onPressed: () => s.selectMode(null),
              icon: const Icon(Icons.swap_horiz_rounded, size: 19),
              label: Text(s.mode!),
            ),
          const SizedBox(width: 14),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (s.cached && index != 3)
              Material(
                color: Theme.of(c).colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Waiting for a connection'),
                  subtitle: const Text('Saved listings may be out of date.'),
                  trailing: TextButton(
                    onPressed: s.refreshListings,
                    child: const Text('Retry'),
                  ),
                ),
              ),
            Expanded(
              child: s.loading && index != 3
                  ? Semantics(
                      label: 'Loading donations',
                      child: ListView(
                        padding: const EdgeInsets.all(18),
                        children: [
                          const LinearProgressIndicator(),
                          gap,
                          for (int i = 0; i < 3; i++)
                            const Card(
                              margin: EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    SizedBox.square(
                                      dimension: 82,
                                      child: ColoredBox(
                                        color: Color(0x20859090),
                                      ),
                                    ),
                                    SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          LinearProgressIndicator(
                                            value: 0,
                                            minHeight: 14,
                                          ),
                                          gap,
                                          FractionallySizedBox(
                                            widthFactor: .65,
                                            child: LinearProgressIndicator(
                                              value: 0,
                                              minHeight: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : s.error != null && index != 3
                  ? Center(
                      child: emptyState(
                        Icons.cloud_off_outlined,
                        'Couldn’t load listings',
                        s.error!,
                      ),
                    )
                  : [
                      const Feed(),
                      const MapPage(),
                      const Activity(),
                      const Profile(),
                    ][index],
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: s.donor && index >= 2 ? index + 1 : index,
        onDestinationSelected: (v) {
          if (s.donor && v == 2) {
            open(c, const Editor());
            return;
          }
          setState(() => index = s.donor && v > 2 ? v - 1 : v);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
          if (s.donor)
            const NavigationDestination(
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: green,
                child: Icon(Icons.add, color: Colors.white),
              ),
              label: 'Donate',
              tooltip: 'Donate food',
            ),
          const NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Activity',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class Feed extends StatefulWidget {
  const Feed({super.key});
  @override
  State<Feed> createState() => _FeedState();
}

class _FeedState extends State<Feed> {
  bool savedOnly = false;
  late final search = TextEditingController(text: store(context).query);
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final saved = s.saved;
    final list = s.sorted
        .where((f) => !savedOnly || saved.contains(f.id))
        .toList();
    final filtered =
        s.query.isNotEmpty ||
        s.category != 'All' ||
        s.tag != 'All' ||
        s.hours != 0 ||
        s.radius != 0 ||
        savedOnly;
    final accent = Theme.of(c).colorScheme.primary;
    return RefreshIndicator(
      onRefresh: s.refreshListings,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Text(
            'Hello, ${s.profile['name'].toString().split(' ').first}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: accent, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          title(s.donor ? 'Share a meal' : 'Find a meal'),
          gap,
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: search,
                  onChanged: s.search,
                  decoration: InputDecoration(
                    hintText: 'Search food',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: s.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              search.clear();
                              s.search('');
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: 'Filters',
                onPressed: () => filters(c),
                icon: Badge(
                  isLabelVisible:
                      s.hours != 0 || s.radius != 0 || s.tag != 'All',
                  child: const Icon(Icons.tune),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final v in ['All', ...categories])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: v == 'All'
                          ? null
                          : Icon(foodIcons[categories.indexOf(v)], size: 17),
                      label: Text(v),
                      selected: s.category == v,
                      onSelected: (_) => s.filter(v, s.tag, s.hours, s.radius),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${savedOnly ? 'Saved' : 'Available'} · ${list.length}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Sort by ${s.order}',
                initialValue: s.order,
                icon: const Icon(Icons.sort),
                itemBuilder: (_) => [
                  for (final v in ['Newest', 'Nearest', 'Expiring soon'])
                    CheckedPopupMenuItem(
                      value: v,
                      checked: s.order == v,
                      child: Text(v),
                    ),
                ],
                onSelected: (v) async {
                  try {
                    if (v == 'Nearest' && s.lat == null) await s.locate();
                    if (mounted) setState(() => s.order = v);
                  } catch (e) {
                    message(friendlyError(e));
                  }
                },
              ),
              IconButton(
                tooltip: savedOnly ? 'Show all' : 'Saved listings',
                onPressed: () => setState(() => savedOnly = !savedOnly),
                icon: Icon(
                  savedOnly ? Icons.favorite : Icons.favorite_border,
                  color: accent,
                ),
              ),
            ],
          ),
          if (list.isEmpty) ...[
            emptyState(
              Icons.restaurant_outlined,
              savedOnly && saved.isEmpty
                  ? 'No saved meals yet'
                  : filtered
                  ? 'No matching meals'
                  : 'No meals available yet',
              savedOnly && saved.isEmpty
                  ? 'Tap the bookmark on a meal to save it here.'
                  : filtered
                  ? 'Try a different search or clear your filters.'
                  : s.donor
                  ? 'Tap Donate to share food with your community.'
                  : 'New donations will appear here.',
            ),
            if (filtered)
              TextButton(
                onPressed: () {
                  search.clear();
                  s.search('');
                  s.filter('All', 'All', 0, 0);
                  setState(() => savedOnly = false);
                },
                child: const Text('Show all meals'),
              ),
          ],
          for (final f in list) FoodCard(f),
        ],
      ),
    );
  }
}

class FoodCard extends StatelessWidget {
  final Food f;
  const FoodCard(this.f, {super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final km = s.distance(f);
    final accent = Theme.of(c).colorScheme.primary;
    final active = ['Claimed', 'Available'].contains(f.status);
    final urgent = f.end - now <= 1800000;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(c, Details(f.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              photo(f, size: 90),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      f.data['address'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(c).textTheme.bodySmall,
                    ),
                    Text(
                      '${f.count} serving${f.count == 1 ? '' : 's'}${km.isFinite ? " · ${km.toStringAsFixed(1)} km" : ""}',
                      style: Theme.of(c).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    if (f.status != 'Available') badge(f.status),
                    if (active)
                      Text(
                        f.remaining,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: urgent
                              ? (s.dark
                                    ? Colors.amber
                                    : const Color(0xff9a5000))
                              : accent,
                        ),
                      ),
                  ],
                ),
              ),
              if (f.status == 'Available')
                IconButton(
                  tooltip: s.saved.contains(f.id)
                      ? 'Remove from saved'
                      : 'Save listing',
                  onPressed: () => s.toggleSaved(f.id),
                  icon: Icon(
                    s.saved.contains(f.id)
                        ? Icons.favorite
                        : Icons.favorite_outline,
                    color: accent,
                    size: 21,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class Activity extends StatefulWidget {
  const Activity({super.key});
  @override
  State<Activity> createState() => _ActivityState();
}

class _ActivityState extends State<Activity> {
  String filter = 'Active';
  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final all = s.admin ? s.foods : s.mine;
    final items = all
        .where(
          (f) => filter == 'Active'
              ? ['Available', 'Claimed'].contains(f.status)
              : f.status == filter,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        title(s.admin ? 'Moderate listings' : 'My activity'),
        gap,
        Wrap(
          spacing: 8,
          children: [
            for (final v in ['Active', 'Completed', 'Expired'])
              ChoiceChip(
                label: Text(v),
                selected: filter == v,
                onSelected: (_) => setState(() => filter = v),
              ),
          ],
        ),
        gap,
        if (items.isEmpty)
          emptyState(
            Icons.history,
            'No ${filter.toLowerCase()} pickups',
            filter == 'Completed'
                ? 'Confirm a pickup with its PIN to count it here.'
                : filter == 'Expired'
                ? 'Unfinished pickups appear here after their deadline.'
                : s.donor
                ? 'Your donations will appear here.'
                : 'Your claimed meals will appear here.',
          ),
        for (final f in items) FoodCard(f),
      ],
    );
  }
}

Future<void> filters(BuildContext c) async {
  final s = store(c);
  var category = s.category, tag = s.tag, h = s.hours, r = s.radius;
  await showModalBottomSheet(
    context: c,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        Widget choices(
          String label,
          List options,
          dynamic current,
          Function select,
        ) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            Wrap(
              spacing: 6,
              children: [
                for (final v in options)
                  ChoiceChip(
                    label: Text(v == 0 ? 'Any' : '$v'),
                    selected: current == v,
                    onSelected: (_) => update(() => select(v)),
                  ),
              ],
            ),
            gap,
          ],
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title('Filter meals'),
                gap,
                choices(
                  'Category',
                  ['All', ...categories],
                  category,
                  (v) => category = v,
                ),
                choices('Food tags', ['All', ...tags], tag, (v) => tag = v),
                choices('Pickup within hours', [0, 1, 2, 4], h, (v) => h = v),
                choices('Distance in km', [0, 2, 5, 10], r, (v) => r = v),
                ActionButton('Apply filters', () async {
                  if (r != 0 && s.lat == null) await s.locate();
                  s.filter(category, tag, h, r);
                  if (ctx.mounted) Navigator.pop(ctx);
                }),
                TextButton(
                  onPressed: () {
                    s.filter('All', 'All', 0, 0);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Clear filters'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class Notices extends StatelessWidget {
  const Notices({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>();
    final notices = s.notices, seen = s.seen;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notices.any((n) => !seen.contains(n.$2)))
            TextButton(
              onPressed: s.markRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: notices.isEmpty
          ? Center(
              child: emptyState(
                Icons.notifications_none,
                'All caught up',
                'Claims, pickup reminders and completed meals will appear here.',
              ),
            )
          : ListView(
              children: [
                for (final n in notices)
                  ListTile(
                    leading: Badge(
                      isLabelVisible: !seen.contains(n.$2),
                      child: const Icon(Icons.restaurant),
                    ),
                    title: Text(n.$3),
                    subtitle: Text('${n.$1.name} - ${n.$1.remaining}'),
                    onTap: () {
                      s.prefs.setStringList(
                        'seen-${s.uid}',
                        {...seen, n.$2}.toList(),
                      );
                      s.markOpened();
                      open(c, Details(n.$1.id));
                    },
                  ),
              ],
            ),
    );
  }
}
