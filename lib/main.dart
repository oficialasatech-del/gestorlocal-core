import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'src/app.dart';

void main() async {
  // Garantir a inicialização dos bindings do Flutter
  WidgetsFlutterBinding.ensureInitialized();

  String? supabaseUrl;
  String? supabaseAnonKey;

  // Carregar variáveis de ambiente do arquivo .env
  try {
    await dotenv.load(fileName: '.env');
    debugPrint('✅ Arquivo .env carregado com sucesso!');
  } catch (e) {
    debugPrint('⚠️ Arquivo .env não encontrado (esperado em teste mobile): $e');
  }

  // Tentar obter as credenciais - com múltiplas fallbacks
  try {
    supabaseUrl = dotenv.env['SUPABASE_URL'];
    supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];
    if (supabaseUrl != null && supabaseAnonKey != null) {
      debugPrint('✅ Credenciais carregadas do arquivo .env');
    }
  } catch (e) {
    debugPrint('⚠️ Erro ao ler variáveis de ambiente: $e');
  }

  // Fallback para valores padrão de testes se não carregar do .env
  supabaseUrl ??= 'https://tormhalnwuzvlxyripye.supabase.co';
  supabaseAnonKey ??= 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRvcm1oYWxud3V6dmx4eXJpcHllIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkzNzAzMzksImV4cCI6MjA5NDk0NjMzOX0.q-5XFyVUcZ_kkutw_c62-7rdUc9e9M4Iykz25SidZok';
  
  debugPrint('ℹ️ Usando Supabase: ${supabaseUrl.replaceAll(RegExp(r'https://'), '').split('.')[0]}...');

  try {
    // Inicialização do Supabase com as credenciais.
    // authFlowType: implicit → o link de reset volta com #access_token no
    // fragmento e o SDK cria a sessão direto do token (sem depender do
    // code_verifier do PKCE, que costuma se perder no fluxo de deep link de
    // recuperação de senha). Dispara o evento passwordRecovery que o AuthGate
    // escuta para abrir a tela de nova senha.
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    debugPrint('✅ Supabase inicializado com sucesso!');
  } catch (e) {
    debugPrint('❌ Erro ao inicializar o Supabase: $e');
  }

  runApp(
    // O ProviderScope gerencia o ciclo de vida dos provedores do Riverpod
    const ProviderScope(
      child: App(),
    ),
  );
}
