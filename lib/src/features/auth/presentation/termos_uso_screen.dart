import 'package:flutter/material.dart';

class TermosUsoScreen extends StatelessWidget {
  const TermosUsoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Termos de Uso'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Termos de Uso', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('Última atualização: junho de 2026',
              style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          _secao(theme, '1. Aceitação dos Termos',
              'Ao criar uma conta ou utilizar o Caderninho Digital, você '
              'concorda com estes Termos de Uso e com nossa Política de '
              'Privacidade. Se não concordar, não utilize o aplicativo.'),
          _secao(theme, '2. Descrição do Serviço',
              'O Caderninho Digital é um aplicativo de gestão de crédito e '
              'fiado voltado a microcomerciantess e pequenos negócios. Permite '
              'cadastrar clientes, registrar vendas fiadas, controlar '
              'pagamentos em cascata e gerenciar empréstimos.\n\n'
              'O serviço é fornecido "no estado em que se encontra" (as-is). '
              'Não garantimos disponibilidade ininterrupta, mas nos '
              'empenhamos em manter o serviço estável.'),
          _secao(theme, '3. Cadastro e Responsabilidades',
              'Para usar o aplicativo você deve:\n\n'
              '• Ter pelo menos 18 anos;\n'
              '• Fornecer informações verdadeiras no cadastro;\n'
              '• Manter a confidencialidade da sua senha;\n'
              '• Notificar-nos imediatamente sobre acesso não autorizado.\n\n'
              'Você é responsável por todas as atividades realizadas na sua '
              'conta.'),
          _secao(theme, '4. Uso Aceitável',
              'É proibido utilizar o Caderninho Digital para:\n\n'
              '• Atividades ilegais ou que violem direitos de terceiros;\n'
              '• Registrar dados de clientes sem o devido consentimento;\n'
              '• Tentar acessar dados de outros usuários;\n'
              '• Realizar engenharia reversa, descompilar ou modificar o app;\n'
              '• Usar o serviço para cobranças abusivas ou práticas de agiotagem.'),
          _secao(theme, '5. Dados dos Clientes',
              'Você reconhece que é o controlador dos dados pessoais dos '
              'clientes que cadastrar no aplicativo, conforme a LGPD. '
              'O Caderninho Digital não se responsabiliza pelo uso indevido '
              'dessas informações por parte do usuário.\n\n'
              'Ao utilizar o recurso de notificação via WhatsApp, você declara '
              'ter autorização do seu cliente para o envio das mensagens.'),
          _secao(theme, '6. Planos e Pagamento',
              'O Caderninho Digital pode oferecer planos gratuitos e pagos. '
              'As condições de cada plano (recursos, limites, preços) serão '
              'informadas no momento da contratação. As assinaturas do plano '
              'Premium são contratadas fora da loja de aplicativos, por meio '
              'dos canais oficiais da AsaTech (site e WhatsApp), com pagamento '
              'via Pix. O desbloqueio dos recursos premium ocorre após a '
              'confirmação do pagamento.'),
          _secao(theme, '7. Propriedade Intelectual',
              'Todo o conteúdo do aplicativo — código-fonte, design, textos '
              'e marca — é propriedade de AsaTech. É vedada a reprodução, '
              'distribuição ou uso comercial sem autorização prévia e por '
              'escrito.'),
          _secao(theme, '8. Limitação de Responsabilidade',
              'Na extensão permitida por lei, AsaTech não se responsabiliza '
              'por:\n\n'
              '• Perdas financeiras decorrentes de erros nos registros;\n'
              '• Danos causados por uso indevido do aplicativo;\n'
              '• Indisponibilidade temporária do serviço;\n'
              '• Perda de dados causada por terceiros (ex.: falha de '
              'dispositivo do usuário).'),
          _secao(theme, '9. Suspensão e Cancelamento',
              'Podemos suspender ou encerrar sua conta, sem aviso prévio, '
              'em caso de violação destes Termos. Você pode cancelar sua '
              'conta a qualquer momento pela opção "Excluir minha conta" '
              'no aplicativo (Loja → Zona de Perigo).'),
          _secao(theme, '10. Alterações nos Termos',
              'Podemos atualizar estes Termos periodicamente. Notificaremos '
              'sobre mudanças relevantes pelo aplicativo. O uso continuado '
              'após a notificação constitui aceitação das novas condições.'),
          _secao(theme, '11. Lei Aplicável e Foro',
              'Estes Termos são regidos pela legislação brasileira. Fica '
              'eleito o foro da Comarca de domicílio do usuário para '
              'dirimir eventuais controvérsias, salvo disposição legal '
              'em contrário.'),
          _secao(theme, '12. Contato',
              'Dúvidas sobre estes Termos de Uso podem ser enviadas para:\n\n'
              'E-mail: oficialasatech@gmail.com'),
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
