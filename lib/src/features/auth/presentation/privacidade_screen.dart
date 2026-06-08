import 'package:flutter/material.dart';

class PrivacidadeScreen extends StatelessWidget {
  const PrivacidadeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Política de Privacidade'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Política de Privacidade', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('Última atualização: junho de 2025', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          _secao(theme, '1. Quem somos',
              'O Crédito Local é um aplicativo de gestão de fiado e crédito para '
              'microcomerciantesMicro. Neste documento, "nós" refere-se ao '
              'desenvolvedor do aplicativo, e "você" refere-se ao comerciante '
              'usuário do serviço.'),
          _secao(theme, '2. Dados que coletamos',
              'Para o funcionamento do aplicativo, coletamos e armazenamos:\n\n'
              '• Seu endereço de e-mail (usado para autenticação);\n'
              '• Nome da sua loja ou estabelecimento;\n'
              '• Dados dos seus clientes: nome, telefone, endereço e e-mail '
              '(inseridos por você);\n'
              '• Registros financeiros: valores de vendas, pagamentos e saldos '
              'devedores dos seus clientes.'),
          _secao(theme, '3. Como usamos os dados',
              'Os dados coletados são usados exclusivamente para:\n\n'
              '• Permitir que você gerencie suas contas de fiado;\n'
              '• Calcular saldos e processar pagamentos dentro do app;\n'
              '• Enviar notificações via WhatsApp quando solicitado por você.\n\n'
              'Não compartilhamos seus dados com terceiros para fins comerciais '
              'ou publicitários.'),
          _secao(theme, '4. Armazenamento e segurança',
              'Todos os dados são armazenados na plataforma Supabase, com servidores '
              'localizados em data centers seguros. As comunicações entre o '
              'aplicativo e o servidor são criptografadas via HTTPS/TLS.'),
          _secao(theme, '5. Seus direitos',
              'Você tem o direito de:\n\n'
              '• Acessar todos os dados que armazenamos sobre você;\n'
              '• Corrigir ou atualizar suas informações;\n'
              '• Solicitar a exclusão da sua conta e de todos os dados associados;\n'
              '• Exportar seus dados a qualquer momento.\n\n'
              'Para exercer qualquer desses direitos, entre em contato conosco.'),
          _secao(theme, '6. Dados dos seus clientes',
              'Você é o controlador dos dados pessoais dos seus clientes '
              'cadastrados no aplicativo. É sua responsabilidade obter o '
              'consentimento adequado dos seus clientes para o registro e uso '
              'dessas informações.'),
          _secao(theme, '7. Retenção de dados',
              'Mantemos seus dados enquanto sua conta estiver ativa. Ao solicitar '
              'a exclusão da conta, todos os dados associados serão removidos '
              'permanentemente em até 30 dias.'),
          _secao(theme, '8. Contato',
              'Em caso de dúvidas sobre esta política ou sobre o tratamento dos '
              'seus dados, entre em contato pelo e-mail do suporte do aplicativo.'),
          const SizedBox(height: 32),
          Center(
            child: Text(
              '© 2025 Crédito Local. Todos os direitos reservados.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF64748B),
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _secao(ThemeData theme, String titulo, String corpo) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo,
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 16)),
          const SizedBox(height: 8),
          Text(corpo, style: theme.textTheme.bodyMedium?.copyWith(height: 1.6)),
        ],
      ),
    );
  }
}
