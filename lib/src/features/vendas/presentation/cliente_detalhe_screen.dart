import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../domain/venda.dart';
import 'vendas_controller.dart';
import 'registrar_venda_screen.dart';
import '../../pagamentos/presentation/recuperar_pagamento_dialog.dart';
import '../../../core/utils/whatsapp_utils.dart';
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
    List<VendaModel> vendasAbertas,
  ) {
    showDialog(
      context: context,
      builder: (context) => RecuperarPagamentoDialog(
        clienteId: widget.clienteId,
        clienteNome: _nome,
        clienteTelefone: _telefone,
        saldoTotal: saldoTotal,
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

  /// Mostra as contas que foram quitadas ou abatidas parcialmente com o valor pago
  void _exibirDialogSucessoCascata(Map<String, dynamic> resultado) {
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy HH:mm');
    final valorPago = (resultado['valor_pago'] as num).toDouble();
    final saldoTroco = (resultado['saldo_troco_credito'] as num).toDouble();
    final dataProcessamento = resultado['data_processamento'] != null
        ? DateTime.parse(resultado['data_processamento'] as String)
        : DateTime.now();
    final amortizacoesRaw = resultado['amortizacoes'] as List? ?? [];
    
    final List<Map<String, dynamic>> amortizacoes = amortizacoesRaw.map((a) {
      return {
        'venda_id': a['venda_id'],
        'descricao_venda': 'Compra Abatida',
        'valor_amortizado': (a['valor_amortizado'] as num).toDouble(),
        'data_processamento': a['data_processamento'] != null
            ? DateTime.parse(a['data_processamento'] as String)
            : dataProcessamento,
      };
    }).toList();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFF334155)),
          ),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Amortizado com Sucesso!',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 18),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Valor Pago',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  formatadorMoeda.format(valorPago),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF10B981),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                if (saldoTroco > 0) ...[
                  Text(
                    'Crédito Restante (troco)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    formatadorMoeda.format(saldoTroco),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Contas Abatidas (${amortizacoes.length})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...amortizacoes.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final amort = entry.value;
                  final dataProc = amort['data_processamento'] as DateTime?;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Compra #$idx',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  if (dataProc != null)
                                    Text(
                                      'Processado em ${formatadorData.format(dataProc)}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: const Color(0xFF94A3B8),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              formatadorMoeda.format(amort['valor_amortizado']),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: const Color(0xFF10B981),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        if (entry.key < amortizacoes.length - 1)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Divider(color: Color(0xFF334155), height: 1),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                minimumSize: const Size(110, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.message_rounded, size: 18),
              label: const Text('Enviar WhatsApp'),
              onPressed: () async {
                final mensagem = WhatsAppUtils.formatarMensagemPagamento(
                  comercianteNome: 'Você',
                  clienteNome: _nome,
                  valorPago: valorPago,
                  saldoRestante: saldoTroco,
                  amortizacoes: amortizacoes,
                );

                final url = WhatsAppUtils.gerarUrlWhatsApp(
                  telefone: _telefone,
                  mensagem: mensagem,
                );

                final uri = Uri.parse(url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy');
    
    final estadoVendas = ref.watch(vendasDoClienteProvider(widget.clienteId));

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
                                  ? () => _exibirDialogReceberPagamento(saldoTotal, vendas)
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
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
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
                                if (venda.saldoDevedor < venda.valorTotal && venda.saldoDevedor > 0)
                                  Text(
                                    'de ${formatadorMoeda.format(venda.valorTotal)}',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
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
