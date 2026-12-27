import 'dart:io';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/ui.dart';

class Editor extends StatefulWidget {
  final Food? food;
  const Editor({super.key, this.food});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final key = GlobalKey<FormState>();
  final name = TextEditingController(),
      count = TextEditingController(),
      address = TextEditingController(),
      desc = TextEditingController();
  String category = categories.first;
  String? path;
  List selected = [];
  double? lat, lng;
  bool locating = false;
  int hours = 2;
  @override
  void initState() {
    super.initState();
    final s = store(context), f = widget.food;
    address.text = s.profile['address'] ?? '';
    if (f != null) {
      name.text = f.name;
      count.text = '${f.count}';
      address.text = f.data['address'];
      desc.text = f.data['description'];
      selected = List.of(f.data['tags']);
      category = f.data['category'];
      lat = f.lat;
      lng = f.lng;
      hours = 0;
    }
  }

  void clearOldLocation() {
    if (lat == null) return;
    setState(() {
      lat = null;
      lng = null;
    });
  }

  Future<void> useGps(Store s) async {
    locating = true;
    final original = address.text;
    try {
      await s.locate();
      if (!mounted) return;
      final x = s.lat!, y = s.lng!;
      var label = '${x.toStringAsFixed(6)}, ${y.toStringAsFixed(6)}';
      try {
        final places = await Geocoding()
            .placemarkFromCoordinates(x, y)
            .timeout(const Duration(seconds: 8));
        if (places.isNotEmpty) {
          final p = places.first;
          final street = p.street?.contains(',') == true
              ? p.street!
              : {p.street, p.subLocality, p.locality, p.country}
                    .whereType<String>()
                    .where((part) => part.isNotEmpty)
                    .join(', ');
          if (street.isNotEmpty && street.length <= 100) label = street;
        }
      } catch (_) {
        // GPS still works when the device cannot look up a street name.
      }
      if (!mounted || address.text != original) return;
      address.text = label;
      setState(() {
        lat = x;
        lng = y;
      });
    } finally {
      locating = false;
    }
  }

  Future<(double, double)> pickupPoint(Store s, String text) async {
    if (lat != null) return (lat!, lng!);
    if (cloud && !spark) {
      final point = await s.call('geocode', {'address': text});
      return (
        (point['lat'] as num).toDouble(),
        (point['lng'] as num).toDouble(),
      );
    }
    try {
      final results = await Geocoding()
          .locationFromAddress(text)
          .timeout(const Duration(seconds: 12));
      final point = results.first;
      return (point.latitude, point.longitude);
    } catch (_) {
      throw 'Address not found. Include the city, check your connection or use GPS.';
    }
  }

  Future<void> checkAddress(Store s) async {
    final text = address.text.trim();
    if (text.isEmpty) {
      message('Enter a pickup address first.');
      return;
    }
    if (locating || lat != null) return;
    try {
      final (x, y) = await pickupPoint(s, text);
      if (!mounted || locating || address.text.trim() != text || lat != null)
        return;
      setState(() {
        lat = x;
        lng = y;
      });
    } catch (e) {
      if (mounted) message(friendlyError(e));
    }
  }

  @override
  void dispose() {
    for (final t in [name, count, address, desc]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> pick(ImageSource source) async {
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 72,
      );
      if (image != null && mounted) setState(() => path = image.path);
    } catch (e) {
      message(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = store(c);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.food == null ? 'Donate food' : 'Edit donation'),
      ),
      body: Form(
        key: key,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            section('Food information'),
            if (path != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.file(File(path!), height: 180, fit: BoxFit.cover),
              )
            else if (widget.food != null)
              photo(widget.food!, size: 140),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Camera'),
                ),
                TextButton.icon(
                  onPressed: () => pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ],
            ),
            gap,
            field('Food name', name),
            field('Description and allergens', desc, max: 400),
            const SafetyGuide(),
            field('Servings', count, number: true),
            gap,
            section('Category'),
            Wrap(
              spacing: 6,
              children: [
                for (final v in categories)
                  ChoiceChip(
                    label: Text(v),
                    selected: category == v,
                    onSelected: (_) => setState(() => category = v),
                  ),
              ],
            ),
            gap,
            section('Dietary tags & allergens'),
            Wrap(
              spacing: 6,
              children: [
                for (final t in tags)
                  FilterChip(
                    label: Text(t),
                    selected: selected.contains(t),
                    onSelected: (v) => setState(() {
                      if (v) {
                        selected.add(t);
                      } else {
                        selected.remove(t);
                      }
                    }),
                  ),
              ],
            ),
            gap,
            section('Pickup details'),
            field(
              'Public pickup address',
              address,
              onChanged: (_) => clearOldLocation(),
              suffix: lat == null
                  ? IconButton(
                      tooltip: 'Check pickup address',
                      icon: const Icon(Icons.search, color: green),
                      onPressed: () => checkAddress(s),
                    )
                  : const Icon(Icons.place, color: green),
            ),
            ActionButton('Use current GPS for pickup', () => useGps(s)),
            gap,
            Text(
              lat == null
                  ? 'Enter a public meeting place and city, or use GPS to fill the address.'
                  : 'Pickup pin: ${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}. Editing the address moves the pin.',
            ),
            gap,
            DropdownButtonFormField<int>(
              initialValue: hours,
              decoration: const InputDecoration(labelText: 'Pickup deadline'),
              items: [
                if (widget.food != null)
                  const DropdownMenuItem(
                    value: 0,
                    child: Text('Keep original deadline'),
                  ),
                for (final h in [1, 2, 3, 4, 6])
                  DropdownMenuItem(value: h, child: Text('$h h from now')),
              ],
              onChanged: (v) => hours = v!,
            ),
            gap,
            ActionButton(
              widget.food == null ? 'Post donation' : 'Save changes',
              () async {
                if (!key.currentState!.validate()) return;
                if (hours == 0 && widget.food!.end <= now)
                  throw 'Listing expired';
                if (locating) throw 'Wait for GPS to finish.';
                final pickup = address.text.trim();
                final previousLat = lat;
                final (x, y) = await pickupPoint(s, pickup);
                if (!mounted) return;
                if (locating ||
                    pickup != address.text.trim() ||
                    previousLat != lat) {
                  throw 'Pickup changed. Review the address and save again.';
                }
                if (!key.currentState!.validate()) return;
                await s.save(
                  {
                    'name': name.text.trim(),
                    'count': int.parse(count.text.trim()),
                    'description': desc.text.trim(),
                    'address': address.text.trim(),
                    'category': category,
                    'tags': selected,
                    'lat': x,
                    'lng': y,
                    'end': hours == 0
                        ? widget.food!.end
                        : now + hours * 3600000,
                  },
                  path,
                  widget.food,
                );
                if (c.mounted) Navigator.pop(c);
                message('Donation saved. See Activity.');
              },
            ),
            gap,
          ],
        ),
      ),
    );
  }
}
