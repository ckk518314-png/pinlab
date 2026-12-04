import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'services/local_database.dart';
import 'services/quota_service.dart';
import 'models/saved_location.dart';

void main() => runApp(const PinLabApp());

class PinLabApp extends StatelessWidget {
  const PinLabApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'PinLab',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
        home: const HomeScreen(),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _channel = MethodChannel('pinlab/mock_location');
  final _map = MapController();
  final _latCtrl = TextEditingController(text: '31.2304');
  final _lonCtrl = TextEditingController(text: '121.4737');
  final _quota = QuotaService();
  final _db = LocalDatabase.instance;
  int? _currentHistoryId;
  LatLng _pin = const LatLng(31.2304, 121.4737); // Shanghai, default
  bool _simulating = false;
  final bool _isPro = false; // TODO: wire to StoreKit / Google Play Billing
  int _remaining = 3;
  String _status = 'Ready. For developer/QA testing on your own test device only.';

  @override
  void initState() {
    super.initState();
    _refreshQuota();
    _initDb();
  }

  // Open the on-device SQLite file early so favourites/history are
  // ready when the user taps them. A failure here only disables the
  // saved lists; setting a test location still works.
  Future<void> _initDb() async {
    try {
      await _db.database;
    } catch (e) {
      if (mounted) setState(() => _status = 'Local storage unavailable: $e');
    }
  }

  Future<void> _refreshQuota() async {
    _remaining = await _quota.remainingToday(isPro: _isPro);
    if (mounted) setState(() {});
  }

  Future<void> _setLocation() async {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) {
      setState(() => _status = 'Invalid coordinates. Lat -90..90, Lon -180..180.');
      return;
    }
    if (!await _quota.consume(isPro: _isPro)) {
      setState(() => _status = 'Free limit reached (3/day). Upgrade to Pro for unlimited.');
      return;
    }
    try {
      // Android: real mock-location via the native plugin.
      // iOS: the native side reports that system simulation needs the
      // Developer Mode + pairing workflow (see ios/Runner + docs/ios-pairing.md);
      // it does NOT silently fake anything.
      await _channel.invokeMethod('setMockLocation', {'lat': lat, 'lon': lon});
      try {
        _currentHistoryId = await _db.logHistory(lat, lon);
      } catch (_) {
        _currentHistoryId = null; // History is best-effort; simulation stands.
      }
      setState(() {
        _pin = LatLng(lat, lon);
        _simulating = true;
        _status = 'Simulating $lat, $lon. Stop and restore your real location before navigation, location sharing or emergency use.';
      });
    } on PlatformException catch (e) {
      setState(() => _status = 'Could not start simulation: ${e.message}');
    }
    _refreshQuota();
  }

  Future<void> _restore() async {
    try {
      await _channel.invokeMethod('clearMockLocation');
    } on PlatformException catch (e) {
      setState(() => _status = 'Restore: ${e.message}');
      return;
    }
    final historyId = _currentHistoryId;
    _currentHistoryId = null;
    if (historyId != null) {
      try {
        await _db.endHistoryEntry(historyId);
      } catch (_) {}
    }
    setState(() {
      _simulating = false;
      _status = 'Real location restored. Confirm in Maps before driving / sharing location.';
    });
  }

  Future<void> _saveFavorite() async {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    if (lat == null || lon == null) {
      setState(() => _status = 'Enter valid coordinates first, then save.');
      return;
    }
    final nameCtrl = TextEditingController(
        text: '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save favourite'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Name'),
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await _db.addFavorite(SavedLocation(
        name: name,
        lat: lat,
        lon: lon,
        createdAt: DateTime.now(),
      ));
      setState(() => _status = 'Saved favourite "$name".');
    } catch (e) {
      setState(() => _status = 'Could not save favourite: $e');
    }
  }

  void _jumpTo(double lat, double lon) {
    setState(() {
      _pin = LatLng(lat, lon);
      _latCtrl.text = lat.toStringAsFixed(6);
      _lonCtrl.text = lon.toStringAsFixed(6);
    });
    _map.move(_pin, 13);
  }

  static String _when(DateTime t) =>
      '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _showSaved() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DefaultTabController(
        length: 2,
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: Column(children: [
            const TabBar(tabs: [
              Tab(text: 'Favourites'),
              Tab(text: 'History'),
            ]),
            Expanded(
              child: TabBarView(children: [
                FutureBuilder<List<SavedLocation>>(
                  future: _db.listFavorites(),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data!;
                    if (items.isEmpty) {
                      return const Center(
                          child: Text('No favourites yet. Save the pin above.'));
                    }
                    return ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (ctx, i) {
                        final f = items[i];
                        return ListTile(
                          title: Text(f.name),
                          subtitle: Text(
                              '${f.lat.toStringAsFixed(6)}, ${f.lon.toStringAsFixed(6)} · ${_when(f.createdAt)}'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpTo(f.lat, f.lon);
                          },
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _db.deleteFavorite(f.id!);
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSaved();
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
                FutureBuilder<List<TestHistoryEntry>>(
                  future: _db.listHistory(),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data!;
                    if (items.isEmpty) {
                      return const Center(
                          child: Text('No test sessions yet.'));
                    }
                    return ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (ctx, i) {
                        final h = items[i];
                        return ListTile(
                          title: Text(
                              '${h.lat.toStringAsFixed(6)}, ${h.lon.toStringAsFixed(6)}'),
                          subtitle: Text(
                              '${_when(h.startedAt)}${h.endedAt == null ? ' · still open' : ' – ${_when(h.endedAt!)}'}'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpTo(h.lat, h.lon);
                          },
                        );
                      },
                    );
                  },
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('PinLab — Location Testing'),
          actions: [
            Chip(label: Text(_isPro ? 'Pro' : 'Free: $_remaining left today')),
          ],
        ),
        body: Column(children: [
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: 13,
                onTap: (_, p) => setState(() {
                  _pin = p;
                  _latCtrl.text = p.latitude.toStringAsFixed(6);
                  _lonCtrl.text = p.longitude.toStringAsFixed(6);
                }),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.suncoke.pinlab',
                ),
                MarkerLayer(markers: [
                  Marker(point: _pin, width: 40, height: 40,
                      child: Icon(Icons.location_pin, color: _simulating ? Colors.red : Colors.blue, size: 40)),
                ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                Expanded(child: TextField(controller: _latCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Latitude'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _lonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Longitude'))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton(onPressed: _setLocation, child: const Text('Set test location'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: _simulating ? _restore : null, child: const Text('Restore real location'))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: _saveFavorite, icon: const Icon(Icons.star_outline, size: 18), label: const Text('Save favourite'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: _showSaved, icon: const Icon(Icons.history, size: 18), label: const Text('Saved / History'))),
              ]),
              const SizedBox(height: 8),
              Text(_status, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              const Text('Favourites, routes and test history are stored on-device in SQLite (pinlab.db). Nothing is uploaded. Use only on your own test device, with your own test accounts.',
                  style: TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          ),
        ]),
      );
}
