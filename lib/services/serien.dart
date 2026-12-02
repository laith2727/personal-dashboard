import 'vorgaben.dart';
import '../models/dokument.dart';
import '../models/extra.dart';
import 'supabase_service.dart';

const intervallLabels = {1: 'monatlich', 3: 'vierteljährlich', 12: 'jährlich'};

/// Nächster Termin einer Serie; der Tag bleibt, bei kurzen Monaten gilt der letzte Tag.
DateTime naechsterTermin(DateTime d, int monate, int wunschtag) {
  final letzter = DateTime(d.year, d.month + monate + 1, 0).day;
  return DateTime(
      d.year, d.month + monate, wunschtag < letzter ? wunschtag : letzter);
}

DateTime serienTermin(Extra s) =>
    DateTime.tryParse(s.text('naechste')) ?? DateTime(9999);

bool serieFaellig(Extra s, DateTime jetzt) => !serienTermin(s).isAfter(jetzt);

class Serien {
  Serien._();

  static Future<void> anlegen(Dokument vorlage, int monate) {
    final start = naechsterTermin(vorlage.datum, monate, vorlage.datum.day);
    return SupabaseService.saveExtra('serie', {
      'vorlage': vorlage.toJson(),
      'monate': monate,
      'tag': vorlage.datum.day,
      'naechste': start.toIso8601String().substring(0, 10),
    });
  }

  /// Legt die fällige Rechnung als Entwurf an und rückt die Serie weiter. Gibt die Nummer zurück.
  static Future<String> erzeugen(Extra s, String prefix) async {
    final v = Map<String, dynamic>.from(s.daten['vorlage'] as Map);
    final termin = serienTermin(s);
    final nr = await SupabaseService.nextDokumentNummer('rechnung', prefix);
    final alt = Dokument.fromJson({...v, 'nummer': nr});
    await SupabaseService.saveDokument(Dokument(
      typ: 'rechnung',
      nummer: nr,
      kundeId: alt.kundeId,
      projektId: alt.projektId,
      datum: DateTime.now(),
      faelligAm: DateTime.now().add(Duration(days: Vorgaben.aktuell.zahlungsziel)),
      positionen: alt.positionen,
      ustSatz: alt.ustSatz,
      notizen: alt.notizen,
    ));
    final monate = s.zahl('monate').toInt();
    await SupabaseService.saveExtra(
        'serie',
        {
          ...s.daten,
          'naechste': naechsterTermin(termin, monate, s.zahl('tag').toInt())
              .toIso8601String()
              .substring(0, 10),
        },
        id: s.id);
    return nr;
  }
}
