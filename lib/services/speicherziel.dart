/// Eine Cloud, in die die App eine Galerie hochladen und für die sie einen Link anlegen kann.
abstract interface class Speicherziel {
  /// Legt den Ordner einer Galerie an und gibt seine Kennung zurück.
  Future<String> galerieOrdner(String titel, DateTime jetzt);

  Future<void> lade(
      String ordner, String datei, Stream<List<int>> inhalt, int laenge);

  /// Öffentlicher Nur-Lese-Link. Gibt (Link, Kennung der Freigabe) zurück.
  Future<(String, String)> teile(String ordner,
      {String passwort = '', DateTime? ablauf});

  /// Zieht den Link zurück. Die Dateien bleiben in der Cloud.
  Future<void> sperre(String freigabe);
}
