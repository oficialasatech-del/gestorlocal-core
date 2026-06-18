import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_repository.dart';
import '../../../core/providers/supabase_provider.dart';

/// StateNotifier que gerencia o estado de autenticação da aplicação
/// Expõe métodos para login, signup e logout
class AuthController extends StateNotifier<AsyncValue<User?>> {
  final AuthRepository _repository;

  AuthController(this._repository) : super(const AsyncValue.loading()) {
    _initializeAuth();
  }

  /// Inicializa o estado de autenticação ao criar o controller
  /// Define a sessão atual e ouve mudanças no estado de autenticação em tempo real
  void _initializeAuth() {
    state = AsyncValue.data(_repository.getCurrentUser());

    _repository.onAuthStateChanged().listen((authState) {
      final user = authState.session?.user;
      state = AsyncValue.data(user);
    }, onError: (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    });
  }

  /// Faz login com email e senha
  /// Atualiza o estado com o usuário autenticado ou erro
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = await _repository.login(email: email, password: password);
      state = AsyncValue.data(user);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Cria nova conta (registra comerciante)
  /// Retorna true se bem-sucedido, false caso contrário
  Future<bool> signup({
    required String email,
    required String password,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = await _repository.signup(email: email, password: password);
      state = AsyncValue.data(user);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Envia email de redefinição de senha sem alterar o estado de autenticação.
  Future<bool> enviarEmailRedefinicaoSenha(String email) async {
    try {
      await _repository.resetPassword(email: email);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Altera a senha do usuário atual (funciona tanto em recovery quanto quando logado).
  Future<bool> changePassword({required String newPassword}) async {
    try {
      await _repository.changePassword(newPassword: newPassword);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Faz logout do usuário atual
  Future<void> logout() async {
    try {
      await _repository.logout();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Exclui permanentemente a conta e todos os dados do usuário.
  /// Retorna true se bem-sucedido, false caso contrário.
  Future<bool> deleteAccount() async {
    try {
      await _repository.deleteAccount();
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Verifica se há um usuário autenticado
  bool get isAuthenticated {
    return state.maybeWhen(
      data: (user) => user != null,
      orElse: () => false,
    );
  }

  /// Retorna o usuário atual (ou null se não autenticado)
  User? get currentUser {
    return state.maybeWhen(
      data: (user) => user,
      orElse: () => null,
    );
  }

  /// Retorna o ID do usuário atual (ou null se não autenticado)
  String? get currentUserId {
    return currentUser?.id;
  }
}

/// Provedor do AuthController
/// Gerencia o ciclo de vida e injeção de dependência
final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<User?>>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  final repository = AuthRepository(supabase);
  return AuthController(repository);
});

/// Provedor conveniente para verificar se está autenticado
final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authControllerProvider).maybeWhen(
        data: (user) => user != null,
        orElse: () => false,
      );
});

/// Provedor conveniente para obter o usuário atual
final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authControllerProvider).maybeWhen(
        data: (user) => user,
        orElse: () => null,
      );
});

/// Stream de eventos de autenticação do Supabase (usado para detectar passwordRecovery)
final authStateStreamProvider = StreamProvider<AuthState>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return supabase.auth.onAuthStateChange;
});
