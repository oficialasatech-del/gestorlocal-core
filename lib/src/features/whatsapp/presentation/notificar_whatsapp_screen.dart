import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../loja/presentation/loja_controller.dart';
import '../../../core/utils/whatsapp_utils.dart';
import '../../auth/presentation/auth_controller.dart';

class NotificarWhatsAppScreen extends ConsumerWidget {
  const NotificarWhatsAppScreen({super.key});

  Future<void> _enviarLembrete(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> cliente,
    String comercianteNome,
    double saldoDevedor,
  ) async {
    final mensagem = WhatsAppUtils.formatarMensagemLembrete(
      comercianteNome: comercianteNome,
      clienteNome: cliente['nome'] as String,
      saldoDevedor: saldoDevedor,
    );

    final url = WhatsAppUtils.gerarUrlWhatsApp(
      telefone: cliente['telefone'] as String,
      mensagem: mensagem,
    );

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível abrir o WhatsApp.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final clientesAsync = ref.watch(clientesControllerProvider);
    final lojaAsync = ref.watch(lojaProfileProvider);

    final comercianteNome = lojaAsync.maybeWhen(
      data: (loja) => loja?.nome,
      orElse: () => null,
    ) ?? ref.watch(currentUserProvider)?.email ?? 'Seu comerciante';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificar WhatsApp'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: clientesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Erro ao carregar clientes: $error')),
          data: (clientes) {
            final clientesComSaldo = clientes.map((cliente) {
              final vendas = cliente['vendas'] as List? ?? [];
              final saldo = vendas.fold<double>(0.0, (acc, venda) => acc + (venda['saldo_devedor'] as num).toDouble());
              return {
                'cliente': cliente,
                'saldo': saldo,
              };
            }).where((item) => (item['saldo'] as double) > 0).toList();

            if (clientesComSaldo.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          color: theme.colorScheme.primary.withAlpha((0.3 * 255).round()), size: 72),
                      const SizedBox(height: 16),
                      const Text(
                        'Nenhum cliente com saldo em aberto no momento.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: clientesComSaldo.length,
              itemBuilder: (context, index) {
                final cliente = clientesComSaldo[index]['cliente'] as Map<String, dynamic>;
                final saldo = clientesComSaldo[index]['saldo'] as double;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cliente['nome'] as String,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          cliente['telefone'] as String,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Saldo em aberto: ${NumberFormat.simpleCurrency(locale: 'pt_BR').format(saldo)}',
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          icon: const Icon(Icons.message_rounded),
                          label: const Text('Enviar lembrete'),
                          onPressed: () => _enviarLembrete(
                            context,
                            ref,
                            cliente,
                            comercianteNome,
                            saldo,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
