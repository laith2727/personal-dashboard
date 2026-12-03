import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'erinnerung_plan.dart';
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

  static const _timerId = 9999;

  /// Läuft die Zeiterfassung, zeigt Android eine feste Mitteilung mit mitlaufender Uhr; sonst verschwindet sie.
  /// shortcut: nur Android; auf dem iPhone bräuchte es eine native App mit Live-Aktivität.
  static Future<void> timer() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _start();
      final laufend = (await SupabaseService.getZeiten()).where((z) => z.laeuft).firstOrNull;
      if (laufend == null) {
        await _plugin.cancel(id: _timerId);
        return;
      }
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      final was = laufend.beschreibung?.trim() ?? '';
      await _plugin.show(
        id: _timerId,
        title: 'Zeiterfassung läuft',
        body: was.isEmpty ? null : was,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails('timer', 'Zeiterfassung',
              importance: Importance.low,
              priority: Priority.low,
              ongoing: true,
              autoCancel: false,
              onlyAlertOnce: true,
              usesChronometer: true,
              when: laufend.start.millisecondsSinceEpoch,
              visibility: NotificationVisibility.public),
        ),
      );
    } catch (e) {
      debugPrint('Timer-Mitteilung: $e');
    }
  }

  /// Plant alles neu. Fehler bleiben still: ohne Mitteilungen funktioniert die App weiter.
  static Future<void> planen() async {
    try {
      if (!await istAn()) return;
      await _start();
      final liste = planeErinnerungen(
          DateTime.now(),
          await SupabaseService.getCalendarItems(),
          await SupabaseService.getProjects(),
          await SupabaseService.getContentPlan());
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
