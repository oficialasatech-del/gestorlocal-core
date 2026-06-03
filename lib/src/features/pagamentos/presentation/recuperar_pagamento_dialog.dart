import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'pagamentos_controller.dart';
import '../../vendas/domain/venda.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/utils/whatsapp_utils.dart';

typedef VendaModel = Venda;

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
  bool _confirmandoResumo = false;
  Map<String, dynamic>? _resultadoAmortizacao;

  @override
  void dispose() {
    _controladorValor.dispose();
    super.dispose();
  }

  void _avancarParaResumo() {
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

    setState(() {
      _confirmandoResumo = true;
    });
  }

  Future<void> _processarPagamento() async {
    final valorTexto = _controladorValor.text.trim();
    final valor = DecimalFormatter.parseDecimal(valorTexto)!;

    setState(() => _processando = true);

    try {
      final resultado = await ref
          .read(pagamentosControllerProvider.notifier)
          .registrarPagamentoCascata(clienteId: widget.clienteId, valor: valor);

      if (resultado != null) {
        setState(() {
          _resultadoAmortizacao = resultado;
          _confirmandoResumo = false;
          _controladorValor.clear();
        });
      } else {
        if (mounted) {
          _mostrarErro('Falha ao processar pagamento (resultado nulo)');
        }
      }
    } catch (e) {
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

  double _valorResultado(String chave, {List<String> alternativas = const []}) {
    for (final nome in [chave, ...alternativas]) {
      final valor = double.tryParse(
        _resultadoAmortizacao?[nome]?.toString() ?? '',
      );
      if (valor != null) return valor;
    }
    return 0.0;
  }

  Future<void> _enviarReciboWhatsApp() async {
    try {
      final valorPago = _valorResultado('valor_pago');
      final valorAmortizado = _valorResultado(
        'saldo_vendas_amortizado',
        alternativas: ['valor_amortizado'],
      );
      final creditoGerado = _valorResultado(
        'credito_gerado',
        alternativas: ['saldo_troco_credito'],
      );

      final saldoAnterior = widget.saldoTotal;
      final saldoAtual = (saldoAnterior - valorAmortizado).clamp(
        0.0,
        double.infinity,
      );

      final mensagem = WhatsAppUtils.formatarMensagemReciboPagamento(
        comercianteNome: 'Crédito Local',
        clienteNome: widget.clienteNome,
        valorPago: valorPago,
        dataPagamento: DateTime.now(),
        saldoAnterior: saldoAnterior,
        saldoAtual: saldoAtual,
        valorAmortizado: valorAmortizado,
        creditoGerado: creditoGerado,
      );

      final url = WhatsAppUtils.gerarUrlWhatsApp(
        telefone: widget.clienteTelefone,
        mensagem: mensagem,
      );

      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        _mostrarErro('Não foi possível abrir o WhatsApp');
      }
    } catch (e) {
      _mostrarErro('Erro ao enviar: $e');
    }
  }

  void _aplicarMascaraMonetaria(String value) {
    if (value.isEmpty) return;
    String apenasNumeros = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (apenasNumeros.isEmpty) apenasNumeros = '0';
    double valorNumerico = double.parse(apenasNumeros) / 100;

    String novoTextoFormatado = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: '',
    ).format(valorNumerico).trim();

    _controladorValor.value = TextEditingValue(
      text: novoTextoFormatado,
      selection: TextSelection.collapsed(offset: novoTextoFormatado.length),
    );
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
              _buildCabecalho(),
              const SizedBox(height: 24),
              if (_resultadoAmortizacao != null)
                _buildResultado()
              else if (_confirmandoResumo)
                _buildTelaResumo()
              else
                _buildFormulario(),
              const SizedBox(height: 20),
              _buildBotoes(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCabecalho() {
    String titulo = 'Registrar Pagamento';
    if (_confirmandoResumo) titulo = 'Confirme o Pagamento';
    if (_resultadoAmortizacao != null) titulo = 'Sucesso!';

    return Column(
      children: [
        Text(
          titulo,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          widget.clienteNome,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: Colors.cyan[300]),
        ),
        if (_resultadoAmortizacao == null && !_confirmandoResumo) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.green.shade900.withValues(alpha: 0.3),
              border: Border.all(color: Colors.green.shade700),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Text(
                  'Saldo Total Atual',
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
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          enabled: !_processando,
          decoration: InputDecoration(
            hintText: '0,00',
            prefixText: 'R\$ ',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onChanged: (value) {
            _aplicarMascaraMonetaria(value);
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
          constraints: const BoxConstraints(maxHeight: 180),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade700),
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
                              venda.descricao,
                              style: Theme.of(context).textTheme.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Vencimento: ${venda.dataVencimento.day}/${venda.dataVencimento.month}/${venda.dataVencimento.year}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'R\$ ${venda.saldoDevedor.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.bodyMedium,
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

  Widget _buildTelaResumo() {
    final valor =
        DecimalFormatter.parseDecimal(_controladorValor.text.trim()) ?? 0.0;
    final novoSaldoEstimado = widget.saldoTotal - valor;
    final creditoEstimado = novoSaldoEstimado.isNegative
        ? novoSaldoEstimado.abs()
        : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade900.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blueGrey.shade700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Icon(
              Icons.assignment_turned_in_outlined,
              color: Colors.cyan,
              size: 40,
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Confirme as informações abaixo:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ),
          const Divider(height: 24, color: Colors.grey),
          _buildItemResumo('Cliente:', widget.clienteNome),
          _buildItemResumo(
            'Valor Pago:',
            DecimalFormatter.formatCurrency(valor),
            valorDestacado: true,
          ),
          _buildItemResumo(
            'Saldo Anterior:',
            DecimalFormatter.formatCurrency(widget.saldoTotal),
          ),
          _buildItemResumo(
            'Novo Saldo Devedor:',
            DecimalFormatter.formatCurrency(
              novoSaldoEstimado.isNegative ? 0.0 : novoSaldoEstimado,
            ),
            corValor: Colors.green[300],
          ),
          if (creditoEstimado > 0)
            _buildItemResumo(
              'Crédito para o Cliente:',
              DecimalFormatter.formatCurrency(creditoEstimado),
              corValor: Colors.orange,
            ),
        ],
      ),
    );
  }

  Widget _buildItemResumo(
    String label,
    String valor, {
    bool valorDestacado = false,
    Color? corValor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          Text(
            valor,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: valorDestacado ? 16 : 14,
              color:
                  corValor ??
                  (valorDestacado ? Colors.cyan[300] : Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultado() {
    final valorPago = _valorResultado('valor_pago');
    final valorAmortizado = _valorResultado(
      'saldo_vendas_amortizado',
      alternativas: ['valor_amortizado'],
    );
    final creditoGerado = _valorResultado(
      'credito_gerado',
      alternativas: ['saldo_troco_credito'],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade900.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade800),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline, color: Colors.green, size: 48),
          const SizedBox(height: 12),
          const Text(
            'Pagamento Processado com Sucesso!',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text('Total Recebido: ${DecimalFormatter.formatCurrency(valorPago)}'),
          const SizedBox(height: 4),
          Text(
            'Aplicado nas Vendas: ${DecimalFormatter.formatCurrency(valorAmortizado)}',
          ),
          if (creditoGerado > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Crédito Gerado: ${DecimalFormatter.formatCurrency(creditoGerado)}',
              style: const TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBotoes(BuildContext context) {
    if (_resultadoAmortizacao != null) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Fechar'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _enviarReciboWhatsApp,
              icon: const Icon(Icons.share),
              label: const Text('WhatsApp'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    if (_confirmandoResumo) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _processando
                  ? null
                  : () => setState(() => _confirmandoResumo = false),
              child: const Text('Voltar e Editar'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: _processando ? null : _processarPagamento,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
              ),
              child: _processando
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Confirmar Registro',
                      style: TextStyle(color: Colors.white),
                    ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: _avancarParaResumo,
            child: const Text('Confirmar'),
          ),
        ),
      ],
    );
  }
}
