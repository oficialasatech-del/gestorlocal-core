import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/cliente_repository.dart';
import '../domain/cliente.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Controlador que gerencia o estado da lista de clientes no aplicativo.
/// 
/// O estado é um [AsyncValue] contendo a lista de mapas gerados pelo join de vendas do Supabase.
/// Cada mapa contém a estrutura:
/// {
///   'id': '...',
///   'nome': '...',
///   'telefone': '...',
///   'user_id': '...',
///   'vendas': [{'saldo_devedor': 100.0}, ...]
/// }
class ClientesController extends StateNotifier<AsyncValue<List<Map<String, dynamic>>>> {
  final ClienteRepository _repository;

  ClientesController(this._repository) : super(const AsyncValue.loading()) {
    carregarClientes();
  }

  /// Busca os clientes e seus respectivos saldos devedores no Supabase.
  Future<void> carregarClientes() async {
    state = const AsyncValue.loading();
    try {
      final clientes = await _repository.listarClientesComSaldo();
      state = AsyncValue.data(clientes);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  /// Cadastra um novo cliente e recarrega a lista de clientes para atualizar o painel.
  Future<bool> cadastrarNovoCliente({
    required String userId,
    required String nome,
    required String telefone,
    String? telefoneAlternativo,
    String? email,
    String? endereco,
    required WidgetRef? ref,
  }) async {
    try {
      final novoCliente = Cliente(
        id: '', // Gerado automaticamente pelo banco
        userId: userId,
        nome: nome,
        telefone: telefone,
        telefoneAlternativo: telefoneAlternativo,
        email: email,
        endereco: endereco,
        createdAt: DateTime.now(),
      );
      
      await _repository.cadastrarCliente(novoCliente);
      // Forçar recarregamento da lista de clientes após o cadastro
      await carregarClientes();
      // Recarregar estatísticas do dashboard se ref foi fornecido
      if (ref != null) {
        ref.read(totalClientesProvider.notifier).recarregar();
      }
      return true;
    } catch (e) {
      // Log detalhado para depuração
      print('Erro ao cadastrar cliente: $e');
      return false;
    }
  }

  /// Atualiza um cliente existente.
  Future<bool> atualizarCliente({
    required String clienteId,
    required String nome,
    required String telefone,
    String? telefoneAlternativo,
    String? email,
    String? endereco,
  }) async {
    try {
      print('[ClientesController] Atualizando cliente $clienteId');
      
      // Buscar cliente atual
      final clientesData = state.maybeWhen(
        data: (lista) => lista,
        orElse: () => [],
      );
      
      // Encontrar cliente na lista atual
      final clienteAtual = clientesData.firstWhere(
        (c) => c['id'] == clienteId,
        orElse: () => <String, dynamic>{},
      );

      if (clienteAtual.isEmpty) {
        throw Exception('Cliente não encontrado');
      }

      final clienteAtualizado = Cliente(
        id: clienteId,
        userId: clienteAtual['user_id'] as String,
        nome: nome,
        telefone: telefone,
        telefoneAlternativo: clienteAtual['telefone_secundario'] as String? ?? telefoneAlternativo,
        email: clienteAtual['email'] as String? ?? email,
        endereco: clienteAtual['endereco'] as String? ?? endereco,
        status: clienteAtual['status'] ?? 'ativo',
        createdAt: _parseDateTime(clienteAtual['created_at']),
      );

      await _repository.atualizarCliente(clienteAtualizado);
      await carregarClientes();
      return true;
    } catch (e) {
      print('Erro ao atualizar cliente: $e');
      return false;
    }
  }

  DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.parse(value);
    }
    throw FormatException('Formato de data inválido: $value');
  }

  /// Arquiva um cliente (soft delete).
  Future<bool> arquivarCliente(String clienteId) async {
    try {
      print('[ClientesController] Arquivando cliente $clienteId');
      await _repository.arquivarCliente(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      print('Erro ao arquivar cliente: $e');
      return false;
    }
  }

  /// Deleta um cliente permanentemente.
  Future<bool> deletarClientePermanentemente(String clienteId) async {
    try {
      print('[ClientesController] Deletando cliente $clienteId permanentemente');
      await _repository.deletarClientePermanentemente(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      print('Erro ao deletar cliente: $e');
      return false;
    }
  }

  /// Recupera um cliente que foi arquivado.
  Future<bool> recuperarClienteArquivado(String clienteId) async {
    try {
      print('[ClientesController] Recuperando cliente arquivado $clienteId');
      await _repository.recuperarClienteArquivado(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      print('Erro ao recuperar cliente: $e');
      return false;
    }
  }
}

/// Provedor do ClientesController expondo o estado de listagem de clientes.
final clientesControllerProvider =
    StateNotifierProvider<ClientesController, AsyncValue<List<Map<String, dynamic>>>>((ref) {
  final repository = ref.watch(clienteRepositoryProvider);
  return ClientesController(repository);
});
