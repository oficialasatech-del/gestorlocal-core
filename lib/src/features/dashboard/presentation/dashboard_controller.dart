import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/dashboard_repository.dart';

/// Controlador que gerencia o estado das estatísticas do dashboard.
class DashboardController extends StateNotifier<AsyncValue<int>> {
  final Future<int> Function() _fetchFunction;

  DashboardController(this._fetchFunction)
      : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    state = const AsyncValue.loading();
    try {
      final resultado = await _fetchFunction();
      state = AsyncValue.data(resultado);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  /// Força o recarregamento dos dados.
  Future<void> recarregar() async {
    await _load();
  }
}

/// Provedor para total de clientes.
final totalClientesProvider =
    StateNotifierProvider<DashboardController, AsyncValue<int>>((ref) {
  final repository = ref.watch(dashboardRepositoryProvider);
  return DashboardController(repository.totalClientes);
});

/// Provedor para total de vendas vencidas.
final totalVendasVencidasProvider =
    StateNotifierProvider<DashboardController, AsyncValue<int>>((ref) {
  final repository = ref.watch(dashboardRepositoryProvider);
  return DashboardController(repository.totalVendasVencidas);
});
