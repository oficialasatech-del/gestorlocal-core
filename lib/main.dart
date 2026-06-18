import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'src/app.dart';

// Injetado via --dart-define=SUPABASE_URL=... no build de produção/CI.
// Fica vazio em dev (lido do .env abaixo).
const _kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? supabaseUrl;
  String? supabaseAnonKey;

  // Prioridade 1: --dart-define (builds de produção/CI)
  if (_kSupabaseUrl.isNotEmpty && _kSupabaseAnonKey.isNotEmpty) {
    supabaseUrl = _kSupabaseUrl;
    supabaseAnonKey = _kSupabaseAnonKey;
    debugPrint('✅ Credenciais carregadas via --dart-define');
  } else {
    // Prioridade 2: .env (desenvolvimento local, ignorado pelo git)
    try {
      await dotenv.load(fileName: '.env');
      supabaseUrl = dotenv.env['SUPABASE_URL'];
      supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];
      if (supabaseUrl != null && supabaseAnonKey != null) {
        debugPrint('✅ Credenciais carregadas do .env');
      }
    } catch (e) {
      debugPrint('⚠️ Arquivo .env não encontrado: $e');
    }
  }

  if (supabaseUrl == null || supabaseAnonKey == null) {
    throw Exception(
      'Credenciais do Supabase não configuradas. '
      'Em produção use --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... '
      'Em dev crie um arquivo .env na raiz com SUPABASE_URL e SUPABASE_ANON_KEY.',
    );
  }

  // authFlowType: implicit → o link de reset volta com #access_token no
  // fragmento e o SDK cria a sessão direto do token (sem depender do
  // code_verifier do PKCE, que costuma se perder no fluxo de deep link).
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );

  runApp(
    const ProviderScope(
      child: App(),
    ),
  );
}
