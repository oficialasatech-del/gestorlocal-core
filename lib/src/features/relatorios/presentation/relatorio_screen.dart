import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../../core/plano/plano_provider.dart';
import '../../../core/plano/upgrade_dialog.dart';
import '../data/relatorio_repository.dart';
import '../domain/relatorio_data.dart';
import 'relatorio_pdf_service.dart';

class RelatorioScreen extends ConsumerStatefulWidget {
  const RelatorioScreen({super.key});

  @override
  ConsumerState<RelatorioScreen> createState() => _RelatorioScreenState();
}

class _RelatorioScreenState extends ConsumerState<RelatorioScreen> {
  FiltroRelatorio _filtro = FiltroRelatorio.mensal;
  bool _gerando = false;

  /// Bloqueia recursos premium para o plano gratuito, exibindo o convite de upgrade.
  /// Retorna `true` se o usuário pode prosseguir (premium).
  Future<bool> _garantirPremium() async {
    if (ref.read(isPremiumProvider)) return true;
    await mostrarUpgradeDialog(
      context,
      titulo: 'Relatórios em PDF são Premium',
      descricao:
          'Os relatórios de contas a receber em PDF fazem parte do plano Premium. '
          'Faça upgrade para gerar, compartilhar e imprimir seus relatórios.',
    );
    return false;
  }

  Future<void> _gerarECompartilhar() async {
    if (!await _garantirPremium()) return;
    setState(() => _gerando = true);
    try {
      final nomeLoja = ref.read(lojaProfileProvider).maybeWhen(
            data: (loja) => loja?.nome ?? 'Caderninho Digital',
            orElse: () => 'Caderninho Digital',
          );

      final dados = await ref.read(relatorioRepositoryProvider).gerarRelatorio(
            nomeLoja: nomeLoja,
            filtro: _filtro,
          );

      if (!mounted) return;

      if (dados.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nenhuma conta em aberto no período selecionado.'),
          ),
        );
        return;
      }

      await RelatorioPdfService.compartilhar(dados);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao gerar relatório: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  Future<void> _gerarEImprimir() async {
    if (!await _garantirPremium()) return;
    setState(() => _gerando = true);
    try {
      final nomeLoja = ref.read(lojaProfileProvider).maybeWhen(
            data: (loja) => loja?.nome ?? 'Caderninho Digital',
            orElse: () => 'Caderninho Digital',
          );

      final dados = await ref.read(relatorioRepositoryProvider).gerarRelatorio(
            nomeLoja: nomeLoja,
            filtro: _filtro,
          );

      if (!mounted) return;

      await RelatorioPdfService.imprimir(dados);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao gerar relatório: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Relatório PDF'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Contas a Receber', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Gera um relatório em PDF com fiados e empréstimos em aberto no período selecionado. Vencidos são destacados em vermelho.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 32),

              // Filtro de período
              Text(
                'Período',
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: FiltroRelatorio.values.map((f) {
                  final selecionado = _filtro == f;
                  return ChoiceChip(
                    label: Text(f.label),
                    selected: selecionado,
                    onSelected: (_) => setState(() => _filtro = f),
                    selectedColor: theme.colorScheme.primary,
                    labelStyle: TextStyle(
                      color: selecionado ? Colors.white : const Color(0xFF94A3B8),
                      fontWeight: selecionado
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    backgroundColor: const Color(0xFF1E293B),
                    side: BorderSide(
                      color: selecionado
                          ? theme.colorScheme.primary
                          : const Color(0xFF334155),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),

              // Info do que será incluído
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'O relatório incluirá:',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: const Color(0xFFF1F5F9),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _infoItem(
                        Icons.receipt_long_rounded,
                        'Fiados em aberto criados nos ${_filtro.label.toLowerCase()}'),
                    _infoItem(
                        Icons.account_balance_rounded,
                        'Empréstimos em aberto criados nos ${_filtro.label.toLowerCase()}'),
                    _infoItem(
                        Icons.warning_amber_rounded,
                        'Itens vencidos destacados em vermelho'),
                    _infoItem(
                        Icons.summarize_rounded,
                        'Totais consolidados por categoria'),
                  ],
                ),
              ),

              const Spacer(),

              // Botões
              ElevatedButton.icon(
                icon: _gerando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.share_rounded),
                label: Text(_gerando ? 'Gerando...' : 'Gerar e Compartilhar'),
                onPressed: _gerando ? null : _gerarECompartilhar,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.print_rounded),
                label: const Text('Visualizar / Imprimir'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  foregroundColor: theme.colorScheme.primary,
                  side: BorderSide(color: theme.colorScheme.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _gerando ? null : _gerarEImprimir,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoItem(IconData icon, String texto) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF10B981)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
