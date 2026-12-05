import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../config/betrieb.dart';
import 'erinnerung_plan.dart';
import 'konto_sitzung.dart';
import 'timer_aktionen.dart';
import 'supabase_service.dart';
import 'zugang.dart';

/// Mitteilungen des Geräts (Mac, Windows, Android). Die Einstellung gilt je Gerät.
class Erinnerungen {
  Erinnerungen._();

  static bool get moeglich =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.android);

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _bereit = false;

  static Future<void> _start() async {
    if (_bereit) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        macOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false),
        windows: WindowsInitializationSettings(
            appName: 'Personal Dashboard',
            appUserModelId: 'io.github.laith2727.personaldashboard',
            guid: '7b1f4c1e-3a52-4f0e-9c6d-2a8e5b9d4f13'),
      ),
    );
    _bereit = true;
  }

  static Future<bool> istAn() async =>
      moeglich && (await Zugang.laden()).erinnerungen;

  /// Schaltet um; beim Einschalten fragt das Gerät nach der Erlaubnis. Gibt den neuen Stand zurück.
  static Future<bool> setze(bool an) async {
    if (!moeglich) return false;
    await _start();
    if (an) {
      final erlaubt = await _plugin
              .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, sound: true) ??
          await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          true;
      if (!erlaubt) return false;
    }
    await Zugang.speichern(
        (await Zugang.laden()).mit({'erinnerungen': an ? '1' : ''}));
    if (an) {
      await planen();
    } else {
      await _plugin.cancelAll();
      await timer();
    }
    return an;
  }

  static const _uhr = MethodChannel('pd/timer');
  static bool _hoert = false;

  /// Zählt hoch, wenn ein Knopf in der Mitteilung die Zeiten geändert hat.
  static final zeitenGeaendert = ValueNotifier<int>(0);

  /// Läuft oder pausiert die Zeiterfassung, zeigt Android eine Mitteilung mit großer Uhr und den Knöpfen
  /// „Pause“ oder „Fortsetzen“ und „Stopp“; sonst verschwindet sie.
  /// shortcut: nur Android; auf dem iPhone bräuchte es eine native App mit Live-Aktivität.
  static Future<void> timer() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return Future.value();
    // nacheinander: ein älterer Lauf darf die Mitteilung nicht mit altem Stand wieder zeigen
    return _kette = _kette.then((_) => _timer());
  }

  static Future<void> _kette = Future.value();

  /// Wird nach einem „Stopp“ aus der Mitteilung gerufen.
  static void Function()? nachStopp;

  static Future<void> _timer() async {
    try {
      if (!_hoert) {
        _hoert = true;
        _uhr.setMethodCallHandler((_) => timer());
      }
      await KontoSitzung.bereit;
      if (Betrieb.konto && KontoSitzung.nutzer == null) return;
      final getan = await wendeTimerAktionenAn(await _uhr.invokeListMethod<String>('aktionen') ?? const []);
      if (getan.isNotEmpty) {
        zeitenGeaendert.value++;
        await _uhr.invokeMethod('erledigt', getan);
        if (getan.any((e) => e.startsWith('stopp|'))) nachStopp?.call();
      }
      final z = await aktuelleUhr();
      if (z == null) {
        await _uhr.invokeMethod('weg');
        return;
      }
      await _start();
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _uhr.invokeMethod('zeige', {
        'id': z.id,
        'titel': z.beschreibung?.trim() ?? '',
        'start': z.start.millisecondsSinceEpoch,
        'dauer': z.laeuft ? 0 : z.dauer.inMilliseconds,
        'pause': !z.laeuft,
      });
    } catch (e) {
      debugPrint('Timer-Mitteilung: $e');
    }
  }

  /// Plant alles neu. Fehler bleiben still: ohne Mitteilungen funktioniert die App weiter.
  static Future<void> planen() async {
    try {
      if (!await istAn()) return;
      await _start();
      // eingeschaltet auch durch den Abgleich: dieses Gerät fragt einmal nach der Erlaubnis
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
      final liste = planeErinnerungen(
          DateTime.now(),
          await SupabaseService.getCalendarItems(),
          await SupabaseService.getProjects());
      await _plugin.cancelAll();
      await timer(); // cancelAll nimmt auch die laufende Uhr weg
      for (var i = 0; i < liste.length; i++) {
        await _plugin.zonedSchedule(
          id: i,
          title: liste[i].titel,
          body: liste[i].text,
          scheduledDate: tz.TZDateTime.from(liste[i].wann.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('erinnerungen', 'Erinnerungen'),
            macOS: DarwinNotificationDetails(),
            windows: WindowsNotificationDetails(),
          ),
        );
      }
    } catch (e) {
      debugPrint('Erinnerungen: $e');
    }
  }
}
