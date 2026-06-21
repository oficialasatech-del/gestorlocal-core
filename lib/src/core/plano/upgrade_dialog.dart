import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../utils/whatsapp_utils.dart';

/// Exibe um modal convidando o usuário a conhecer o plano Premium.
///
/// Não há botão de compra interno (conforme a estratégia de monetização):
/// apenas redireciona para o WhatsApp de vendas ou para a landing page,
/// onde o pagamento é feito via Pix. O desbloqueio acontece server-side.
Future<void> mostrarUpgradeDialog(
  BuildContext context, {
  required String titulo,
  required String descricao,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _UpgradeSheet(titulo: titulo, descricao: descricao),
  );
}

class _UpgradeSheet extends StatelessWidget {
  final String titulo;
  final String descricao;

  const _UpgradeSheet({required this.titulo, required this.descricao});

  Future<void> _abrirWhatsApp(BuildContext context) async {
    const mensagem =
        'Olá! Quero conhecer o plano Premium do Caderninho Digital. 📒';
    final url = WhatsAppUtils.gerarUrlWhatsApp(
      telefone: AppConfig.whatsappVendas,
      mensagem: mensagem,
    );
    await _abrirUrl(context, url);
  }

  Future<void> _abrirSite(BuildContext context) async {
    await _abrirUrl(context, AppConfig.siteVendas);
  }

  Future<void> _abrirUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (context.mounted) Navigator.of(context).pop();
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o link.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.workspace_premium_rounded,
                      color: theme.colorScheme.primary, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    titulo,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: const Color(0xFFF1F5F9),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              descricao,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 20),
            _beneficio('Clientes ilimitados'),
            _beneficio('Relatórios em PDF (contas a receber)'),
            _beneficio('Lembretes pelo WhatsApp'),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_offer_rounded,
                      color: Color(0xFF10B981), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${AppConfig.precoMensal}  ou  ${AppConfig.precoAnual}',
                      style: const TextStyle(
                        color: Color(0xFFF1F5F9),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Falar no WhatsApp'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.white,
              ),
              onPressed: () => _abrirWhatsApp(context),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Ver planos no site'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: theme.colorScheme.primary,
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              onPressed: () => _abrirSite(context),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Agora não',
                    style: TextStyle(color: Color(0xFF64748B))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _beneficio(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded,
              color: Color(0xFF10B981), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto,
                style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
