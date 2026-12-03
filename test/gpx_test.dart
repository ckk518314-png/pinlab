import 'package:flutter_test/flutter_test.dart';
import 'package:pinlab/services/gpx.dart';

void main() {
  test('parseGpx extracts trkpt points', () {
    const xml = '<gpx><trk><trkseg>'
        '<trkpt lat="31.2304" lon="121.4737" />'
        '<trkpt lat="31.2305" lon="121.4738" />'
        '</trkseg></trk></gpx>';
    final pts = parseGpx(xml);
    expect(pts.length, 2);
    expect(pts[0].lat, 31.2304);
    expect(pts[1].lon, 121.4738);
  });

  test('parseCoordinatesText accepts lat,lon lines and skips bad lines', () {
    const text = '31.2304,121.4737\nbad line\n39.9042, 116.4074\n';
    final pts = parseCoordinatesText(text);
    expect(pts.length, 2);
    expect(pts[1].lat, 39.9042);
  });
}
