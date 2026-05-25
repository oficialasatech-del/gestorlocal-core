import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Provedor global para acessar a instância do SupabaseClient.
/// Permite injetar o Supabase nas classes de repositório de forma testável e desacoplada.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});
