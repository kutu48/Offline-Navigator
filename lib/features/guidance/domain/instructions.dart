import '../../routing/domain/route_models.dart';

/// Indonesian phrasing built from Valhalla maneuver types.
String instructionText(Maneuver m) {
  final street = m.streetNames.isEmpty ? '' : ' ke ${m.streetNames.first}';
  return switch (m.type) {
    1 || 2 || 3 => 'Mulai perjalanan',
    4 => 'Tiba di tujuan',
    5 => 'Tujuan ada di sebelah kanan',
    6 => 'Tujuan ada di sebelah kiri',
    9 => 'Agak ke kanan$street',
    10 => 'Belok kanan$street',
    11 => 'Belok tajam ke kanan$street',
    12 || 13 => 'Putar balik$street',
    14 => 'Belok tajam ke kiri$street',
    15 => 'Belok kiri$street',
    16 => 'Agak ke kiri$street',
    18 || 20 => 'Ambil jalur keluar di kanan$street',
    19 || 21 => 'Ambil jalur keluar di kiri$street',
    23 => 'Tetap di kanan$street',
    24 => 'Tetap di kiri$street',
    25 || 37 || 38 => 'Bergabung$street',
    26 => m.roundaboutExit == null
        ? 'Masuk bundaran'
        : 'Masuk bundaran, ambil jalan keluar ke-${m.roundaboutExit}',
    27 => 'Keluar bundaran$street',
    28 => 'Naik kapal feri',
    29 => 'Turun dari kapal feri',
    _ => 'Lurus terus$street',
  };
}

String spokenDistance(double meters) {
  if (meters >= 1000) {
    final km = (meters / 100).round() / 10;
    final s = km == km.roundToDouble()
        ? km.round().toString()
        : km.toStringAsFixed(1).replaceAll('.', ',');
    return '$s kilometer';
  }
  final step = meters >= 100 ? 50 : 10;
  return '${(meters / step).round() * step} meter';
}
