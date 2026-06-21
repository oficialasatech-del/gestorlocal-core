import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/cliente_repository.dart';
import '../domain/cliente.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import '../../../core/plano/plano_provider.dart';

class ClientesController extends StateNotifier<AsyncValue<List<Map<String, dynamic>>>> {
  final ClienteRepository _repository;

  int _pagina = 0;
  bool _temMais = true;
  bool _carregandoMais = false;

  bool get temMais => _temMais;
  bool get carregandoMais => _carregandoMais;

  ClientesController(this._repository) : super(const AsyncValue.loading()) {
    carregarClientes();
  }

  Future<void> carregarClientes() async {
    _pagina = 0;
    _temMais = true;
    // Emite loading somente no primeiro carregamento (quando ainda não há dados).
    // Refreshes em background preservam os dados anteriores para evitar que
    // telas dependentes mudem de layout no meio de um frame.
    if (!state.hasValue) {
      state = const AsyncValue.loading();
    }
    try {
      final clientes = await _repository.listarClientesComSaldo(pagina: 0);
      _temMais = clientes.length >= ClienteRepository.tamanhoPagina;
      state = AsyncValue.data(clientes);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<void> carregarMais() async {
    if (!_temMais || _carregandoMais) return;
    final listaAtual = state.valueOrNull;
    if (listaAtual == null) return;

    _carregandoMais = true;
    try {
      _pagina++;
      final mais = await _repository.listarClientesComSaldo(pagina: _pagina);
      _temMais = mais.length >= ClienteRepository.tamanhoPagina;
      state = AsyncValue.data([...listaAtual, ...mais]);
    } catch (_) {
      _pagina--;
    } finally {
      _carregandoMais = false;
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
      // Erro do limite do plano gratuito é propagado para a tela exibir o upgrade.
      if (isLimiteClientesError(e)) rethrow;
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
        telefoneAlternativo: telefoneAlternativo,
        email: email,
        endereco: endereco,
        status: clienteAtual['status'] ?? 'ativo',
        createdAt: _parseDateTime(clienteAtual['created_at']),
      );

      await _repository.atualizarCliente(clienteAtualizado);
      await carregarClientes();
      return true;
    } catch (e) {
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
      await _repository.arquivarCliente(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deletarClientePermanentemente(String clienteId) async {
    try {
      await _repository.deletarClientePermanentemente(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> recuperarClienteArquivado(String clienteId) async {
    try {
      await _repository.recuperarClienteArquivado(clienteId);
      await carregarClientes();
      return true;
    } catch (e) {
      // Reativar conta como cliente ativo: pode esbarrar no limite do plano grátis.
      if (isLimiteClientesError(e)) rethrow;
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

/// Provedor que busca a lista de clientes arquivados (soft-deleted).
final clientesArquivadosProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(clienteRepositoryProvider);
  return repository.listarClientesArquivados();
});
