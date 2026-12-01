import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/project.dart';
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
import 'views/tools/pipeline_view.dart';
import 'views/tools/shotlist_view.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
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
        page = SupabaseService.currentUser == null
            ? const AuthView()
            : const DashboardView();
    }
    return MaterialPageRoute(settings: s, builder: (_) => page);
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xFF7C5CFF),
    );
    return MaterialApp(
      title: 'Personal Dashboard',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(textTheme: GoogleFonts.interTextTheme(base.textTheme)),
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
