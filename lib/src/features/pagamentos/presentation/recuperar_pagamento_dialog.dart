import 'dart:math';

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
  final double saldoCredito;
  final List<VendaModel> vendasAbertas;

  const RecuperarPagamentoDialog({
    required this.clienteId,
    required this.clienteNome,
    required this.clienteTelefone,
    required this.saldoTotal,
    required this.saldoCredito,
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
  late bool _usarCredito;
  Map<String, dynamic>? _resultadoAmortizacao;
  String? _erroAtual;

  @override
  void initState() {
    super.initState();
    _usarCredito = widget.saldoCredito > 0;
  }

  @override
  void dispose() {
    _controladorValor.dispose();
    super.dispose();
  }

  double get _valorDinheiro =>
      DecimalFormatter.parseDecimal(_controladorValor.text.trim()) ?? 0.0;

  double get _creditoDisponivelParaUso => min(widget.saldoCredito, widget.saldoTotal);

  double get _creditoUsado => _usarCredito ? _creditoDisponivelParaUso : 0.0;

  double get _totalAmortizar => _valorDinheiro + _creditoUsado;

  void _avancarParaResumo() {
    if (_valorDinheiro < 0) {
      setState(() => _erroAtual = 'Valor inválido.');
      return;
    }

    if (_totalAmortizar <= 0) {
      setState(() =>
          _erroAtual = 'Informe um valor em dinheiro ou use o saldo positivo.');
      return;
    }

    setState(() {
      _erroAtual = null;
      _confirmandoResumo = true;
    });
  }

  Future<void> _processarPagamento() async {
    final valorDinheiro = _valorDinheiro;
    final valorCredito = _creditoUsado;

    setState(() {
      _processando = true;
      _erroAtual = null;
    });

    try {
      final resultado = await ref
          .read(pagamentosControllerProvider.notifier)
          .registrarPagamentoCascata(
            clienteId: widget.clienteId,
            valorDinheiro: valorDinheiro,
            valorCredito: valorCredito,
          );

      if (!mounted) return;

      if (resultado != null) {
        setState(() {
          _resultadoAmortizacao = resultado;
          _confirmandoResumo = false;
          _controladorValor.clear();
        });
      } else {
        setState(() =>
            _erroAtual = 'Pagamento não processado. Tente novamente.');
      }
    } catch (e) {
      if (mounted) {
        final mensagem = e.toString().replaceFirst('Exception: ', '');
        setState(() => _erroAtual = mensagem);
      }
    } finally {
      if (mounted) {
        setState(() => _processando = false);
      }
    }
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
      final valorPago = _valorResultado('valor_pago', alternativas: ['valor_dinheiro']);
      final creditoUtilizado = _valorResultado('credito_utilizado');
      final valorAmortizado = _valorResultado(
        'saldo_vendas_amortizado',
        alternativas: ['valor_amortizado', 'valor_amortizado_total'],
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
        comercianteNome: 'Caderninho Digital',
        clienteNome: widget.clienteNome,
        valorPago: valorPago,
        dataPagamento: DateTime.now(),
        saldoAnterior: saldoAnterior,
        saldoAtual: saldoAtual,
        valorAmortizado: valorAmortizado,
        creditoGerado: creditoGerado,
        creditoUtilizado: creditoUtilizado,
      );

      final url = WhatsAppUtils.gerarUrlWhatsApp(
        telefone: widget.clienteTelefone,
        mensagem: mensagem,
      );

      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        if (mounted) setState(() => _erroAtual = 'Não foi possível abrir o WhatsApp.');
      }
    } catch (e) {
      if (mounted) setState(() => _erroAtual = 'Erro ao enviar recibo: $e');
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
              if (_erroAtual != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade900.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade700),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Colors.redAccent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _erroAtual!,
                          style: const TextStyle(
                              color: Colors.redAccent, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
          'Valor em Dinheiro (R\$)',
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
        if (widget.saldoCredito > 0) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade900.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade700),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance_wallet, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Saldo positivo disponível: ${DecimalFormatter.formatCurrency(widget.saldoCredito)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar saldo positivo neste recebimento'),
                  subtitle: Text(
                    'Crédito a usar: ${DecimalFormatter.formatCurrency(_creditoUsado)}',
                  ),
                  value: _usarCredito,
                  onChanged: _processando
                      ? null
                      : (value) => setState(() => _usarCredito = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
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
    final valorDinheiro = _valorDinheiro;
    final creditoUsado = _creditoUsado;
    final totalAmortizar = _totalAmortizar;
    final novoSaldoEstimado = max(0.0, widget.saldoTotal - totalAmortizar);
    final creditoGerado = max(0.0, totalAmortizar - widget.saldoTotal);
    final saldoCreditoRestante = max(0.0, widget.saldoCredito - creditoUsado + creditoGerado);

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
            'Dinheiro Recebido:',
            DecimalFormatter.formatCurrency(valorDinheiro),
            valorDestacado: true,
          ),
          if (creditoUsado > 0)
            _buildItemResumo(
              'Crédito Utilizado:',
              DecimalFormatter.formatCurrency(creditoUsado),
              corValor: Colors.orange,
            ),
          _buildItemResumo(
            'Total a Abater:',
            DecimalFormatter.formatCurrency(totalAmortizar),
            valorDestacado: true,
          ),
          _buildItemResumo(
            'Saldo Anterior:',
            DecimalFormatter.formatCurrency(widget.saldoTotal),
          ),
          _buildItemResumo(
            'Novo Saldo Devedor:',
            DecimalFormatter.formatCurrency(novoSaldoEstimado),
            corValor: Colors.green[300],
          ),
          if (saldoCreditoRestante > 0)
            _buildItemResumo(
              'Saldo Positivo Restante:',
              DecimalFormatter.formatCurrency(saldoCreditoRestante),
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
    final valorPago = _valorResultado('valor_pago', alternativas: ['valor_dinheiro']);
    final creditoUtilizado = _valorResultado('credito_utilizado');
    final valorAmortizado = _valorResultado(
      'saldo_vendas_amortizado',
      alternativas: ['valor_amortizado', 'valor_amortizado_total'],
    );
    final creditoGerado = _valorResultado(
      'credito_gerado',
      alternativas: ['saldo_troco_credito'],
    );
    final novoSaldoCredito = _valorResultado('novo_saldo_credito');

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
          Text('Dinheiro Recebido: ${DecimalFormatter.formatCurrency(valorPago)}'),
          if (creditoUtilizado > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Crédito Utilizado: ${DecimalFormatter.formatCurrency(creditoUtilizado)}',
              style: const TextStyle(color: Colors.orange),
            ),
          ],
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
          if (novoSaldoCredito > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Saldo Positivo Atual: ${DecimalFormatter.formatCurrency(novoSaldoCredito)}',
              style: const TextStyle(color: Colors.orange),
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
