import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'pagamentos_controller.dart';
import '../../vendas/domain/venda.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/formatters/currency_input_formatter.dart';
import '../../../core/utils/whatsapp_utils.dart';

// Alias para compatibilidade
typedef VendaModel = Venda;

/// Dialog para registrar pagamento de um cliente.
/// 
/// Exibe:
/// 1. Campo de entrada do valor a pagar
/// 2. Lista de vendas abertas do cliente (saldo devedor)
/// 3. Botão para processar pagamento (chama cascata no banco)
/// 4. Resultado da amortização em tempo real
class RecuperarPagamentoDialog extends ConsumerStatefulWidget {
  final String clienteId;
  final String clienteNome;
  final String clienteTelefone;
  final double saldoTotal;
  final List<VendaModel> vendasAbertas;

  const RecuperarPagamentoDialog({
    required this.clienteId,
    required this.clienteNome,
    required this.clienteTelefone,
    required this.saldoTotal,
    required this.vendasAbertas,
    super.key,
  });

  @override
  ConsumerState<RecuperarPagamentoDialog> createState() =>
      _RecuperarPagamentoDialogState();
}

class _RecuperarPagamentoDialogState
    extends ConsumerState<RecuperarPagamentoDialog> {
  final _controladorValor = TextEditingController();
  bool _processando = false;
  Map<String, dynamic>? _resultadoAmortizacao;

  @override
  void dispose() {
    _controladorValor.dispose();
    super.dispose();
  }

  /// Valida e processa o pagamento em cascata
  Future<void> _processarPagamento() async {
    final valorTexto = _controladorValor.text.trim();

    if (valorTexto.isEmpty) {
      _mostrarErro('Digite um valor');
      return;
    }

    final valor = DecimalFormatter.parseDecimal(valorTexto);
    if (valor == null || valor <= 0) {
      _mostrarErro('Valor inválido');
      return;
    }

    if (valor > widget.saldoTotal) {
      _mostrarErro(
        'Valor acima do saldo devedor (${DecimalFormatter.formatCurrency(widget.saldoTotal)})',
      );
      return;
    }

    setState(() => _processando = true);

    try {
      print('[RecuperarPagamentoDialog] Processando pagamento de ${DecimalFormatter.formatCurrency(valor)} para cliente ${widget.clienteId}');
      
      final resultado =
          await ref.read(pagamentosControllerProvider.notifier)
              .registrarPagamentoCascata(
            clienteId: widget.clienteId,
            valor: valor,
          );

      print('[RecuperarPagamentoDialog] Resultado recebido: $resultado');

      if (resultado != null) {
        print('[RecuperarPagamentoDialog] Sucesso! Atualizando UI');
        setState(() {
          _resultadoAmortizacao = resultado;
          _controladorValor.clear();
        });
      } else {
        print('[RecuperarPagamentoDialog] Resultado é nulo!');
        if (mounted) {
          _mostrarErro('Falha ao processar pagamento (resultado nulo)');
        }
      }
    } catch (e, stack) {
      print('[RecuperarPagamentoDialog] Exceção ao processar:');
      print('[RecuperarPagamentoDialog] Error: $e');
      print('[RecuperarPagamentoDialog] Stack: $stack');
      if (mounted) {
        _mostrarErro('Erro ao processar: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _processando = false);
      }
    }
  }

  void _mostrarErro(String mensagem) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: Colors.red.shade600,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _enviarReciboWhatsApp() async {
    try {
      final valorTotalAmortizado = _resultadoAmortizacao?['valor_total_amortizado'] as double? ?? 0;
      
      // Calcular saldo anterior
      double saldoAnterior = widget.saldoTotal;
      double saldoAtual = saldoAnterior - valorTotalAmortizado;

      final mensagem = WhatsAppUtils.formatarMensagemReciboPagamento(
        comercianteNome: 'Crédito Local',
        clienteNome: widget.clienteNome,
        valorPago: valorTotalAmortizado,
        dataPagamento: DateTime.now(),
        saldoAnterior: saldoAnterior,
        saldoAtual: saldoAtual.isNegative ? 0 : saldoAtual,
      );

      final url = WhatsAppUtils.gerarUrlWhatsApp(
        telefone: widget.clienteTelefone,
        mensagem: mensagem,
      );

      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Abrindo WhatsApp...'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        _mostrarErro('Não foi possível abrir o WhatsApp');
      }
    } catch (e) {
      _mostrarErro('Erro ao enviar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cabeçalho: Cliente e Saldo
              _buildCabecalho(),

              const SizedBox(height: 24),

              // Se já processou pagamento, mostra resultado
              if (_resultadoAmortizacao != null)
                _buildResultado()
              else
                _buildFormulario(),

              const SizedBox(height: 20),

              // Botões de ação
              _buildBotoes(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCabecalho() {
    return Column(
      children: [
        Text(
          'Registrar Pagamento',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.clienteNome,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Colors.cyan[300],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.green.shade900.withValues(alpha: 0.3),
            border: Border.all(color: Colors.green.shade700),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Text(
                'Saldo Total',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                DecimalFormatter.formatCurrency(widget.saldoTotal),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.green[300],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormulario() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Valor a Receber (R\$)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controladorValor,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            CurrencyInputFormatter(),
          ],
          enabled: !_processando,
          decoration: InputDecoration(
            hintText: '0,00',
            prefixText: 'R\$ ',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onChanged: (value) {
            // Atualizar preview em tempo real
            setState(() {});
          },
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Vendas a Amortizar',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(maxHeight: 200),
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.grey.shade700,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: Column(
              children: widget.vendasAbertas.map((venda) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              venda.descricao ?? 'Compra',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Vencimento: ${venda.dataVencimento.day}/${venda.dataVencimento.month}/${venda.dataVencimento.year}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'R\$ ${venda.saldoDevedor.toStringAsFixed(2)}',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(
                          color: Colors.amber[300],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  /// Exibe o resultado da amortização em cascata
  Widget _buildResultado() {
    final amortizacoes =
        _resultadoAmortizacao?['amortizacoes'] as List<dynamic>? ?? [];
    final valorTotalAmortizado =
        _resultadoAmortizacao?['valor_total_amortizado'] as double? ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Badge de sucesso
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.green.shade900.withValues(alpha: 0.4),
            border: Border.all(color: Colors.green.shade700, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.green[300],
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pagamento Registrado!',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.green[300],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'R\$ ${valorTotalAmortizado.toStringAsFixed(2)} amortizado',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Detalhes da amortização
        Text(
          'Amortizações Realizadas (${amortizacoes.length})',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(maxHeight: 200),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade700),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: Column(
              children: amortizacoes.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final amort = entry.value as Map<dynamic, dynamic>;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Venda #$idx',
                            style:
                                Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Abatimento: R\$ ${(amort['valor_amortizado'] as num?)?.toDouble().toStringAsFixed(2) ?? '0,00'}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (amort['saldo_residual'] == 0)
                              ? Colors.green.shade900.withValues(
                                  alpha: 0.3,
                                )
                              : Colors.blue.shade900.withValues(
                                  alpha: 0.3,
                                ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          (amort['saldo_residual'] == 0)
                              ? 'Quitada ✓'
                              : 'Parcial',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: (amort['saldo_residual'] == 0)
                                ? Colors.green[300]
                                : Colors.blue[300],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBotoes(BuildContext context) {
    if (_resultadoAmortizacao != null) {
      return Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    setState(() => _resultadoAmortizacao = null);
                  },
                  child: const Text('Novo'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fechar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _enviarReciboWhatsApp,
              icon: const Icon(Icons.message),
              label: const Text('Enviar Recibo via WhatsApp'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _processando ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: _processando ? null : _processarPagamento,
            child: _processando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Processar'),
          ),
        ),
      ],
    );
  }
}
