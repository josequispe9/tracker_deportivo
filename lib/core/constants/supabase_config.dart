import 'package:tracker_deportivo/core/constants/secrets.dart';

class SupabaseConfig {
  static const String url = Secrets.supabaseUrl;
  static const String anonKey = Secrets.supabaseAnonKey;
}

class MapboxConfig {
  static const String publicToken = Secrets.mapboxPublicToken;
}
