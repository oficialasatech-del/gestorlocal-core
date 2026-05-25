import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/loja.dart';

class LojaRepository {
  final SupabaseClient _supabase;

  LojaRepository(this._supabase);

  Future<Loja?> getLojaDoUsuario(String userId) async {
    try {
      final response = await _supabase
          .from('lojas')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (response == null) return null;
      return Loja.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao buscar dados da loja: $e');
    }
  }

  Future<Loja> salvarLoja(Loja loja) async {
    try {
      final existente = await getLojaDoUsuario(loja.userId);
      if (existente == null) {
        final response = await _supabase
            .from('lojas')
            .insert(loja.toJson())
            .select()
            .single();

        return Loja.fromJson(response);
      }

      final response = await _supabase
          .from('lojas')
          .update(loja.toJson())
          .eq('id', existente.id)
          .select()
          .single();

      return Loja.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao salvar dados da loja: $e');
    }
  }
}

final lojaRepositoryProvider = Provider<LojaRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return LojaRepository(supabase);
});
