import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' as osm;
import 'package:latlong2/latlong.dart' as geo;
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../widgets/ui.dart';
import 'details.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool? google;
  bool followLocation = false;
  bool locating = false;
  Future<void> locate(Store s) async {
    setState(() => locating = true);
    try {
      await s.locate();
      if (mounted) setState(() => followLocation = true);
    } catch (e) {
      message(friendlyError(e));
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  void preview(Food f) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: photo(f, size: 56),
                title: Text(f.name),
                subtitle: Text(f.data['address']),
              ),
              gap,
              FilledButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  open(context, Details(f.id));
                },
                child: const Text('View pickup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    selectMap();
  }

  Future<void> selectMap() async {
    var enabled = maps;
    if (Platform.isAndroid) {
      const channel = MethodChannel('rizqshare/maps');
      enabled = await channel.invokeMethod<bool>('hasKey') ?? false;
    }
    if (mounted) setState(() => google = enabled);
  }

  @override
  Widget build(BuildContext c) {
    final s = c.watch<Store>(), list = s.available;
    final first = list.firstOrNull;
    final lat = (followLocation ? s.lat : first?.lat) ?? s.lat ?? 33.705;
    final lng = (followLocation ? s.lng : first?.lng) ?? s.lng ?? 73.04;
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (google == null)
                const Center(child: CircularProgressIndicator())
              else if (google!)
                GoogleMap(
                  key: ValueKey('$lat,$lng'),
                  initialCameraPosition: CameraPosition(
                    target: LatLng(lat, lng),
                    zoom: 12,
                  ),
                  myLocationEnabled: followLocation,
                  myLocationButtonEnabled: false,
                  markers: {
                    for (final f in list)
                      Marker(
                        markerId: MarkerId(f.id),
                        position: LatLng(f.lat, f.lng),
                        infoWindow: InfoWindow(
                          title: f.name,
                          snippet: 'View pickup',
                          onTap: () => preview(f),
                        ),
                      ),
                  },
                )
              else
                osm.FlutterMap(
                  key: ValueKey('$lat,$lng'),
                  options: osm.MapOptions(
                    initialCenter: geo.LatLng(lat, lng),
                    initialZoom: 12,
                  ),
                  children: [
                    osm.TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.rizqshare',
                      maxNativeZoom: 19,
                    ),
                    osm.MarkerLayer(
                      markers: [
                        if (followLocation)
                          osm.Marker(
                            point: geo.LatLng(lat, lng),
                            child: const CircleAvatar(
                              backgroundColor: Colors.white,
                              child: Icon(Icons.my_location, color: green),
                            ),
                          ),
                        for (final f in list)
                          osm.Marker(
                            point: geo.LatLng(f.lat, f.lng),
                            width: 48,
                            height: 48,
                            alignment: Alignment.topCenter,
                            child: IconButton(
                              tooltip: f.name,
                              icon: const Icon(
                                Icons.location_on,
                                color: green,
                                size: 32,
                              ),
                              onPressed: () => preview(f),
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: ColoredBox(
                        color: Colors.white,
                        child: GestureDetector(
                          onTap: () => launchUrl(
                            Uri.parse(
                              'https://www.openstreetmap.org/copyright',
                            ),
                          ),
                          child: const Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(fontSize: 12, color: ink),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              Positioned(
                top: 12,
                right: 12,
                child: FloatingActionButton.small(
                  heroTag: 'gps',
                  tooltip: 'Use my location',
                  backgroundColor: Colors.white,
                  foregroundColor: green,
                  onPressed: locating ? null : () => locate(s),
                  child: locating
                      ? const CircularProgressIndicator()
                      : const Icon(Icons.my_location),
                ),
              ),
              if (followLocation && list.isNotEmpty)
                Positioned(
                  top: 12,
                  left: 12,
                  child: FilledButton.tonal(
                    onPressed: () => setState(() => followLocation = false),
                    child: const Text('Show pickups'),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  'Pickup locations',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              if (list.isEmpty)
                emptyState(
                  Icons.place_outlined,
                  'No available pickups',
                  'Try changing your filters on Home.',
                ),
              for (final f in list)
                ListTile(
                  leading: photo(f, size: 48),
                  title: Text(f.name),
                  subtitle: Text(f.data['address']),
                  trailing: Text(
                    s.lat == null
                        ? 'View'
                        : '${s.distance(f).toStringAsFixed(1)} km',
                  ),
                  onTap: () => open(c, Details(f.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
