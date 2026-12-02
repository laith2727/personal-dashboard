import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/project.dart';
import 'config/betrieb.dart';
import 'services/abgleich.dart';
import 'services/recovery.dart';
import 'services/supabase_service.dart';
import 'views/auth_view.dart';
import 'views/legal/legal_views.dart';
import 'views/dashboard.dart';
import 'views/tools/calendar_help_view.dart';
import 'views/tools/calendar_view.dart';
import 'views/tools/customer_view.dart';
import 'views/tools/instagram_view.dart';
import 'views/tools/ki_assistant_view.dart';
import 'views/tools/links_view.dart';
import 'views/tools/mail_view.dart';
import 'views/tools/vertraege_view.dart';
import 'views/tools/dokumente_view.dart';
import 'views/tools/content_planer_view.dart';
import 'views/tools/equipment_view.dart';
import 'views/tools/social_analytics_view.dart';
import 'views/tools/finanzen_view.dart';
import 'views/tools/locations_view.dart';
import 'views/tools/profil_view.dart';
import 'views/tools/project_detail_view.dart';
import 'views/tools/zeiten_view.dart';
import 'views/neues_passwort_view.dart';
import 'views/tools/pipeline_view.dart';
import 'views/tools/shotlist_view.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

final navigatorKey = GlobalKey<NavigatorState>();

/// Wahr, solange jemand über den Link aus der E-Mail ein neues Passwort setzen soll.
bool passwortNeuErwartet = false;

Future<void> _verbindeSupabase() async {
  // Der Link aus der E-Mail trägt die Sitzung im Adress-Fragment (type=recovery); vor dem Start merken.
  passwortNeuErwartet = Uri.base.fragment.contains('type=recovery');
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    // Implizit: der Link funktioniert auch, wenn er in einem anderen Browser geöffnet wird.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  final sitzung = Supabase.instance.client.auth.currentSession;
  if (sitzung != null &&
      istRecoverySitzung(sitzung.accessToken,
          Supabase.instance.client.auth.currentUser?.recoverySentAt, DateTime.now())) {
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
  await initializeDateFormatting('de_DE');
  if (Betrieb.lokal) {
    unawaited(Abgleich.instance.start());
  } else {
    await _verbindeSupabase();
  }
  runApp(const PersonalDashboardApp());
}

class PersonalDashboardApp extends StatelessWidget {
  const PersonalDashboardApp({super.key});

  Widget _guard(Widget Function() build) =>
      SupabaseService.currentUser == null ? const AuthView() : build();

  Route<dynamic> _route(RouteSettings s) {
    final path = Uri.tryParse(s.name ?? '/')?.path ?? '/';
    final Widget page;
    switch (path) {
      case '/passwort-neu':
        page = NeuesPasswortView(onFertig: () => passwortNeuErwartet = false);
      case '/dashboard':
        page = _guard(() => const DashboardView());
      case '/customers':
        page = _guard(() => const CustomerView());
      case '/pipeline':
        page = _guard(() => const PipelineView());
      case '/shotlist':
        final p = s.arguments;
        page = p is Project
            ? _guard(() => ShotlistView(project: p))
            : _guard(() => const PipelineView());
      case '/calendar':
        page = _guard(() => const CalendarView());
      case '/impressum':
        page = const ImpressumView();
      case '/datenschutz':
        page = const DatenschutzView();
      case '/agb':
        page = const AgbView();
      case '/calendar-help':
        page = const CalendarHelpView();
      case '/instagram':
        page = _guard(() => const InstagramView());
      case '/ki':
        page = _guard(() => const KiAssistantView());
      case '/links':
        page = _guard(() => const LinksView());
      case '/social':
        page = _guard(() => const SocialAnalyticsView());
      case '/content':
        page = _guard(() => const ContentPlanerView());
      case '/equipment':
        page = _guard(() => const EquipmentView());
      case '/zeiten':
        page = _guard(() => const ZeitenView());
      case '/locations':
        page = _guard(() => const LocationsView());
      case '/finanzen':
        page = _guard(() => const FinanzenView());
      case '/dokumente':
        page = _guard(() => const DokumenteView());
      case '/mail':
        page = _guard(() => const MailView());
      case '/vertraege':
        page = _guard(() => const VertraegeView());
      case '/profil':
        page = _guard(() => const ProfilView());
      case '/project':
        final pr = s.arguments;
        page = pr is Project
            ? _guard(() => ProjectDetailView(project: pr))
            : _guard(() => const PipelineView());
      default:
        page = passwortNeuErwartet && SupabaseService.currentUser != null
            ? NeuesPasswortView(onFertig: () => passwortNeuErwartet = false)
            : SupabaseService.currentUser == null
                ? const AuthView()
                : const DashboardView();
    }
    return MaterialPageRoute(settings: s, builder: (_) => page);
  }

  @override
  Widget build(BuildContext context) {
    const hairline = Color(0x14EDEDED);
    const scheme = ColorScheme.dark(
      primary: Color(0xFFE8A33D),
      onPrimary: Color(0xFF1A1305),
      primaryContainer: Color(0xFF2E2414),
      onPrimaryContainer: Color(0xFFF3D9A8),
      secondary: Color(0xFFB8B2A6),
      onSecondary: Color(0xFF141415),
      secondaryContainer: Color(0xFF2A2A2C),
      onSecondaryContainer: Color(0xFFEDEDED),
      tertiary: Color(0xFF7FB7A4),
      onTertiary: Color(0xFF0F1A16),
      error: Color(0xFFE5484D),
      surface: Color(0xFF141415),
      onSurface: Color(0xFFEDEDED),
      onSurfaceVariant: Color(0xFFA1A1A6),
      outline: Color(0xFF85858B),
      outlineVariant: hairline,
      surfaceContainerLowest: Color(0xFF0F0F10),
      surfaceContainerLow: Color(0xFF19191B),
      surfaceContainer: Color(0xFF19191B),
      surfaceContainerHigh: Color(0xFF232325),
      surfaceContainerHighest: Color(0xFF232325),
    );
    final control =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerTheme: const DividerThemeData(color: hairline, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Color(0xFFEDEDED)),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: hairline),
        ),
      ),
      filledButtonTheme:
          FilledButtonThemeData(style: FilledButton.styleFrom(shape: control)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: control, side: const BorderSide(color: Color(0x1FEDEDED))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0x1FEDEDED)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating, shape: control),
    );
    return MaterialApp(
      title: 'Personal Dashboard',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
          textTheme: GoogleFonts.instrumentSansTextTheme(base.textTheme)),
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: '/',
      onGenerateRoute: _route,
    );
  }
}
