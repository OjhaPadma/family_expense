import 'package:envied/envied.dart';

part 'dev_env.g.dart';

@Envied(path: '.dev.env')
final class DevEnv {
  @EnviedField(varName: 'SUPABASE_URL')
  static String supabaseUrl = _DevEnv.supabaseUrl;
  @EnviedField(varName: 'SUPABASE_ANON_KEY')
  static String supabaseAnonKey = _DevEnv.supabaseAnonKey;
  @EnviedField(varName: 'SUPABASE_PROJECT_ID')
  static String supabaseProjectId = _DevEnv.supabaseProjectId;
}
