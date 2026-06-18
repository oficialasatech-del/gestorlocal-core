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
          Text('Última atualização: junho de 2026',
              style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          _secao(theme, '1. Identificação do Controlador',
              'O aplicativo Caderninho Digital é desenvolvido e operado por '
              'AsaTech (e-mail: oficialasatech@gmail.com). Neste documento, '
              '"nós" refere-se ao desenvolvedor, e "você" refere-se ao '
              'comerciante usuário do serviço.'),
          _secao(theme, '2. Dados que coletamos',
              'Para o funcionamento do aplicativo, coletamos e armazenamos:\n\n'
              '• Seu endereço de e-mail (autenticação e comunicação);\n'
              '• Nome do seu estabelecimento, telefone e endereço da loja;\n'
              '• Dados dos seus clientes inseridos por você: nome, telefone, '
              'endereço e e-mail;\n'
              '• Registros financeiros: valores de vendas fiadas, pagamentos, '
              'saldos devedores e empréstimos dos seus clientes.'),
          _secao(theme, '3. Base legal para o tratamento (LGPD)',
              'O tratamento dos seus dados é fundamentado nas seguintes bases '
              'legais previstas na Lei 13.709/2018 (LGPD):\n\n'
              '• Execução de contrato: para fornecer as funcionalidades do '
              'aplicativo conforme os Termos de Uso aceitos;\n'
              '• Legítimo interesse: para manter a segurança e o correto '
              'funcionamento do serviço;\n'
              '• Consentimento: para comunicações opcionais.'),
          _secao(theme, '4. Finalidade do tratamento',
              'Os dados coletados são usados exclusivamente para:\n\n'
              '• Permitir que você gerencie suas contas de fiado e empréstimos;\n'
              '• Calcular saldos e processar pagamentos dentro do app;\n'
              '• Enviar notificações via WhatsApp quando você solicitar;\n'
              '• Garantir a segurança e autenticidade do acesso à sua conta.\n\n'
              'Não usamos seus dados para publicidade, nem os vendemos ou '
              'compartilhamos com terceiros para fins comerciais.'),
          _secao(theme, '5. Você como controlador dos dados dos seus clientes',
              'Ao cadastrar clientes no aplicativo, você atua como controlador '
              'dos dados pessoais desses clientes, conforme a LGPD. É sua '
              'responsabilidade:\n\n'
              '• Obter o consentimento dos seus clientes para o registro;\n'
              '• Informá-los sobre o uso dos dados;\n'
              '• Atender eventuais pedidos de acesso, correção ou exclusão '
              'desses dados.\n\n'
              'O Caderninho Digital atua apenas como operador técnico no '
              'armazenamento dessas informações.'),
          _secao(theme, '6. Compartilhamento de dados',
              'Seus dados são armazenados na plataforma Supabase '
              '(supabase.com), que atua como suboperador. O Supabase utiliza '
              'infraestrutura segura e está em conformidade com as práticas '
              'de proteção de dados. Não realizamos nenhum outro '
              'compartilhamento de dados com terceiros.'),
          _secao(theme, '7. Armazenamento e segurança',
              'Todos os dados trafegam criptografados via HTTPS/TLS. O acesso '
              'ao banco de dados é protegido por políticas de segurança em '
              'nível de linha (Row Level Security), garantindo que cada '
              'comerciante acesse apenas os próprios dados.\n\n'
              'Recomendamos que você utilize uma senha forte e não a '
              'compartilhe com terceiros.'),
          _secao(theme, '8. Retenção de dados',
              'Seus dados são mantidos enquanto sua conta estiver ativa. '
              'Ao solicitar a exclusão da conta pelo próprio aplicativo, '
              'todos os dados associados (clientes, vendas, pagamentos, '
              'empréstimos e dados da loja) são removidos permanentemente '
              'de forma imediata e irreversível.'),
          _secao(theme, '9. Seus direitos como titular (LGPD, art. 18)',
              'Você tem o direito de:\n\n'
              '• Confirmar a existência e acessar seus dados;\n'
              '• Corrigir dados incompletos, inexatos ou desatualizados;\n'
              '• Solicitar a anonimização, bloqueio ou eliminação dos dados;\n'
              '• Portabilidade dos dados a outro serviço;\n'
              '• Revogar o consentimento a qualquer momento;\n'
              '• Solicitar a exclusão completa da conta diretamente no app '
              '(Loja → Zona de Perigo → Excluir minha conta).\n\n'
              'Para demais solicitações, entre em contato pelo e-mail '
              'oficialasatech@gmail.com.'),
          _secao(theme, '10. Alterações nesta política',
              'Podemos atualizar esta Política de Privacidade periodicamente. '
              'Em caso de alterações relevantes, notificaremos pelo aplicativo. '
              'O uso continuado do serviço após a notificação implica aceitação '
              'das novas condições.'),
          _secao(theme, '11. Contato e encarregado (DPO)',
              'Dúvidas, solicitações ou reclamações relacionadas à privacidade '
              'e ao tratamento de dados podem ser enviadas para:\n\n'
              'E-mail: oficialasatech@gmail.com\n\n'
              'Você também pode registrar reclamações junto à Autoridade '
              'Nacional de Proteção de Dados (ANPD): gov.br/anpd'),
          const SizedBox(height: 32),
          Center(
            child: Text(
              '© 2026 AsaTech — Caderninho Digital.\nTodos os direitos reservados.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: const Color(0xFF64748B)),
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
          Text(corpo,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.6)),
        ],
      ),
    );
  }
}
