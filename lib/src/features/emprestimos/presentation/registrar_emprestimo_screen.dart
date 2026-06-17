import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'emprestimos_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../../core/utils/decimal_formatter.dart';
import '../../../core/utils/whatsapp_utils.dart';
import '../../../core/formatters/currency_input_formatter.dart';

/// Tela dedicada ao lançamento de um empréstimo.
/// Diferente do fiado: sem parcelamento e com juros obrigatório.
class RegistrarEmprestimoScreen extends ConsumerStatefulWidget {
  final String clienteId;
  final String clienteNome;
  final String clienteTelefone;

  const RegistrarEmprestimoScreen({
    super.key,
    required this.clienteId,
    required this.clienteNome,
    required this.clienteTelefone,
  });

  @override
  ConsumerState<RegistrarEmprestimoScreen> createState() =>
      _RegistrarEmprestimoScreenState();
}

class _RegistrarEmprestimoScreenState
    extends ConsumerState<RegistrarEmprestimoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descricaoController = TextEditingController();
  final _valorController = TextEditingController();
  final _jurosController = TextEditingController();

  DateTime _dataVencimento = DateTime.now().add(const Duration(days: 30));
  bool _salvando = false;

  @override
  void dispose() {
    _descricaoController.dispose();
    _valorController.dispose();
    _jurosController.dispose();
    super.dispose();
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;

    final principal =
        DecimalFormatter.parseDecimal(_valorController.text.trim()) ?? 0.0;
    final juros = double.tryParse(_jurosController.text.trim()) ?? 0.0;
    final jurosCiclo = principal * (juros / 100);
    final total = principal + jurosCiclo;

    setState(() => _salvando = true);

    try {
      final resultado =
          await ref.read(emprestimosControllerProvider.notifier).lancarEmprestimo(
                clienteId: widget.clienteId,
                descricao: _descricaoController.text.trim(),
                valorPrincipal: principal,
                percentualJuros: juros,
                dataVencimento: _dataVencimento,
              );

      if (!mounted) return;
      setState(() => _salvando = false);

      if (resultado != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Empréstimo registrado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );

        final enviarWhatsApp = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Notificar cliente'),
                content: const Text(
                    'Deseja enviar a confirmação do empréstimo pelo WhatsApp?'),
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
            ) ??
            false;

        if (mounted && enviarWhatsApp) {
          await _notificarPorWhatsApp(
            descricao: _descricaoController.text.trim(),
            principal: principal,
            juros: juros,
            jurosCiclo: jurosCiclo,
            total: total,
          );
        }

        if (mounted) Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao registrar empréstimo.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        final mensagem = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $mensagem')),
        );
      }
    }
  }

  Future<void> _notificarPorWhatsApp({
    required String descricao,
    required double principal,
    required double juros,
    required double jurosCiclo,
    required double total,
  }) async {
    final comercianteNome = ref.read(lojaProfileProvider).maybeWhen(
              data: (loja) => loja?.nome,
              orElse: () => null,
            ) ??
        ref.read(currentUserProvider)?.email ??
        'Seu comerciante';

    final mensagem = WhatsAppUtils.formatarMensagemEmprestimo(
      comercianteNome: comercianteNome,
      clienteNome: widget.clienteNome,
      descricao: descricao,
      valorPrincipal: principal,
      percentualJuros: juros,
      jurosCiclo: jurosCiclo,
      totalAReceber: total,
      vencimento: _dataVencimento,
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
          backgroundColor: Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorData = DateFormat('dd/MM/yyyy');

    final principal =
        DecimalFormatter.parseDecimal(_valorController.text.trim()) ?? 0.0;
    final jurosPct = double.tryParse(_jurosController.text.trim()) ?? 0.0;
    final jurosCiclo = principal * (jurosPct / 100);
    final total = principal + jurosCiclo;

    return Scaffold(
      appBar: AppBar(title: const Text('Lançar Empréstimo')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card do cliente
                Card(
                  elevation: 0,
                  color: theme.colorScheme.primaryContainer
                      .withAlpha((0.2 * 255).round()),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: theme.colorScheme.primaryContainer
                          .withAlpha((0.5 * 255).round()),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          child: const Icon(Icons.handshake_outlined),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.clienteNome,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                widget.clienteTelefone,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: theme.hintColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                TextFormField(
                  controller: _descricaoController,
                  decoration: const InputDecoration(
                    labelText: 'Referência do Empréstimo',
                    hintText: 'Ex.: Empréstimo pessoal',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Insira uma referência'
                      : null,
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _valorController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Valor Emprestado (R\$)',
                    prefixIcon: Icon(Icons.attach_money_rounded),
                  ),
                  validator: (v) => v == null || v.isEmpty || v == '0,00'
                      ? 'Insira o valor'
                      : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _jurosController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Juros (%)',
                    prefixIcon: Icon(Icons.trending_up),
                    suffixText: '%',
                    helperText: 'Aplicado a cada ciclo de 30 dias',
                  ),
                  validator: (v) {
                    final j = double.tryParse((v ?? '').trim()) ?? 0;
                    if (j <= 0) return 'Informe os juros';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 24),

                // Resumo dinâmico
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    children: [
                      _linhaResumo(
                        'Valor emprestado:',
                        DecimalFormatter.formatCurrency(principal),
                      ),
                      const SizedBox(height: 8),
                      _linhaResumo(
                        'Juros do ciclo ($jurosPct%):',
                        '+ ${DecimalFormatter.formatCurrency(jurosCiclo)}',
                        cor: Colors.orange,
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total a receber:',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            DecimalFormatter.formatCurrency(total),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Vencimento
                InkWell(
                  onTap: () async {
                    final data = await showDatePicker(
                      context: context,
                      initialDate: _dataVencimento,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (data != null) {
                      setState(() => _dataVencimento = data);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.dividerColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today_rounded,
                                color: theme.colorScheme.primary),
                            const SizedBox(width: 12),
                            const Text('Vencimento'),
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
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Registrar Empréstimo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linhaResumo(String label, String valor, {Color? cor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: cor ?? Colors.grey)),
        Text(
          valor,
          style: TextStyle(fontWeight: FontWeight.bold, color: cor),
        ),
      ],
    );
  }
}
