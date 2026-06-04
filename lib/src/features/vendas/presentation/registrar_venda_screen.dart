import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'vendas_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/utils/whatsapp_utils.dart';
import '../../../core/formatters/currency_input_formatter.dart';

class RegistrarVendaScreen extends ConsumerStatefulWidget {
  final String clienteId;
  final String clienteNome;
  final String clienteTelefone;

  const RegistrarVendaScreen({
    super.key,
    required this.clienteId,
    required this.clienteNome,
    required this.clienteTelefone,
  });

  @override
  ConsumerState<RegistrarVendaScreen> createState() => _RegistrarVendaScreenState();
}

class _RegistrarVendaScreenState extends ConsumerState<RegistrarVendaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descricaoController = TextEditingController();
  final _quantidadeController = TextEditingController(text: '1');
  final _valorController = TextEditingController();
  final _jurosController = TextEditingController(text: '0');
  
  int _numeroParcelas = 1;
  DateTime _dataVencimento = DateTime.now().add(const Duration(days: 30)); // Vencimento padrão de 30 dias
  bool _salvando = false;
  bool _usarCredito = false; // Novo: controle de uso de crédito

  @override
  void dispose() {
    _descricaoController.dispose();
    _quantidadeController.dispose();
    _valorController.dispose();
    _jurosController.dispose();
    super.dispose();
  }

  double _saldoCreditoDisponivel() {
    final clientes = ref.read(clientesControllerProvider).valueOrNull ?? [];
    final cliente = clientes.firstWhere(
      (c) => c['id'] == widget.clienteId,
      orElse: () => <String, dynamic>{'saldo_credito': 0.0},
    );
    return (cliente['saldo_credito'] as num? ?? 0).toDouble();
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;

    final valor = DecimalFormatter.parseDecimal(_valorController.text.trim()) ?? 0.0;
    final quantidade = int.tryParse(_quantidadeController.text.trim()) ?? 1;
    final percentualJuros = double.tryParse(_jurosController.text.trim()) ?? 0.0;
    final valorTotalBase = valor * quantidade;
    final jurosCalculado = valorTotalBase * (percentualJuros / 100);
    final totalComJuros = valorTotalBase + jurosCalculado;

    setState(() => _salvando = true);

    try {
      bool sucesso = false;

      // Se está usando crédito, chamar a SP para calcular o impacto
      double saldoDevedorFinal = totalComJuros;
      double creditoUtilizado = 0.0;
      String statusVenda = 'aberta';

      if (_usarCredito) {
        final saldoCreditoDisponivel = _saldoCreditoDisponivel();
        creditoUtilizado = saldoCreditoDisponivel >= totalComJuros
            ? totalComJuros
            : saldoCreditoDisponivel;
        saldoDevedorFinal = totalComJuros - creditoUtilizado;
        statusVenda = saldoDevedorFinal <= 0 ? 'paga' : 'aberta';
      }

      // Chamar o controller apropriado
      if (_numeroParcelas == 1) {
        if (_usarCredito && creditoUtilizado > 0) {
          // Usar novo método que suporta crédito
          sucesso = await ref.read(vendasControllerProvider.notifier).lancarNovaVendaComCredito(
            clienteId: widget.clienteId,
            descricao: _descricaoController.text.trim(),
            quantidade: quantidade,
            valorTotal: valorTotalBase,
            saldoDevedorFinal: saldoDevedorFinal,
            creditoUtilizado: creditoUtilizado,
            statusVenda: statusVenda,
            percentualJuros: percentualJuros,
            vencimento: _dataVencimento,
          );
        } else {
          // Método original
          sucesso = await ref.read(vendasControllerProvider.notifier).lancarNovaVenda(
            clienteId: widget.clienteId,
            descricao: _descricaoController.text.trim(),
            quantidade: quantidade,
            valorTotal: valorTotalBase,
            saldoDevedor: totalComJuros,
            percentualJuros: percentualJuros,
            vencimento: _dataVencimento,
          );
        }
      } else {
        // Para parceladas, usar método original por enquanto
        sucesso = await ref.read(vendasControllerProvider.notifier).lancarVendaParcelada(
          clienteId: widget.clienteId,
          descricao: _descricaoController.text.trim(),
          quantidade: quantidade,
          valorTotal: valorTotalBase,
          saldoDevedorComJuros: saldoDevedorFinal,
          creditoUtilizado: creditoUtilizado,
          statusVenda: statusVenda,
          percentualJuros: percentualJuros,
          totalParcelas: _numeroParcelas,
          vencimento: _dataVencimento,
        );
      }

      if (mounted) {
        setState(() => _salvando = false);
        if (sucesso) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fiado registrado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );

          final enviarWhatsApp = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Notificar cliente'),
              content: const Text('Deseja enviar uma mensagem de confirmação pelo WhatsApp?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Não'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Sim'),
                ),
              ],
            ),
          ) ?? false;

          if (mounted && enviarWhatsApp) {
            await _notificarClientePorWhatsApp(
              descricao: _descricaoController.text.trim(),
              valor: totalComJuros,
              vencimento: _dataVencimento,
            );
          }

          if (mounted) {
            Navigator.of(context).pop(true);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao registrar fiado.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _notificarClientePorWhatsApp({
    required String descricao,
    required double valor,
    required DateTime vencimento,
  }) async {
    final lojaAsync = ref.read(lojaProfileProvider);
    final commercianteNome = lojaAsync.maybeWhen(
      data: (loja) => loja?.nome,
      orElse: () => null,
    ) ?? ref.read(currentUserProvider)?.email ?? 'Seu comerciante';

    final mensagem = WhatsAppUtils.formatarMensagemVenda(
      comercianteNome: commercianteNome,
      clienteNome: widget.clienteNome,
      descricao: descricao,
      valor: valor,
      vencimento: vencimento,
    );

    final url = WhatsAppUtils.gerarUrlWhatsApp(
      telefone: widget.clienteTelefone,
      mensagem: mensagem,
    );

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o WhatsApp.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorData = DateFormat('dd/MM/yyyy');

    // Buscar dados do cliente (incluindo saldo crédito)
    final clienteAsync = ref.watch(clientesControllerProvider).whenData(
      (clientes) {
        return clientes.firstWhere(
          (c) => c['id'] == widget.clienteId,
          orElse: () => <String, dynamic>{'saldo_credito': 0.0},
        );
      },
    );

    // Cálculos dinâmicos em tempo real para o resumo visual na tela
    final valorUnitario = DecimalFormatter.parseDecimal(_valorController.text.trim()) ?? 0.0;
    final qtd = int.tryParse(_quantidadeController.text.trim()) ?? 1;
    final jurosPct = double.tryParse(_jurosController.text.trim()) ?? 0.0;
    
    final subtotal = valorUnitario * qtd;
    final jurosCalculado = subtotal * (jurosPct / 100);
    final totalComJuros = subtotal + jurosCalculado;

    // Saldo crédito disponível
    double saldoCreditoDisponivel = 0.0;
    clienteAsync.whenData((cliente) {
      saldoCreditoDisponivel = (cliente['saldo_credito'] as num? ?? 0).toDouble();
    });

    // Cálculo do saldo após usar crédito
    double creditoASerUsado = 0.0;
    double saldoFinalAposCredito = totalComJuros;
    
    if (_usarCredito && saldoCreditoDisponivel > 0) {
      creditoASerUsado = saldoCreditoDisponivel >= totalComJuros 
          ? totalComJuros 
          : saldoCreditoDisponivel;
      saldoFinalAposCredito = totalComJuros - creditoASerUsado;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lançar Novo Fiado'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card informativo do cliente
                Card(
                  elevation: 0,
                  color: theme.colorScheme.primaryContainer.withAlpha((0.2 * 255).round()),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: theme.colorScheme.primaryContainer.withAlpha((0.5 * 255).round()),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          child: const Icon(Icons.person),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.clienteNome,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                widget.clienteTelefone,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.hintColor,
                                ),
                              ),
                              if (saldoCreditoDisponivel > 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Saldo disponível: ${DecimalFormatter.formatCurrency(saldoCreditoDisponivel)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.green.shade700,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card de Crédito Disponível (Novo)
                clienteAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (cliente) {
                    final saldoCredito = (cliente['saldo_credito'] as num? ?? 0).toDouble();
                    
                    if (saldoCredito <= 0) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.withAlpha((0.1 * 255).round()),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.withAlpha((0.3 * 255).round()),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.account_balance_wallet,
                                    color: Colors.green.shade700,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Crédito Disponível',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.green.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    DecimalFormatter.formatCurrency(saldoCredito),
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green.shade700,
                                    ),
                                  ),
                                  Transform.scale(
                                    scale: 0.8,
                                    child: Switch(
                                      value: _usarCredito,
                                      onChanged: (newValue) {
                                        setState(() {
                                          _usarCredito = newValue;
                                        });
                                      },
                                      activeColor: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _usarCredito 
                                    ? 'Crédito será abatido desta compra'
                                    : 'Toque para usar crédito',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),

                // Formulário
                TextFormField(
                  controller: _descricaoController,
                  decoration: const InputDecoration(
                    labelText: 'Descrição da Compra',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Insira uma descrição' : null,
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _valorController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          CurrencyInputFormatter(),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Valor (R\$)',
                          prefixIcon: Icon(Icons.attach_money_rounded),
                        ),
                        validator: (v) => v == null || v.isEmpty || v == '0,00' ? 'Insira o valor' : null,
                        onChanged: (_) => setState(() {}), // Força a atualização do card de resumo
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _quantidadeController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'Qtd.',
                          prefixIcon: Icon(Icons.tag),
                        ),
                        validator: (v) => v == null || v.isEmpty || int.tryParse(v) == 0 ? 'Mín. 1' : null,
                        onChanged: (_) => setState(() {}), // Força a atualização do card de resumo
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _jurosController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Juros Simples (%)',
                    prefixIcon: Icon(Icons.trending_up),
                    suffixText: '%',
                  ),
                  onChanged: (_) => setState(() {}), // Força a atualização do card de resumo
                ),
                const SizedBox(height: 24),

                Text(
                  'Parcelamento',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(4, (index) {
                    int parcela = index + 1;
                    bool selecionado = _numeroParcelas == parcela;
                    return ChoiceChip(
                      label: Text('${parcela}x'),
                      selected: selecionado,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _numeroParcelas = parcela;
                          });
                        }
                      },
                    );
                  }),
                ),
                const SizedBox(height: 24),

                // Card Dinâmico de Resumo de Valores
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal:', style: TextStyle(color: Colors.grey)),
                          Text(
                            DecimalFormatter.formatCurrency(subtotal),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      if (jurosPct > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Juros ($jurosPct%):', style: const TextStyle(color: Colors.orange)),
                            Text(
                              '+ ${DecimalFormatter.formatCurrency(jurosCalculado)}',
                              style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _numeroParcelas > 1 ? 'Total (${_numeroParcelas}x):' : 'Total:',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            DecimalFormatter.formatCurrency(totalComJuros),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      // Linha de Crédito Utilizado (Novo)
                      if (_usarCredito && creditoASerUsado > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Crédito Utilizado:',
                              style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '- ${DecimalFormatter.formatCurrency(creditoASerUsado)}',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                      // Linha de Saldo Final após Crédito (Novo)
                      if (_usarCredito && creditoASerUsado > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.green.withAlpha((0.05 * 255).round()),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Saldo após Crédito:',
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                saldoFinalAposCredito > 0
                                    ? DecimalFormatter.formatCurrency(saldoFinalAposCredito)
                                    : '✓ QUITADO',
                                style: TextStyle(
                                  color: saldoFinalAposCredito > 0 ? Colors.orange : Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_numeroParcelas > 1) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Valor por Parcela:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            Text(
                              DecimalFormatter.formatCurrency(saldoFinalAposCredito / _numeroParcelas),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.colorScheme.primary),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Seleção da Data de Vencimento
                InkWell(
                  onTap: () async {
                    final data = await showDatePicker(
                      context: context,
                      initialDate: _dataVencimento,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (data != null) {
                      setState(() {
                        _dataVencimento = data;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.dividerColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today_rounded, color: theme.colorScheme.primary),
                            const SizedBox(width: 12),
                            const Text('Vencimento do Fiado'),
                          ],
                        ),
                        Text(
                          formatadorData.format(_dataVencimento),
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),

                ElevatedButton(
                  onPressed: _salvando ? null : _submeter,
                  child: _salvando
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Registrar Fiado'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}