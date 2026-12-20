import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable clean path URLs on Flutter Web (no-op on Android).
  usePathUrlStrategy();

  // Safely initialize Supabase only when real environment values are supplied.
  await SupabaseService.initialize();

  runApp(const ProviderScope(child: ShilpHubApp()));
}
