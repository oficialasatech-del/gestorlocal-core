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
import '../../emprestimos/domain/emprestimo.dart';
import '../../emprestimos/presentation/emprestimos_controller.dart';
import '../../emprestimos/presentation/registrar_emprestimo_screen.dart';
import '../../emprestimos/presentation/receber_emprestimo_dialog.dart';
import '../../movimentacoes/data/movimentacao_repository.dart';
import '../../movimentacoes/presentation/movimentacoes_sheet.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../relatorios/domain/extrato_cliente_data.dart';
import '../../relatorios/presentation/extrato_pdf_service.dart';
import '../../../core/plano/plano_provider.dart';
import '../../../core/plano/upgrade_dialog.dart';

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
  bool _gerandoExtrato = false;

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

  /// Gera e compartilha o extrato do cliente em PDF (recurso premium).
  Future<void> _gerarExtrato({
    required List<Venda> fiados,
    required List<Emprestimo> emprestimosAbertos,
    required double saldoCredito,
  }) async {
    if (!ref.read(isPremiumProvider)) {
      await mostrarUpgradeDialog(
        context,
        titulo: 'Extrato em PDF é Premium',
        descricao:
            'Gere o extrato do cliente (dívidas em aberto e histórico de pagamentos) '
            'em PDF para enviar pelo WhatsApp. Disponível no plano Premium.',
      );
      return;
    }

    setState(() => _gerandoExtrato = true);
    try {
      final nomeLoja = ref.read(lojaProfileProvider).maybeWhen(
            data: (loja) => loja?.nome ?? 'Caderninho Digital',
            orElse: () => 'Caderninho Digital',
          );
      final recebimentos = await ref
          .read(movimentacaoRepositoryProvider)
          .historicoRecebimentosDoCliente(widget.clienteId);

      final extrato = ExtratoClienteData(
        nomeLoja: nomeLoja,
        clienteNome: _nome,
        clienteTelefone: _telefone,
        saldoCredito: saldoCredito,
        fiados: fiados.where((v) => v.saldoDevedor > 0).toList(),
        emprestimos: emprestimosAbertos,
        recebimentos: recebimentos,
        geradoEm: DateTime.now(),
      );

      await ExtratoPdfService.compartilhar(extrato);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar extrato: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _gerandoExtrato = false);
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

  /// Roteamento inteligente do botão "Receber":
  /// - só fiado → cascata direto
  /// - só empréstimo (1) → receber direto
  /// - só empréstimo (N) → seleção
  /// - ambos → dialog de escolha
  void _exibirRecebimento({
    required double saldoFiados,
    required double saldoCredito,
    required List<Venda> vendas,
    required List<Emprestimo> emprestimosAbertos,
  }) {
    final temFiado = saldoFiados > 0;
    final temEmprestimo = emprestimosAbertos.isNotEmpty;

    if (temFiado && !temEmprestimo) {
      _exibirDialogReceberPagamento(saldoFiados, saldoCredito, vendas);
    } else if (!temFiado && temEmprestimo) {
      if (emprestimosAbertos.length == 1) {
        _receberEmprestimo(emprestimosAbertos.first);
      } else {
        _exibirSelecaoEmprestimo(emprestimosAbertos);
      }
    } else {
      _exibirDialogTipoRecebimento(
        saldoFiados: saldoFiados,
        saldoCredito: saldoCredito,
        vendas: vendas,
        emprestimosAbertos: emprestimosAbertos,
      );
    }
  }

  void _exibirDialogTipoRecebimento({
    required double saldoFiados,
    required double saldoCredito,
    required List<Venda> vendas,
    required List<Emprestimo> emprestimosAbertos,
  }) {
    final fmt = NumberFormat.simpleCurrency(locale: 'pt_BR');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('O que deseja receber?'),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.receipt_long_rounded, color: Color(0xFF10B981)),
              title: const Text('Fiado / Venda'),
              subtitle: Text(fmt.format(saldoFiados)),
              onTap: () {
                Navigator.of(context).pop();
                _exibirDialogReceberPagamento(saldoFiados, saldoCredito, vendas);
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.handshake_outlined, color: Color(0xFFFB923C)),
              title: const Text('Empréstimo'),
              subtitle: Text('${emprestimosAbertos.length} em aberto'),
              onTap: () {
                Navigator.of(context).pop();
                if (emprestimosAbertos.length == 1) {
                  _receberEmprestimo(emprestimosAbertos.first);
                } else {
                  _exibirSelecaoEmprestimo(emprestimosAbertos);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _exibirSelecaoEmprestimo(List<Emprestimo> emprestimosAbertos) {
    final fmt = NumberFormat.simpleCurrency(locale: 'pt_BR');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Selecionar empréstimo'),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: emprestimosAbertos
              .map((emp) => ListTile(
                    title: Text(
                      emp.descricao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text('Total: ${fmt.format(emp.totalAReceber)}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _receberEmprestimo(emp);
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy');

    // Cada provider é assistido UMA ÚNICA VEZ aqui em build()
    final estadoVendas = ref.watch(vendasDoClienteProvider(widget.clienteId));
    final clientesState = ref.watch(clientesControllerProvider);
    final estadoEmprestimos = ref.watch(emprestimosDoClienteProvider(widget.clienteId));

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

    // Saldos calculados a partir do valueOrNull — os cards sempre exibem algo
    final vendas = estadoVendas.valueOrNull ?? [];
    final saldoFiados = vendas.fold<double>(0.0, (soma, v) => soma + v.saldoDevedor);
    final qtdFiadosAbertos = vendas.where((v) => v.saldoDevedor > 0).length;

    final emprestimosAbertos = estadoEmprestimos.valueOrNull
            ?.where((e) => e.status == StatusEmprestimo.aberto)
            .toList() ??
        [];
    final saldoEmprestimos =
        emprestimosAbertos.fold<double>(0.0, (soma, e) => soma + e.totalAReceber);
    final qtdEmprestimosAbertos = emprestimosAbertos.length;

    // Botão "Receber" ativo se há algo para receber e os dados já carregaram
    final podeReceber =
        estadoVendas.hasValue && (saldoFiados > 0 || qtdEmprestimosAbertos > 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ficha do Cliente'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: _gerandoExtrato
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'Extrato em PDF',
            onPressed: _gerandoExtrato
                ? null
                : () => _gerarExtrato(
                      fiados: vendas,
                      emprestimosAbertos: emprestimosAbertos,
                      saldoCredito: saldoCredito,
                    ),
          ),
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
            // ── Cabeçalho fixo: identidade + cards + botões ───────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nome, telefone e avatar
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
                            Text(_telefone, style: theme.textTheme.bodyLarge),
                            if (_telefoneAlternativo != null &&
                                _telefoneAlternativo!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Alternativo: $_telefoneAlternativo',
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: Colors.grey[300]),
                              ),
                            ],
                            if (_email != null && _email!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _email!,
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: Colors.grey[300]),
                              ),
                            ],
                            if (_endereco != null && _endereco!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: _abrirEnderecoNoMapa,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.location_on_rounded,
                                        size: 16, color: Colors.lightBlueAccent),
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
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF10B981).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.35)),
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
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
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

                  const SizedBox(height: 14),

                  // ── Dois cards lado a lado ───────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: _buildMiniCard(
                          label: 'FIADOS',
                          valor: saldoFiados,
                          qtd: qtdFiadosAbertos,
                          corAtiva: const Color(0xFFEF4444),
                          corInativa: theme.colorScheme.primary,
                          formatador: formatadorMoeda,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMiniCard(
                          label: 'EMPRÉSTIMOS',
                          valor: saldoEmprestimos,
                          qtd: qtdEmprestimosAbertos,
                          corAtiva: const Color(0xFFFB923C),
                          corInativa: const Color(0xFF475569),
                          formatador: formatadorMoeda,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ── Botões de lançamento ─────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Color(0xFF334155)),
                          ),
                          icon: const Icon(Icons.add_shopping_cart_rounded,
                              color: Color(0xFF10B981), size: 18),
                          label: const Text('Lançar Fiado',
                              style: TextStyle(
                                  color: Color(0xFFF1F5F9), fontSize: 13)),
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) => RegistrarVendaScreen(
                                clienteId: widget.clienteId,
                                clienteNome: _nome,
                                clienteTelefone: _telefone,
                              ),
                            ));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Color(0xFF334155)),
                          ),
                          icon: const Icon(Icons.handshake_outlined,
                              color: Color(0xFFFB923C), size: 18),
                          label: const Text('Lançar Empréstimo',
                              style: TextStyle(
                                  color: Color(0xFFF1F5F9), fontSize: 13)),
                          onPressed: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) => RegistrarEmprestimoScreen(
                                clienteId: widget.clienteId,
                                clienteNome: _nome,
                                clienteTelefone: _telefone,
                              ),
                            ));
                            if (mounted) {
                              ref.invalidate(emprestimosDoClienteProvider(
                                  widget.clienteId));
                            }
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // ── Botão Receber (largura total) ────────────────────
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      onPressed: podeReceber
                          ? () => _exibirRecebimento(
                                saldoFiados: saldoFiados,
                                saldoCredito: saldoCredito,
                                vendas: vendas,
                                emprestimosAbertos: emprestimosAbertos,
                              )
                          : null,
                      icon: const Icon(Icons.payments_rounded, size: 20),
                      label: const Text('Receber',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),

            // ── Conteúdo rolável ─────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Seção Empréstimos
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: _buildSecaoEmprestimos(
                          estadoEmprestimos, formatadorMoeda, formatadorData),
                    ),

                    // Título Fiados
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                      child: Row(
                        children: [
                          Icon(Icons.pending_actions_rounded,
                              color: Color(0xFF64748B), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Fiados — Contas Pendentes / Histórico',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFFF1F5F9)),
                          ),
                        ],
                      ),
                    ),

                    // Lista Fiados
                    _buildListaFiados(
                        estadoVendas, vendas, formatadorMoeda, formatadorData, theme),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card compacto para exibir saldo de fiados ou empréstimos.
  Widget _buildMiniCard({
    required String label,
    required double valor,
    required int qtd,
    required Color corAtiva,
    required Color corInativa,
    required NumberFormat formatador,
  }) {
    final temDivida = valor > 0;
    final cor = temDivida ? corAtiva : corInativa;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cor, cor.withValues(alpha: 0.75)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: Colors.white.withValues(alpha: 0.8),
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatador.format(valor),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            temDivida ? '$qtd conta(s)' : 'Em dia',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  /// Lista de fiados extraída do build() para manter o código limpo.
  Widget _buildListaFiados(
    AsyncValue<List<Venda>> estadoVendas,
    List<Venda> vendas,
    NumberFormat formatadorMoeda,
    DateFormat formatadorData,
    ThemeData theme,
  ) {
    return estadoVendas.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (erro, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text('Erro ao carregar vendas: $erro')),
      ),
      data: (_) {
        if (vendas.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline_rounded,
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      size: 64),
                  const SizedBox(height: 12),
                  const Text(
                    'Nenhum fiado em aberto.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            children: vendas
                .map((venda) => GestureDetector(
                      onTap: () => mostrarMovimentacoes(
                        context,
                        titulo: venda.descricao,
                        origem:
                            'Fiado de ${formatadorMoeda.format(venda.valorTotal)} • aberto em ${formatadorData.format(venda.createdAt)}',
                        subtitulo:
                            'Saldo atual: ${formatadorMoeda.format(venda.saldoDevedor)}',
                        isEmprestimo: false,
                        dividaId: venda.id,
                      ),
                      child: Container(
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
                                    const Icon(Icons.add_circle_outline_rounded,
                                        color: Color(0xFF64748B), size: 12),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Aberta em: ${formatadorData.format(venda.createdAt)}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded,
                                        color: Color(0xFF64748B), size: 12),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Vence: ${formatadorData.format(venda.dataVencimento)}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                                if (venda.totalParcelas > 1) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Parcela ${venda.numeroParcela}/${venda.totalParcelas}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF6366F1),
                                        fontWeight: FontWeight.w500),
                                  ),
                                ],
                                if (venda.percentualJuros > 0) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.percent_rounded,
                                          color: Color(0xFFFB923C), size: 12),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Juros: ${venda.percentualJuros.toStringAsFixed(1)}%',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFFFB923C),
                                            fontWeight: FontWeight.w500),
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
                                              size: 18,
                                              color: Color(0xFFEF4444)),
                                          SizedBox(width: 8),
                                          Text('Cancelar venda',
                                              style: TextStyle(
                                                  color: Color(0xFFEF4444))),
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
                    ),
                    ))
                .toList(),
          ),
        );
      },
    );
  }

  /// Seção de empréstimos. Recebe o estado já assistido em build() — sem double-watch.
  Widget _buildSecaoEmprestimos(
    AsyncValue<List<Emprestimo>> estadoEmprestimos,
    NumberFormat formatadorMoeda,
    DateFormat formatadorData,
  ) {
    return estadoEmprestimos.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (erro, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Erro ao carregar empréstimos: $erro',
          style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12),
        ),
      ),
      data: (emprestimos) {
        if (emprestimos.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            const Row(
              children: [
                Icon(Icons.handshake_outlined,
                    color: Color(0xFFFB923C), size: 20),
                SizedBox(width: 8),
                Text(
                  'Empréstimos',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFFF1F5F9)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...emprestimos.map(
              (emp) =>
                  _buildCardEmprestimo(emp, formatadorMoeda, formatadorData),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCardEmprestimo(
    Emprestimo emp,
    NumberFormat formatadorMoeda,
    DateFormat formatadorData,
  ) {
    final theme = Theme.of(context);
    final quitado = emp.status == StatusEmprestimo.quitado;
    final vencido = emp.estaVencido;

    return GestureDetector(
      onTap: () => mostrarMovimentacoes(
        context,
        titulo: emp.descricao,
        origem:
            'Empréstimo de ${formatadorMoeda.format(emp.valorPrincipalOriginal)} • em ${formatadorData.format(emp.createdAt)}',
        subtitulo: quitado
            ? 'Empréstimo quitado'
            : 'Saldo atual: ${formatadorMoeda.format(emp.totalAReceber)}',
        isEmprestimo: true,
        dividaId: emp.id,
      ),
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: vencido ? const Color(0xFFEF4444) : const Color(0xFF334155),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  emp.descricao,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Color(0xFFF1F5F9),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!quitado)
                PopupMenuButton<String>(
                  iconSize: 20,
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert,
                      size: 20, color: Color(0xFF64748B)),
                  onSelected: (value) {
                    if (value == 'cancelar') _cancelarEmprestimo(emp);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'cancelar',
                      child: Row(
                        children: [
                          Icon(Icons.cancel_outlined,
                              size: 18, color: Color(0xFFEF4444)),
                          SizedBox(width: 8),
                          Text('Cancelar empréstimo',
                              style: TextStyle(color: Color(0xFFEF4444))),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          _linhaEmprestimo('Valor em aberto:',
              formatadorMoeda.format(emp.valorPrincipalAtual)),
          if (!quitado) ...[
            const SizedBox(height: 4),
            _linhaEmprestimo(
              'Juros (${emp.percentualJuros.toStringAsFixed(0)}%):',
              formatadorMoeda.format(emp.jurosCicloAtual),
              cor: const Color(0xFFFB923C),
            ),
            const SizedBox(height: 4),
            _linhaEmprestimo(
              'Total a receber:',
              formatadorMoeda.format(emp.totalAReceber),
              destaque: true,
            ),
            const SizedBox(height: 4),
            _linhaEmprestimo(
              'Vencimento:',
              formatadorData.format(emp.dataVencimento),
              cor: vencido
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF94A3B8),
            ),
          ],
          const SizedBox(height: 10),
          _buildBadgeEmprestimo(emp),
        ],
      ),
    ),
    );
  }

  Widget _linhaEmprestimo(String label, String valor,
      {Color? cor, bool destaque = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        Text(
          valor,
          style: TextStyle(
            fontSize: destaque ? 15 : 12,
            fontWeight: destaque ? FontWeight.bold : FontWeight.w500,
            color: cor ??
                (destaque
                    ? const Color(0xFFEF4444)
                    : const Color(0xFFF1F5F9)),
          ),
        ),
      ],
    );
  }

  Widget _buildBadgeEmprestimo(Emprestimo emp) {
    String texto;
    Color cor;
    if (emp.status == StatusEmprestimo.quitado) {
      texto = 'Quitado';
      cor = const Color(0xFF10B981);
    } else if (emp.estaVencido) {
      texto = 'Vencido';
      cor = const Color(0xFFEF4444);
    } else {
      texto = 'Em aberto';
      cor = const Color(0xFFFB923C);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        texto,
        style:
            TextStyle(color: cor, fontWeight: FontWeight.bold, fontSize: 11),
      ),
    );
  }

  void _receberEmprestimo(Emprestimo emp) {
    showDialog(
      context: context,
      builder: (context) => ReceberEmprestimoDialog(
        emprestimo: emp,
        clienteNome: _nome,
        clienteTelefone: _telefone,
      ),
    );
  }

  Future<void> _cancelarEmprestimo(Emprestimo emp) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar empréstimo'),
        content: Text(
          'Deseja cancelar "${emp.descricao}"?\nEsta ação não pode ser desfeita.',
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

    final sucesso = await ref
        .read(emprestimosControllerProvider.notifier)
        .cancelarEmprestimo(
          emprestimoId: emp.id,
          clienteId: widget.clienteId,
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso
              ? 'Empréstimo cancelado.'
              : 'Erro ao cancelar empréstimo.'),
          backgroundColor:
              sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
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
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.3), width: 1),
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
