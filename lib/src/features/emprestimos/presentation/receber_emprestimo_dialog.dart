import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'emprestimos_controller.dart';
import '../domain/emprestimo.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/utils/whatsapp_utils.dart';

/// Dialog de recebimento de um empréstimo, com três modalidades:
/// quitar total, pagar só os juros (rola +30d) ou juros + abatimento parcial.
class ReceberEmprestimoDialog extends ConsumerStatefulWidget {
  final Emprestimo emprestimo;
  final String clienteNome;
  final String clienteTelefone;

  const ReceberEmprestimoDialog({
    super.key,
    required this.emprestimo,
    required this.clienteNome,
    required this.clienteTelefone,
  });

  @override
  ConsumerState<ReceberEmprestimoDialog> createState() =>
      _ReceberEmprestimoDialogState();
}

class _ReceberEmprestimoDialogState
    extends ConsumerState<ReceberEmprestimoDialog> {
  final _abatimentoController = TextEditingController();

  TipoRecebimentoEmprestimo _tipo = TipoRecebimentoEmprestimo.total;
  bool _processando = false;
  String? _erro;
  Map<String, dynamic>? _resultado;

  @override
  void dispose() {
    _abatimentoController.dispose();
    super.dispose();
  }

  Emprestimo get _emp => widget.emprestimo;

  double get _abatimento =>
      DecimalFormatter.parseDecimal(_abatimentoController.text.trim()) ?? 0.0;

  /// Valor total que será recebido conforme a modalidade selecionada.
  double get _valorReceber {
    switch (_tipo) {
      case TipoRecebimentoEmprestimo.total:
        return _emp.totalAReceber;
      case TipoRecebimentoEmprestimo.juros:
        return _emp.jurosCicloAtual;
      case TipoRecebimentoEmprestimo.jurosAbatimento:
        return _emp.jurosCicloAtual + _abatimento;
    }
  }

  /// Principal restante estimado após o recebimento.
  double get _novoPrincipalEstimado {
    if (_tipo == TipoRecebimentoEmprestimo.total) return 0;
    if (_tipo == TipoRecebimentoEmprestimo.jurosAbatimento) {
      return (_emp.valorPrincipalAtual - _abatimento).clamp(0, double.infinity);
    }
    return _emp.valorPrincipalAtual;
  }

  String? _validar() {
    if (_tipo == TipoRecebimentoEmprestimo.jurosAbatimento) {
      if (_abatimento <= 0) {
        return 'Informe o valor a abater do principal.';
      }
      if (_abatimento > _emp.valorPrincipalAtual) {
        return 'O abatimento não pode ser maior que o principal em aberto.';
      }
    }
    return null;
  }

  Future<void> _processar() async {
    final erro = _validar();
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }

    setState(() {
      _processando = true;
      _erro = null;
    });

    try {
      final resultado =
          await ref.read(emprestimosControllerProvider.notifier).receberEmprestimo(
                emprestimoId: _emp.id,
                clienteId: _emp.clienteId,
                tipo: _tipo,
                valorAbatimentoPrincipal:
                    _tipo == TipoRecebimentoEmprestimo.jurosAbatimento
                        ? _abatimento
                        : 0,
              );

      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _processando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _processando = false;
          _erro = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  double _valorResultado(String chave) =>
      double.tryParse(_resultado?[chave]?.toString() ?? '') ?? 0.0;

  Future<void> _enviarRecibo() async {
    final comercianteNome = ref.read(lojaProfileProvider).maybeWhen(
              data: (loja) => loja?.nome,
              orElse: () => null,
            ) ??
        ref.read(currentUserProvider)?.email ??
        'Crédito Local';

    final tipo = _resultado?['tipo']?.toString() ?? 'total';
    final novoVencStr = _resultado?['data_vencimento']?.toString();
    final novoVenc = novoVencStr != null
        ? DateTime.tryParse(novoVencStr) ?? DateTime.now()
        : DateTime.now();
    final quitado = (_resultado?['status']?.toString() ?? '') == 'quitado';

    final mensagem = WhatsAppUtils.formatarMensagemReciboEmprestimo(
      comercianteNome: comercianteNome,
      clienteNome: widget.clienteNome,
      tipo: tipo,
      jurosPago: _valorResultado('juros_pago'),
      principalAbatido: _valorResultado('principal_abatido'),
      valorRecebido: _valorResultado('valor_recebido'),
      novoPrincipal: _valorResultado('principal_depois'),
      novoTotalAReceber: _valorResultado('novo_total_a_receber'),
      dataRecebimento: DateTime.now(),
      novoVencimento: novoVenc,
      quitado: quitado,
    );

    final url = WhatsAppUtils.gerarUrlWhatsApp(
      telefone: widget.clienteTelefone,
      mensagem: mensagem,
    );
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      setState(() => _erro = 'Não foi possível abrir o WhatsApp.');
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
              Text(
                _resultado != null ? 'Recebimento Registrado' : 'Receber Empréstimo',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                widget.clienteNome,
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(color: Colors.cyan[300]),
              ),
              const SizedBox(height: 20),
              if (_resultado != null)
                _buildResultado()
              else
                _buildFormulario(),
              if (_erro != null) ...[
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
                        child: Text(_erro!,
                            style: const TextStyle(
                                color: Colors.redAccent, fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _buildBotoes(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormulario() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Resumo do empréstimo
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blueGrey.shade900.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blueGrey.shade700),
          ),
          child: Column(
            children: [
              _linha('Valor em aberto:',
                  DecimalFormatter.formatCurrency(_emp.valorPrincipalAtual)),
              const SizedBox(height: 6),
              _linha(
                'Juros do ciclo (${_emp.percentualJuros.toStringAsFixed(0)}%):',
                DecimalFormatter.formatCurrency(_emp.jurosCicloAtual),
                cor: Colors.orange,
              ),
              const Divider(height: 18, color: Colors.grey),
              _linha(
                'Total a quitar:',
                DecimalFormatter.formatCurrency(_emp.totalAReceber),
                destaque: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Modalidade de recebimento',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        _opcao(
          tipo: TipoRecebimentoEmprestimo.total,
          titulo: 'Quitar Total',
          subtitulo:
              'Recebe ${DecimalFormatter.formatCurrency(_emp.totalAReceber)} e encerra o empréstimo.',
        ),
        _opcao(
          tipo: TipoRecebimentoEmprestimo.juros,
          titulo: 'Pagar só os Juros',
          subtitulo:
              'Recebe ${DecimalFormatter.formatCurrency(_emp.jurosCicloAtual)}. O valor em aberto renova por +30 dias.',
        ),
        _opcao(
          tipo: TipoRecebimentoEmprestimo.jurosAbatimento,
          titulo: 'Juros + Abater Principal',
          subtitulo:
              'Paga os juros e abate parte do valor emprestado. O restante renova por +30 dias.',
        ),
        if (_tipo == TipoRecebimentoEmprestimo.jurosAbatimento) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _abatimentoController,
            keyboardType: TextInputType.number,
            enabled: !_processando,
            decoration: InputDecoration(
              labelText: 'Valor a abater do principal (R\$)',
              hintText: '0,00',
              prefixText: 'R\$ ',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            inputFormatters: [_MoedaInputFormatter()],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                _linha('Total a receber agora:',
                    DecimalFormatter.formatCurrency(_valorReceber)),
                const SizedBox(height: 6),
                _linha(
                  'Novo valor em aberto:',
                  _novoPrincipalEstimado <= 0
                      ? '✓ QUITADO'
                      : DecimalFormatter.formatCurrency(_novoPrincipalEstimado),
                  cor: Colors.green,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultado() {
    final valorRecebido = _valorResultado('valor_recebido');
    final jurosPago = _valorResultado('juros_pago');
    final principalAbatido = _valorResultado('principal_abatido');
    final novoPrincipal = _valorResultado('principal_depois');
    final novoTotal = _valorResultado('novo_total_a_receber');
    final quitado = (_resultado?['status']?.toString() ?? '') == 'quitado';
    final novoVencStr = _resultado?['data_vencimento']?.toString();
    final novoVenc =
        novoVencStr != null ? DateTime.tryParse(novoVencStr) : null;
    final formatadorData = DateFormat('dd/MM/yyyy');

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
          Icon(quitado ? Icons.verified_rounded : Icons.check_circle_outline,
              color: Colors.green, size: 48),
          const SizedBox(height: 12),
          Text(
            quitado
                ? 'Empréstimo quitado!'
                : 'Recebimento registrado com sucesso!',
            style:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          _linha('Valor recebido:',
              DecimalFormatter.formatCurrency(valorRecebido)),
          if (jurosPago > 0) ...[
            const SizedBox(height: 6),
            _linha('Juros pagos:', DecimalFormatter.formatCurrency(jurosPago),
                cor: Colors.orange),
          ],
          if (principalAbatido > 0) ...[
            const SizedBox(height: 6),
            _linha('Abatido do principal:',
                DecimalFormatter.formatCurrency(principalAbatido)),
          ],
          if (!quitado) ...[
            const Divider(height: 18, color: Colors.grey),
            _linha('Novo valor em aberto:',
                DecimalFormatter.formatCurrency(novoPrincipal)),
            const SizedBox(height: 6),
            _linha('Próximo total a pagar:',
                DecimalFormatter.formatCurrency(novoTotal)),
            if (novoVenc != null) ...[
              const SizedBox(height: 6),
              _linha('Novo vencimento:', formatadorData.format(novoVenc),
                  cor: Colors.cyan),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildBotoes() {
    if (_resultado != null) {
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
              onPressed: _enviarRecibo,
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

    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: _processando ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: _processando ? null : _processar,
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700),
            child: _processando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Confirmar', style: TextStyle(color: Colors.white)),
          ),
        ),
      ],
    );
  }

  Widget _opcao({
    required TipoRecebimentoEmprestimo tipo,
    required String titulo,
    required String subtitulo,
  }) {
    final selecionado = _tipo == tipo;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: selecionado
          ? Colors.green.withValues(alpha: 0.12)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selecionado ? Colors.green : Colors.grey.shade700,
        ),
      ),
      child: RadioListTile<TipoRecebimentoEmprestimo>(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        value: tipo,
        groupValue: _tipo,
        onChanged: _processando
            ? null
            : (v) => setState(() {
                  _tipo = v!;
                  _erro = null;
                }),
        activeColor: Colors.green,
        title: Text(titulo,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitulo,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ),
    );
  }

  Widget _linha(String label, String valor, {Color? cor, bool destaque = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        Text(
          valor,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: destaque ? 16 : 13,
            color: cor ?? (destaque ? Colors.cyan[300] : Colors.white),
          ),
        ),
      ],
    );
  }
}

/// Máscara monetária (digita centavos da direita para a esquerda) para o
/// campo de abatimento. Produz texto com vírgula compatível com
/// `DecimalFormatter.parseDecimal`.
class _MoedaInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final valor = double.parse(digitsOnly) / 100;
    final texto = valor.toStringAsFixed(2).replaceAll('.', ',');
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}
