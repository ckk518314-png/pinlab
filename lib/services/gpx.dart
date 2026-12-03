/// Minimal GPX parser: extracts <trkpt lat=".." lon=".."> points.
/// No network, no tracking. Plain-text coordinates (one per line,
/// "lat,lon") are also accepted by [parseCoordinatesText].
class GpxPoint {
  final double lat, lon;
  const GpxPoint(this.lat, this.lon);
}

List<GpxPoint> parseGpx(String xml) {
  final re = RegExp(r'<trkpt[^>]*lat="([\-\d.]+)"[^>]*lon="([\-\d.]+)"',
      caseSensitive: false);
  final alt = RegExp(r'<trkpt[^>]*lon="([\-\d.]+)"[^>]*lat="([\-\d.]+)"',
      caseSensitive: false);
  final out = <GpxPoint>[];
  for (final m in re.allMatches(xml)) {
    out.add(GpxPoint(double.parse(m.group(1)!), double.parse(m.group(2)!)));
  }
  if (out.isEmpty) {
    for (final m in alt.allMatches(xml)) {
      out.add(GpxPoint(double.parse(m.group(2)!), double.parse(m.group(1)!)));
    }
  }
  return out;
}

List<GpxPoint> parseCoordinatesText(String text) {
  final out = <GpxPoint>[];
  for (final line in text.split('\n')) {
    final parts = line.trim().split(RegExp(r'[,\s]+'));
    if (parts.length < 2) continue;
    final lat = double.tryParse(parts[0]);
    final lon = double.tryParse(parts[1]);
    if (lat != null && lon != null && lat.abs() <= 90 && lon.abs() <= 180) {
      out.add(GpxPoint(lat, lon));
    }
  }
  return out;
}
