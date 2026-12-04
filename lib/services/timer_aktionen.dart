import '../models/zeit.dart';
import 'supabase_service.dart';

/// Trägt die in der Mitteilung gedrückten Knöpfe ein. Ein Eintrag ist `was|zeitId|millisekunden`.
/// Gibt die erledigten Einträge zurück; unbekannte Zeiten bleiben liegen (anderes Konto auf diesem Gerät).
Future<List<String>> wendeTimerAktionenAn(List<String> eintraege) async {
  final getan = <String>[];
  for (final e in eintraege) {
    final teile = e.split('|');
    final ms = teile.length == 3 ? int.tryParse(teile[2]) : null;
    if (ms == null) {
      getan.add(e); // unlesbar: verwerfen
      continue;
    }
    final z = (await SupabaseService.getZeiten()).where((z) => z.id == teile[1]).firstOrNull;
    if (z == null) continue;
    final wann = DateTime.fromMillisecondsSinceEpoch(ms);
    final pausiert = !z.laeuft && (await SupabaseService.pausierteZeiten()).contains(z.id);
    if (teile[0] == 'pause' && z.laeuft) {
      await SupabaseService.pauseZeit(z.id, jetzt: wann);
    } else if (teile[0] == 'weiter' && pausiert) {
      await SupabaseService.fortsetzenZeit(z, jetzt: wann);
    } else if (teile[0] == 'stopp') {
      if (z.laeuft) await SupabaseService.stopZeit(z.id, jetzt: wann);
      await SupabaseService.pauseAufheben(z.id);
    }
    getan.add(e);
  }
  return getan;
}

/// Die Zeit, die gerade läuft, sonst die angehaltene.
Future<Zeit?> aktuelleUhr() async {
  final alle = await SupabaseService.getZeiten();
  final laufend = alle.where((z) => z.laeuft).firstOrNull;
  if (laufend != null) return laufend;
  final pausen = await SupabaseService.pausierteZeiten();
  return alle.where((z) => pausen.contains(z.id) && (z.abgerechnet ?? '').isEmpty).firstOrNull;
}
