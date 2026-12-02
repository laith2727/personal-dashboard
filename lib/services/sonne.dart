import 'dart:math';

/// Sonnenzeiten, berechnet nach dem Verfahren der NOAA. Ohne Netz, Genauigkeit etwa eine bis zwei Minuten.
/// Gelände, Gebäude und Wetter sind nicht berücksichtigt.
double sonnenhoehe(DateTime zeit, double breite, double laenge) {
  final u = zeit.toUtc();
  final t = (u.millisecondsSinceEpoch / 86400000 + 2440587.5 - 2451545) / 36525;
  double rad(double g) => g * pi / 180;
  final l0 = rad((280.46646 + t * (36000.76983 + t * 0.0003032)) % 360);
  final m = rad(357.52911 + t * (35999.05029 - 0.0001537 * t));
  final e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
  final c = sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
      sin(2 * m) * (0.019993 - 0.000101 * t) +
      sin(3 * m) * 0.000289;
  final omega = rad(125.04 - 1934.136 * t);
  final lambda = l0 + rad(c - 0.00569 - 0.00478 * sin(omega));
  final eps = rad(23 +
      (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60 +
      0.00256 * cos(omega));
  final deklination = asin(sin(eps) * sin(lambda));
  final y = pow(tan(eps / 2), 2);
  final zeitgleichung = 4 *
      180 /
      pi *
      (y * sin(2 * l0) -
          2 * e * sin(m) +
          4 * e * y * sin(m) * cos(2 * l0) -
          0.5 * y * y * sin(4 * l0) -
          1.25 * e * e * sin(2 * m));
  final wahreZeit =
      (u.hour * 60 + u.minute + u.second / 60 + zeitgleichung + 4 * laenge) %
          1440;
  final stundenwinkel = rad(wahreZeit / 4 - 180);
  final cosZ = sin(rad(breite)) * sin(deklination) +
      cos(rad(breite)) * cos(deklination) * cos(stundenwinkel);
  return 90 - acos(cosZ.clamp(-1.0, 1.0)) * 180 / pi;
}

class Zeitraum {
  Zeitraum(this.von, this.bis);
  final DateTime von, bis;
}

class Sonnentag {
  Sonnentag(
      this.aufgang, this.untergang, this.goldeneStunden, this.blaueStunden);
  final DateTime? aufgang, untergang;
  final List<Zeitraum> goldeneStunden, blaueStunden;
}

/// Wertet die 24 Stunden ab [mitternacht] aus.
Sonnentag sonnentag(DateTime mitternacht, double breite, double laenge) {
  final zeiten = [
    for (var i = 0; i <= 1440; i++) mitternacht.add(Duration(minutes: i))
  ];
  final h = [for (final z in zeiten) sonnenhoehe(z, breite, laenge)];
  DateTime? kreuzt(bool steigend) {
    for (var i = 1; i < h.length; i++) {
      if (steigend
          ? h[i - 1] < -0.833 && h[i] >= -0.833
          : h[i - 1] >= -0.833 && h[i] < -0.833) return zeiten[i];
    }
    return null;
  }

  List<Zeitraum> zwischen(double unten, double oben) {
    final out = <Zeitraum>[];
    int? start;
    for (var i = 0; i < h.length; i++) {
      final drin = h[i] >= unten && h[i] < oben;
      if (drin) start ??= i;
      if (start != null && (!drin || i == h.length - 1)) {
        out.add(Zeitraum(zeiten[start], zeiten[i]));
        start = null;
      }
    }
    return out;
  }

  return Sonnentag(
      kreuzt(true), kreuzt(false), zwischen(-4, 6), zwischen(-6, -4));
}

/// Zeilen für Anzeige und Drehplan.
List<(String, String)> sonnenzeilen(Sonnentag s) {
  String u(DateTime d) =>
      '${d.toLocal().hour.toString().padLeft(2, '0')}:${d.toLocal().minute.toString().padLeft(2, '0')}';
  String r(List<Zeitraum> l) => l.isEmpty
      ? 'keine'
      : l.map((z) => '${u(z.von)} bis ${u(z.bis)}').join(', ');
  return [
    ('Sonnenaufgang', s.aufgang == null ? 'keiner' : u(s.aufgang!)),
    ('Sonnenuntergang', s.untergang == null ? 'keiner' : u(s.untergang!)),
    ('Goldene Stunde', r(s.goldeneStunden)),
    ('Blaue Stunde', r(s.blaueStunden)),
  ];
}

/// Liest „52,5200, 13,4050“, „52.52, 13.405“ oder einen Karten-Link.
(double, double)? koordinaten(String? text) {
  var t = text ?? '';
  try {
    t = Uri.decodeFull(t); // Links verstecken Kommas als %2C
  } catch (_) {} // normaler Text mit Umlauten ist kein Link
  const zahl = r'(-?\d{1,3}\.\d+)';
  // die genaue Stecknadel steht in Google-Links hinter !3d und !4d
  final m = RegExp('!3d$zahl!4d$zahl').firstMatch(t) ??
      RegExp('(?:@|[?&](?:q|ll|query)=)$zahl,\\s*$zahl').firstMatch(t) ??
      RegExp('^\\s*$zahl\\s*[,; ]\\s*$zahl\\s*\$').firstMatch(t) ??
      RegExp(r'^\s*(-?\d{1,3},\d+)\s*[,; ]\s*(-?\d{1,3},\d+)\s*$')
          .firstMatch(t);
  if (m == null) return null;
  final a = double.parse(m[1]!.replaceAll(',', '.')),
      b = double.parse(m[2]!.replaceAll(',', '.'));
  return a.abs() <= 90 && b.abs() <= 180 ? (a, b) : null;
}
