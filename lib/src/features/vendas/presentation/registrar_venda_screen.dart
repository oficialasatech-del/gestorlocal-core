import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'vendas_controller.dart';
import '../../../core/utils/whatsapp_utils.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/formatters/currency_input_formatter.dart';
import 'package:url_launcher/url_launcher.dart';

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

  @override
  void dispose() {
    _descricaoController.dispose();
    _quantidadeController.dispose();
    _valorController.dispose();
    _jurosController.dispose();
    super.dispose();
  }

  Future<void> _selecionarData() async {
    final selecionada = await showDatePicker(
      context: context,
      initialDate: _dataVencimento,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (selecionada != null) {
      setState(() => _dataVencimento = selecionada);
    }
  }

  Future<void> _enviarNotificacaoWhatsApp(double valor) async {
    // Monta a mensagem e a URL de redirecionamento para o WhatsApp
    final mensagem = WhatsAppUtils.formatarMensagemVenda(
      comercianteNome: 'Minha Loja',
      clienteNome: widget.clienteNome,
      descricao: _descricaoController.text.trim(),
      valor: valor,
      vencimento: _dataVencimento,
    );

    final url = WhatsAppUtils.gerarUrlWhatsApp(
      telefone: widget.clienteTelefone,
      mensagem: mensagem,
    );

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);

    final valorTotal = DecimalFormatter.parseDecimal(_valorController.text) ?? 0;
    final quantidade = int.parse(_quantidadeController.text);
    final percentualJuros = DecimalFormatter.parseDecimal(_jurosController.text) ?? 0;
    
    // Calcular saldo devedor COM juros inclusos
    final saldoDevedorComJuros = percentualJuros > 0 
        ? valorTotal * (1 + (percentualJuros / 100))
        : valorTotal;

    final controller = ref.read(vendasControllerProvider.notifier);
    
    bool sucesso;
    
    if (_numeroParcelas > 1) {
      // Lançar venda parcelada
      sucesso = await controller.lancarVendaParcelada(
        clienteId: widget.clienteId,
        descricao: _descricaoController.text.trim(),
        quantidade: quantidade,
        valorTotal: valorTotal,
        saldoDevedorComJuros: saldoDevedorComJuros,
        vencimento: _dataVencimento,
        percentualJuros: percentualJuros,
        totalParcelas: _numeroParcelas,
      );
    } else {
      // Lançar venda simples (sem parcelamento)
      sucesso = await controller.lancarNovaVenda(
        clienteId: widget.clienteId,
        descricao: _descricaoController.text.trim(),
        quantidade: quantidade,
        valorTotal: valorTotal,
        saldoDevedor: saldoDevedorComJuros,
        vencimento: _dataVencimento,
        percentualJuros: percentualJuros,
      );
    }

    setState(() => _salvando = false);

    if (mounted) {
      if (sucesso) {
        // Exibe feedback
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_numeroParcelas > 1 
              ? 'Venda lançada em $_numeroParcelas parcelas com sucesso!'
              : 'Venda lançada no fiado com sucesso!'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );

        // Pergunta se deseja enviar comprovante no WhatsApp
        _exibirDialogWhatsApp(saldoDevedorComJuros, percentualJuros);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao salvar venda. Tente novamente.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _exibirDialogWhatsApp(double saldoDevedorComJuros, double percentualJuros) {
    final valorOriginal = percentualJuros > 0 
        ? saldoDevedorComJuros / (1 + (percentualJuros / 100))
        : saldoDevedorComJuros;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Enviar Comprovante?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Deseja enviar o comprovante desta compra de fiado para o WhatsApp do cliente ${widget.clienteNome}?'),
              if (percentualJuros > 0) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Juros Simples Aplicado',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'R\$ ${valorOriginal.toStringAsFixed(2)} + $percentualJuros% = R\$ ${saldoDevedorComJuros.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Fecha o dialog
                Navigator.of(context).pop(); // Retorna para a ficha do cliente
              },
              child: const Text('Não', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop(); // Fecha o dialog
                await _enviarNotificacaoWhatsApp(saldoDevedorComJuros);
                if (mounted) {
                  Navigator.of(context).pop(); // Retorna para a ficha do cliente
                }
              },
              child: const Text('Sim, Enviar', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorData = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lançar Venda (Fiado)'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lançamento de Fiado',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Registrando fiado para: ${widget.clienteNome}',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 32),

                // Campo Produto/Descrição
                TextFormField(
                  controller: _descricaoController,
                  decoration: const InputDecoration(
                    labelText: 'Descrição da Compra (ex: 2kg de Carne)',
                    prefixIcon: Icon(Icons.shopping_bag_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Por favor, informe a descrição.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    // Campo Quantidade
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _quantidadeController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Qtd.',
                        ),
                        validator: (value) {
                          if (value == null || int.tryParse(value) == null || int.parse(value) <= 0) {
                            return 'Inválido.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Campo Valor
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
                          labelText: 'Valor Total (R\$)',
                          prefixIcon: Icon(Icons.monetization_on_rounded),
                          hintText: '0,00',
                        ),
                        onChanged: (_) {
                          setState(() {}); // Atualizar preview de parcelas
                        },
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Informe o valor.';
                          }
                          final parsed = DecimalFormatter.parseDecimal(value);
                          if (parsed == null || parsed <= 0) {
                            return 'Valor inválido.';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Campo Juros Simples (Opcional)
                TextFormField(
                  controller: _jurosController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Juros Simples (%) - Opcional',
                    helperText: 'Deixe em branco ou 0 para sem juros',
                    prefixIcon: Icon(Icons.percent_rounded),
                    hintText: '0,00',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return null; // Opcional
                    }
                    final parsed = DecimalFormatter.parseDecimal(value);
                    if (parsed != null && (parsed < 0 || parsed > 100)) {
                      return 'Juros devem estar entre 0 e 100%.';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    // Atualizar preview de valor com juros em tempo real
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),

                // Preview: Valor com Juros
                if (_valorController.text.isNotEmpty && _jurosController.text.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Builder(
                      builder: (context) {
                        try {
                          final valor = DecimalFormatter.parseDecimal(_valorController.text) ?? 0;
                          final juros = DecimalFormatter.parseDecimal(_jurosController.text) ?? 0;
                          final valorComJuros = valor * (1 + (juros / 100));
                          
                          return juros > 0
                              ? Text(
                                  '${DecimalFormatter.formatCurrency(valor)} + ${juros.toStringAsFixed(2)}% = ${DecimalFormatter.formatCurrency(valorComJuros)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                )
                              : const SizedBox.shrink();
                        } catch (_) {
                          return const SizedBox.shrink();
                        }
                      },
                    ),
                  )
                else
                  const SizedBox(height: 8),
                const SizedBox(height: 20),

                // Campo Parcelas
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Dividir em Parcelas',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 8),
                          DropdownButton<int>(
                            isExpanded: true,
                            value: _numeroParcelas,
                            items: List.generate(12, (i) => i + 1)
                                .map((parcelas) => DropdownMenuItem(
                                      value: parcelas,
                                      child: Text('$parcelas ${parcelas == 1 ? 'parcela' : 'parcelas'}'),
                                    ))
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _numeroParcelas = value);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Preview: Divisão de Parcelas
                if (_numeroParcelas > 1 && _valorController.text.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Builder(
                      builder: (context) {
                        try {
                          final valorTotal = DecimalFormatter.parseDecimal(_valorController.text) ?? 0;
                          final percentualJuros = DecimalFormatter.parseDecimal(_jurosController.text) ?? 0;
                          final valorComJuros = percentualJuros > 0
                              ? valorTotal * (1 + (percentualJuros / 100))
                              : valorTotal;

                          // Calcular parcelas
                          final valorBase = (valorComJuros ~/ _numeroParcelas).toDouble();
                          final resto = valorComJuros - (valorBase * _numeroParcelas);
                          final parcelas = List<double>.filled(_numeroParcelas, valorBase);
                          parcelas[0] += resto; // Primeira parcela leva a dízima

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Divisão de ${_numeroParcelas} parcelas:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...List.generate(
                                _numeroParcelas,
                                (i) {
                                  final dataVenc = _dataVencimento.add(Duration(days: 30 * i));
                                  final formatadorData = DateFormat('dd/MM/yyyy');
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      'Parcela ${i + 1}: ${DecimalFormatter.formatCurrency(parcelas[i])} - Venc. ${formatadorData.format(dataVenc)}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                },
                              ),
                            ],
                          );
                        } catch (_) {
                          return const SizedBox.shrink();
                        }
                      },
                    ),
                  )
                else
                  const SizedBox(height: 8),
                const SizedBox(height: 20),

                // Campo Data de Vencimento
                InkWell(
                  onTap: _selecionarData,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF334155)),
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

                // Botão de Envio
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
