import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/project.dart';
import 'config/betrieb.dart';
import 'services/erinnerungen.dart';
import 'services/abgleich.dart';
import 'services/recovery.dart';
import 'services/darstellung.dart';
import 'services/konto_sitzung.dart';
import 'services/kundenlink.dart';
import 'services/supabase_service.dart';
import 'services/zugang.dart';
import 'views/auth_view.dart';
import 'views/legal/legal_views.dart';
import 'views/dashboard.dart';
import 'views/einrichtung/einrichtung_view.dart';
import 'views/hilfe/hilfe_view.dart';
import 'views/shell/app_shell.dart';
import 'views/tools/calendar_help_view.dart';
import 'views/tools/calendar_view.dart';
import 'views/tools/customer_view.dart';
import 'views/tools/ki_assistant_view.dart';
import 'views/tools/links_view.dart';
import 'views/tools/mail_view.dart';
import 'views/tools/vertraege_view.dart';
import 'views/tools/dokumente_view.dart';
import 'views/tools/equipment_view.dart';
import 'views/tools/social_analytics_view.dart';
import 'views/tools/finanzen_view.dart';
import 'views/tools/locations_view.dart';
import 'views/tools/profil_view.dart';
import 'views/tools/project_detail_view.dart';
import 'views/tools/zeiten_view.dart';
import 'views/melden_view.dart';
import 'views/neues_passwort_view.dart';
import 'views/tools/pipeline_view.dart';
import 'views/widgets/app_laden.dart';
import 'views/tools/shotlist_view.dart';
import 'views/tools/shotlists_view.dart';
import 'views/tools/rechnungs_editor_view.dart';
import 'views/widgets/kalkulation_formular.dart';
import 'views/tools/galerien_view.dart';
import 'views/tools/suche_view.dart';
import 'views/tools/woche_view.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

final navigatorKey = GlobalKey<NavigatorState>();

/// Wahr, solange jemand über den Link aus der E-Mail ein neues Passwort setzen soll.
bool passwortNeuErwartet = false;

Future<void> _verbindeSupabase({String url = supabaseUrl, String key = supabaseAnonKey}) async {
  // Der Link aus der E-Mail trägt die Sitzung im Adress-Fragment (type=recovery); vor dem Start merken.
  passwortNeuErwartet = Uri.base.fragment.contains('type=recovery');
  await Supabase.initialize(
    url: url,
    anonKey: key,
    // Implizit: der Link funktioniert auch, wenn er in einem anderen Browser geöffnet wird.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  final sitzung = Supabase.instance.client.auth.currentSession;
  if (sitzung != null &&
      istRecoverySitzung(
          sitzung.accessToken, Supabase.instance.client.auth.currentUser?.recoverySentAt, DateTime.now())) {
    passwortNeuErwartet = true;
  }
  Supabase.instance.client.auth.onAuthStateChange.listen((d) {
    if (d.event == AuthChangeEvent.passwordRecovery) {
      passwortNeuErwartet = true;
      navigatorKey.currentState?.pushNamedAndRemoveUntil('/passwort-neu', (_) => false);
    }
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Schriften liegen in der App (assets/google_fonts), es wird nichts nachgeladen
  GoogleFonts.config.allowRuntimeFetching = false;
  await initializeDateFormatting('de_DE');
  if (Betrieb.konto) {
    await _verbindeSupabase(url: Betrieb.kontoUrl, key: Betrieb.kontoKey);
    if (KontoSitzung.nutzer != null) unawaited(KontoSitzung.oeffnen());
  } else if (Betrieb.lokal) {
    unawaited(Abgleich.instance.start());
  } else {
    await _verbindeSupabase();
    Zugang.konto = () => SupabaseService.currentUser?.id ?? '';
  }
  await Darstellung.laden();
  // beim Zurückkehren Knöpfe der Timer-Mitteilung eintragen
  AppLifecycleListener(onResume: () {
    Erinnerungen.timer();
    Kundenlink.abholen();
  });
  Abgleich.nachAbgleich = () async {
    await Darstellung.ausDaten();
    await ladeNavigation();
  };
  Kundenlink.melde = (text) {
    final c = navigatorKey.currentContext;
    if (c != null) ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 8)));
  };
  Kundenlink.start();
  Erinnerungen.nachStopp = () => navigatorKey.currentState?.pushNamedAndRemoveUntil('/zeiten', (r) => r.isFirst);
  runApp(const PersonalDashboardApp());
}

class PersonalDashboardApp extends StatelessWidget {
  const PersonalDashboardApp({super.key});

  Widget _guard(Widget Function() build, [String? pfad]) {
    if (SupabaseService.currentUser == null || (Betrieb.konto && KontoSitzung.nutzer == null)) return const AuthView();
    final seite = build();
    return EinrichtungsGate(child: pfad != null && imGeruest(pfad) ? AppShell(route: pfad, child: seite) : seite);
  }

  Route<dynamic> _route(RouteSettings s) {
    final path = Uri.tryParse(s.name ?? '/')?.path ?? '/';
    final Widget page;
    switch (path) {
      case '/passwort-neu':
        page = NeuesPasswortView(onFertig: () => passwortNeuErwartet = false);
      case '/suche':
        page = _guard(() => const SucheView(), path);
      case '/woche':
        page = _guard(() => const WocheView(), path);
      case '/galerien':
        page = _guard(() => const GalerienView(), path);
      case '/hilfe':
        page = _guard(() => const HilfeView(), path);
      case '/melden':
        page = _guard(() => const MeldenView(), path);
      case '/mehr':
        page = _guard(() => const MehrView(), path);
      case '/dashboard':
        page = _guard(() => const DashboardView(), path);
      case '/customers':
        page = _guard(() => const CustomerView(), path);
      case '/pipeline':
        page = _guard(() => const PipelineView(), path);
      case '/shotlist':
        final p = s.arguments;
        page = p is Project ? _guard(() => ShotlistView(project: p)) : _guard(() => const PipelineView(), path);
      case '/calendar':
        page = _guard(() => const CalendarView(), path);
      case '/impressum':
        page = const ImpressumView();
      case '/datenschutz':
        page = const DatenschutzView();
      case '/agb':
        page = const AgbView();
      case '/calendar-help':
        page = const CalendarHelpView();
      case '/ki':
        page = _guard(() => const KiAssistantView(), path);
      case '/laden':
        page = const LadenView();
      case '/rechnungsdesign':
        page = _guard(() => const RechnungsEditorView(), path);
      case '/shotlists':
        page = _guard(() => const ShotlistsView(), path);
      case '/rechner':
        page = _guard(() => const KalkulationView(), path);
      case '/links':
        page = _guard(() => const LinksView(), path);
      case '/instagram':
      case '/social':
        page = _guard(() => const SocialAnalyticsView(), path);
      case '/equipment':
        page = _guard(() => const EquipmentView(), path);
      case '/zeiten':
        page = _guard(() => const ZeitenView(), path);
      case '/locations':
        page = _guard(() => const LocationsView(), path);
      case '/finanzen':
        page = _guard(() => const FinanzenView(), path);
      case '/dokumente':
        page = _guard(() => const DokumenteView(), path);
      case '/mail':
        page = _guard(() => const MailView(), path);
      case '/vertraege':
        page = _guard(() => const VertraegeView(), path);
      case '/profil':
        page = _guard(() => const ProfilView(), path);
      case '/project':
        final pr = s.arguments;
        page = pr is Project ? _guard(() => ProjectDetailView(project: pr)) : _guard(() => const PipelineView(), path);
      default:
        page = passwortNeuErwartet && SupabaseService.currentUser != null
            ? NeuesPasswortView(onFertig: () => passwortNeuErwartet = false)
            : LadenEinstieg(child: _guard(() => const DashboardView(), '/dashboard'));
    }
    // Bereichswechsel in der Navigation ohne Seitenanimation
    return imGeruest(path)
        ? PageRouteBuilder(settings: s, pageBuilder: (_, __, ___) => page, transitionDuration: Duration.zero)
        : MaterialPageRoute(settings: s, builder: (_) => page);
  }

  static ThemeData _thema(Brightness hell) {
    final dunkel = hell == Brightness.dark;
    // ein Grau für Text, Linien und Flächen; Bernstein als einziger Akzent (auf Hell dunkler, für Kontrast)
    final text = dunkel ? const Color(0xFFEDEDED) : const Color(0xFF1B1B1D);
    final hairline = text.withAlpha(dunkel ? 0x14 : 0x1A);
    final scheme = dunkel
        ? ColorScheme.dark(
            primary: const Color(0xFFE8A33D),
            onPrimary: const Color(0xFF1A1305),
            primaryContainer: const Color(0xFF2E2414),
            onPrimaryContainer: const Color(0xFFF3D9A8),
            secondary: const Color(0xFFB8B2A6),
            onSecondary: const Color(0xFF141415),
            secondaryContainer: const Color(0xFF2A2A2C),
            onSecondaryContainer: text,
            tertiary: const Color(0xFF7FB7A4),
            onTertiary: const Color(0xFF0F1A16),
            error: const Color(0xFFE5484D),
            surface: const Color(0xFF141415),
            onSurface: text,
            onSurfaceVariant: const Color(0xFFA1A1A6),
            outline: const Color(0xFF85858B),
            outlineVariant: hairline,
            surfaceContainerLowest: const Color(0xFF0F0F10),
            surfaceContainerLow: const Color(0xFF19191B),
            surfaceContainer: const Color(0xFF19191B),
            surfaceContainerHigh: const Color(0xFF232325),
            surfaceContainerHighest: const Color(0xFF232325),
          )
        : ColorScheme.light(
            primary: const Color(0xFFA9680C),
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFF6E3C2),
            onPrimaryContainer: const Color(0xFF3A2603),
            secondary: const Color(0xFF6B665C),
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFE9E8E5),
            onSecondaryContainer: text,
            tertiary: const Color(0xFF2F7A63),
            onTertiary: Colors.white,
            error: const Color(0xFFC62E34),
            surface: const Color(0xFFF7F7F6),
            onSurface: text,
            onSurfaceVariant: const Color(0xFF5E5E64),
            outline: const Color(0xFF85858B),
            outlineVariant: hairline,
            surfaceContainerLowest: const Color(0xFFEFEFED),
            surfaceContainerLow: Colors.white,
            surfaceContainer: Colors.white,
            surfaceContainerHigh: const Color(0xFFEAEAE8),
            surfaceContainerHighest: const Color(0xFFE3E3E1),
          );
    final rand = text.withAlpha(0x1F);
    final control = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerTheme: DividerThemeData(color: hairline, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.instrumentSans(fontSize: 18, fontWeight: FontWeight.w500, color: text),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: hairline)),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: control)),
      outlinedButtonTheme:
          OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: control, side: BorderSide(color: rand))),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: rand)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: control),
    );
    return base.copyWith(textTheme: GoogleFonts.instrumentSansTextTheme(base.textTheme));
  }

  static final _hell = _thema(Brightness.light);
  static final _dunkel = _thema(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: Darstellung.modus,
      builder: (_, modus, __) => MaterialApp(
        title: 'Personal Dashboard',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: _hell,
        darkTheme: _dunkel,
        themeMode: modus,
        locale: const Locale('de', 'DE'),
        supportedLocales: const [Locale('de', 'DE')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: '/',
        onGenerateRoute: _route,
        // Ein Direktlink öffnet genau diese Seite, nicht zusätzlich die Startseite darunter (kein sinnloser Zurück-Pfeil)
        onGenerateInitialRoutes: (name) => [_route(RouteSettings(name: name))],
      ),
    );
  }
}
