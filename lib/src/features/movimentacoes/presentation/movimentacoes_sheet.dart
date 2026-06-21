import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/movimentacao_repository.dart';
import '../domain/movimentacao.dart';

/// Abre o histórico de movimentações de uma dívida (fiado ou empréstimo).
Future<void> mostrarMovimentacoes(
  BuildContext context, {
  required String titulo,
  required String origem,
  required String subtitulo,
  required bool isEmprestimo,
  required String dividaId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _MovimentacoesSheet(
      titulo: titulo,
      origem: origem,
      subtitulo: subtitulo,
      isEmprestimo: isEmprestimo,
      dividaId: dividaId,
    ),
  );
}

class _MovimentacoesSheet extends ConsumerWidget {
  final String titulo;
  final String origem;
  final String subtitulo;
  final bool isEmprestimo;
  final String dividaId;

  const _MovimentacoesSheet({
    required this.titulo,
    required this.origem,
    required this.subtitulo,
    required this.isEmprestimo,
    required this.dividaId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = isEmprestimo
        ? ref.watch(movimentacoesEmprestimoProvider(dividaId))
        : ref.watch(movimentacoesVendaProvider(dividaId));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              titulo,
              style: theme.textTheme.titleLarge?.copyWith(
                color: const Color(0xFFF1F5F9),
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(origem,
                      style: const TextStyle(
                          color: Color(0xFFF1F5F9),
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(subtitulo,
                      style: const TextStyle(
                          color: Color(0xFF94A3B8), fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text('Movimentações',
                style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Divider(color: Color(0xFF1E293B), height: 1),
            const SizedBox(height: 8),
            Flexible(
              child: async.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Text('Erro ao carregar movimentações: $e',
                      style: const TextStyle(color: Color(0xFFEF4444))),
                ),
                data: (movs) {
                  if (movs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.history_rounded,
                                color: Color(0xFF334155), size: 56),
                            SizedBox(height: 12),
                            Text('Nenhuma movimentação ainda.',
                                style: TextStyle(color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: movs.length,
                    separatorBuilder: (_, _) =>
                        const Divider(color: Color(0xFF1E293B), height: 16),
                    itemBuilder: (_, i) => _linha(movs[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linha(Movimentacao m) {
    final moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final data = DateFormat('dd/MM/yyyy').format(m.data);
    final isLancamento = m.titulo == 'Empréstimo lançado';
    final cor = isLancamento ? const Color(0xFFFB923C) : const Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isLancamento
                  ? Icons.north_east_rounded
                  : Icons.south_west_rounded,
              color: cor,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.titulo,
                    style: const TextStyle(
                        color: Color(0xFFF1F5F9),
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(data,
                    style:
                        const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                if (m.juros > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('Juros: ${moeda.format(m.juros)}',
                        style: const TextStyle(
                            color: Color(0xFFFB923C), fontSize: 12)),
                  ),
                if (m.saldoApos != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('Saldo após: ${moeda.format(m.saldoApos)}',
                        style: const TextStyle(
                            color: Color(0xFF94A3B8), fontSize: 12)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!isLancamento)
            Text(
              '+ ${moeda.format(m.valorEntrou)}',
              style: const TextStyle(
                  color: Color(0xFF10B981),
                  fontSize: 16,
                  fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}
