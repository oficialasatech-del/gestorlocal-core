import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/exceptions/app_exception.dart';

/// Repositório responsável por todas as operações de autenticação
/// Interage diretamente com Supabase Auth
class AuthRepository {
  final SupabaseClient _supabase;

  AuthRepository(this._supabase);

  /// Faz login com email e senha
  /// Retorna o usuário autenticado ou lança AuthenticationException
  Future<User> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      
      final user = response.user;
      if (user == null) {
        throw AuthenticationException('Falha ao fazer login: usuário não retornado');
      }
      
      return user;
    } on AuthenticationException {
      rethrow;
    } catch (e) {
      throw AuthenticationException('Erro ao fazer login: $e');
    }
  }

  /// Cria nova conta (registra novo comerciante)
  /// Retorna o usuário criado ou lança AuthenticationException
  Future<User> signup({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw AuthenticationException('Falha ao registrar: usuário não retornado');
      }

      return user;
    } catch (e) {
      throw AuthenticationException('Erro ao registrar: $e');
    }
  }

  /// Faz logout do usuário atual
  Future<void> logout() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      throw AuthenticationException('Erro ao fazer logout: $e');
    }
  }

  /// Retorna o usuário atualmente autenticado (ou null se não autenticado)
  User? getCurrentUser() {
    return _supabase.auth.currentUser;
  }

  /// Retorna um Stream de mudanças no estado de autenticação
  /// Útil para ouvir login/logout em tempo real
  Stream<AuthState> onAuthStateChanged() {
    return _supabase.auth.onAuthStateChange;
  }

  /// Envia email de reset de senha com redirect para o app via deep link
  Future<void> resetPassword({required String email}) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: 'https://oficialasatech-del.github.io/gestorlocal-reset/',
      );
    } catch (e) {
      throw AuthenticationException('Erro ao enviar email de reset: $e');
    }
  }

  /// Altera a senha do usuário autenticado
  Future<void> changePassword({required String newPassword}) async {
    try {
      await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
    } catch (e) {
      throw AuthenticationException('Erro ao alterar senha: $e');
    }
  }

  /// Apaga permanentemente a conta e todos os dados do usuário autenticado.
  /// A função SQL `delete_account` remove os dados em cascata e exclui o
  /// registro em auth.users. O signOut encerra a sessão local.
  Future<void> deleteAccount() async {
    try {
      await _supabase.rpc('delete_account');
      await _supabase.auth.signOut();
    } catch (e) {
      throw AuthenticationException('Erro ao excluir conta: $e');
    }
  }
}
