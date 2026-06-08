import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../domain/venda.dart';
import 'vendas_controller.dart';
import 'registrar_venda_screen.dart';
import '../../pagamentos/presentation/recuperar_pagamento_dialog.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../clientes/presentation/editar_cliente_screen.dart';

class ClienteDetalheScreen extends ConsumerStatefulWidget {
  final String clienteId;
  final String nome;
  final String telefone;
  final String? telefoneAlternativo;
  final String? email;
  final String? endereco;

  const ClienteDetalheScreen({
    super.key,
    required this.clienteId,
    required this.nome,
    required this.telefone,
    this.telefoneAlternativo,
    this.email,
    this.endereco,
  });

  @override
  ConsumerState<ClienteDetalheScreen> createState() => _ClienteDetalheScreenState();
}

class _ClienteDetalheScreenState extends ConsumerState<ClienteDetalheScreen> {
  late String _nome;
  late String _telefone;
  String? _telefoneAlternativo;
  String? _email;
  String? _endereco;

  @override
  void initState() {
    super.initState();
    _nome = widget.nome;
    _telefone = widget.telefone;
    _telefoneAlternativo = widget.telefoneAlternativo;
    _email = widget.email;
    _endereco = widget.endereco;
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// Abre dialog elegante para registrar pagamento em cascata
  void _exibirDialogReceberPagamento(
    double saldoTotal,
    double saldoCredito,
    List<VendaModel> vendasAbertas,
  ) {
    showDialog(
      context: context,
      builder: (context) => RecuperarPagamentoDialog(
        clienteId: widget.clienteId,
        clienteNome: _nome,
        clienteTelefone: _telefone,
        saldoTotal: saldoTotal,
        saldoCredito: saldoCredito,
        vendasAbertas: vendasAbertas,
      ),
    );
  }

  Future<void> _abrirEnderecoNoMapa() async {
    final endereco = _endereco?.trim();
    if (endereco == null || endereco.isEmpty) return;

    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(endereco)}',
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o Google Maps.')),
        );
      }
    }
  }

  Future<void> _cancelarVenda(Venda venda) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar venda'),
        content: Text(
          'Deseja cancelar "${venda.descricao}"?\nEsta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Voltar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirmar cancelamento'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;

    final sucesso = await ref.read(vendasControllerProvider.notifier).cancelarVenda(
      vendaId: venda.id,
      clienteId: widget.clienteId,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso ? 'Venda cancelada.' : 'Erro ao cancelar venda.'),
          backgroundColor: sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _editarVenda(Venda venda) async {
    final descricaoController = TextEditingController(text: venda.descricao);
    DateTime dataVencimento = venda.dataVencimento;
    final formatadorData = DateFormat('dd/MM/yyyy');

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Editar venda'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: descricaoController,
                decoration: InputDecoration(
                  labelText: 'Descrição',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 16, color: Color(0xFF64748B)),
                  const SizedBox(width: 8),
                  Text(
                    'Vence: ${formatadorData.format(dataVencimento)}',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: dataVencimento,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => dataVencimento = picked);
                      }
                    },
                    child: const Text('Alterar'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Para alterar o valor, cancele e relance a venda.',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    final novaDescricao = descricaoController.text.trim();
    descricaoController.dispose();

    if (confirmado != true || novaDescricao.isEmpty) return;

    final sucesso = await ref.read(vendasControllerProvider.notifier).editarVenda(
      vendaId: venda.id,
      clienteId: widget.clienteId,
      descricao: novaDescricao,
      dataVencimento: dataVencimento,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso ? 'Venda atualizada.' : 'Erro ao editar venda.'),
          backgroundColor: sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _atualizarDadosDoCliente() async {
    await ref.read(clientesControllerProvider.notifier).carregarClientes();
    final clientesState = ref.read(clientesControllerProvider);
    clientesState.when(
      data: (lista) {
        final cliente = lista.firstWhere(
          (c) => c['id'] == widget.clienteId,
          orElse: () => {},
        );
        if (cliente.isNotEmpty) {
          setState(() {
            _nome = cliente['nome'] as String;
            _telefone = cliente['telefone'] as String;
            _telefoneAlternativo = cliente['telefone_secundario'] as String?;
            _email = cliente['email'] as String?;
            _endereco = cliente['endereco'] as String?;
          });
        }
      },
      loading: () {},
      error: (_, __) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy');
    
    final estadoVendas = ref.watch(vendasDoClienteProvider(widget.clienteId));
    final clientesState = ref.watch(clientesControllerProvider);
    final saldoCredito = clientesState.when<double>(
      data: (clientes) {
        final cliente = clientes.firstWhere(
          (c) => c['id'] == widget.clienteId,
          orElse: () => <String, dynamic>{},
        );
        return (cliente['saldo_credito'] as num?)?.toDouble() ?? 0.0;
      },
      loading: () => 0.0,
      error: (_, __) => 0.0,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ficha do Cliente'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            tooltip: 'Editar cliente',
            onPressed: () async {
              final resultado = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (context) => EditarClienteScreen(
                    clienteId: widget.clienteId,
                    nomeInicial: _nome,
                    telefoneInicial: _telefone,
                    telefoneAlternativoInicial: _telefoneAlternativo,
                    emailInicial: _email,
                    enderecoInicial: _endereco,
                  ),
                ),
              );

              if (resultado == true) {
                await _atualizarDadosDoCliente();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Cabeçalho e Ficha de Saldo
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _nome,
                              style: theme.textTheme.headlineMedium?.copyWith(fontSize: 22),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _telefone,
                              style: theme.textTheme.bodyLarge,
                            ),
                            if (_telefoneAlternativo != null && _telefoneAlternativo!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Alternativo: $_telefoneAlternativo',
                                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey[300]),
                              ),
                            ],
                            if (_email != null && _email!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _email!,
                                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey[300]),
                              ),
                            ],
                            if (_endereco != null && _endereco!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: _abrirEnderecoNoMapa,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.location_on_rounded, size: 16, color: Colors.lightBlueAccent),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _endereco!,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: Colors.lightBlueAccent,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (saldoCredito > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF10B981).withOpacity(0.35)),
                                ),
                                child: Text(
                                  'Saldo positivo: ${formatadorMoeda.format(saldoCredito)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: const Color(0xFF34D399),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                          Icons.person_rounded,
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Card de Saldo
                  estadoVendas.when(
                    loading: () => Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF334155)),
                      ),
                      child: const CircularProgressIndicator(),
                    ),
                    error: (_, __) => Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Erro ao carregar saldo',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                    data: (vendas) {
                      final saldoTotal = vendas.fold<double>(
                        0,
                        (soma, v) => soma + v.saldoDevedor,
                      );

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: saldoTotal > 0
                                ? [const Color(0xFFEF4444), const Color(0xFFF43F5E)]
                                : [theme.colorScheme.primary, theme.colorScheme.secondary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SALDO DEVEDOR ATUAL',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white.withOpacity(0.8),
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatadorMoeda.format(saldoTotal),
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              saldoTotal > 0
                                  ? '${vendas.where((v) => v.saldoDevedor > 0).length} conta(s) em aberto'
                                  : 'Cliente em dia',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  // Botões de Ação
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Color(0xFF334155)),
                          ),
                          icon: const Icon(Icons.add_shopping_cart_rounded, color: Color(0xFF10B981)),
                          label: const Text('Lançar Fiado', style: TextStyle(color: Color(0xFFF1F5F9))),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => RegistrarVendaScreen(
                                  clienteId: widget.clienteId,
                                  clienteNome: _nome,
                                  clienteTelefone: _telefone,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: estadoVendas.when(
                          loading: () => ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            onPressed: null,
                            icon: const Icon(Icons.payments_rounded, size: 20),
                            label: const Text('Receber', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          error: (_, __) => ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            onPressed: null,
                            icon: const Icon(Icons.payments_rounded, size: 20),
                            label: const Text('Receber', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          data: (vendas) {
                            final saldoTotal = vendas.fold<double>(
                              0,
                              (soma, v) => soma + v.saldoDevedor,
                            );
                            return ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              onPressed: saldoTotal > 0
                                  ? () => _exibirDialogReceberPagamento(
                                        saldoTotal,
                                        saldoCredito,
                                        vendas,
                                      )
                                  : null,
                              icon: const Icon(Icons.payments_rounded, size: 20),
                              label: const Text('Receber', style: TextStyle(fontWeight: FontWeight.bold)),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Título Contas
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                children: [
                  Icon(Icons.pending_actions_rounded, color: Color(0xFF64748B), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Contas Pendentes / Histórico',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFFF1F5F9)),
                  ),
                ],
              ),
            ),

            // Lista de Vendas
            Expanded(
              child: estadoVendas.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (erro, _) => Center(child: Text('Erro ao carregar vendas: $erro')),
                data: (vendas) {
                  if (vendas.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              color: theme.colorScheme.primary.withOpacity(0.3), size: 64),
                          const SizedBox(height: 12),
                          const Text(
                            'Nenhuma conta em aberto.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    itemCount: vendas.length,
                    itemBuilder: (context, index) {
                      final venda = vendas[index];
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF334155)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    venda.descricao,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: Color(0xFFF1F5F9),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF64748B), size: 12),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Aberta em: ${formatadorData.format(venda.createdAt)}',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today_rounded, color: Color(0xFF64748B), size: 12),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Vence: ${formatadorData.format(venda.dataVencimento)}',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                  if (venda.totalParcelas > 1) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Parcela ${venda.numeroParcela}/${venda.totalParcelas}',
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF6366F1), fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                  if (venda.percentualJuros > 0) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(Icons.percent_rounded, color: Color(0xFFFB923C), size: 12),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Juros: ${venda.percentualJuros.toStringAsFixed(1)}%',
                                          style: const TextStyle(fontSize: 12, color: Color(0xFFFB923C), fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (venda.status != StatusVenda.paga)
                                  PopupMenuButton<String>(
                                    iconSize: 20,
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.more_vert,
                                        size: 20, color: Color(0xFF64748B)),
                                    onSelected: (value) {
                                      if (value == 'editar') _editarVenda(venda);
                                      if (value == 'cancelar') _cancelarVenda(venda);
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'editar',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit_outlined, size: 18),
                                            SizedBox(width: 8),
                                            Text('Editar'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'cancelar',
                                        child: Row(
                                          children: [
                                            Icon(Icons.cancel_outlined,
                                                size: 18, color: Color(0xFFEF4444)),
                                            SizedBox(width: 8),
                                            Text('Cancelar venda',
                                                style: TextStyle(color: Color(0xFFEF4444))),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  const SizedBox(height: 28),
                                Text(
                                  formatadorMoeda.format(venda.saldoDevedor),
                                  style: TextStyle(
                                    color: venda.saldoDevedor > 0
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFF10B981),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                if (venda.saldoDevedor < venda.valorTotal &&
                                    venda.saldoDevedor > 0)
                                  Text(
                                    'de ${formatadorMoeda.format(venda.valorTotal)}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Color(0xFF64748B)),
                                  ),
                                const SizedBox(height: 4),
                                _buildStatusBadge(venda.status),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(StatusVenda status) {
    String texto = '';
    Color cor = Colors.grey;

    switch (status) {
      case StatusVenda.paga:
        texto = 'Paga';
        cor = const Color(0xFF10B981);
        break;
      case StatusVenda.parcial:
        texto = 'Parcial';
        cor = Colors.orange;
        break;
      case StatusVenda.aberta:
        texto = 'Em aberto';
        cor = const Color(0xFFEF4444);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withOpacity(0.3), width: 1),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: cor,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
