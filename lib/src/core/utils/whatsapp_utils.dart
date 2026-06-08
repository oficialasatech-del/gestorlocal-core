import 'package:intl/intl.dart';

/// Classe utilitária para gerar comprovantes e links de redirecionamento para o WhatsApp do cliente.
class WhatsAppUtils {
  /// Limpa a string do telefone mantendo apenas números.
  /// Se o número não possuir DDI (55), adiciona o DDI do Brasil automaticamente.
  static String formatarTelefone(String telefone) {
    String apenasNumeros = telefone.replaceAll(RegExp(r'\D'), '');

    if (apenasNumeros.isEmpty) return '';

    // Se o número não começar com 55 (Brasil) e tiver tamanho de celular brasileiro (10 ou 11 dígitos)
    if (!apenasNumeros.startsWith('55') &&
        (apenasNumeros.length == 10 || apenasNumeros.length == 11)) {
      apenasNumeros = '55$apenasNumeros';
    }

    return apenasNumeros;
  }

  /// Gera a URL para redirecionar o usuário para o WhatsApp com uma mensagem.
  static String gerarUrlWhatsApp({
    required String telefone,
    required String mensagem,
  }) {
    final numeroFormatado = formatarTelefone(telefone);
    final mensagemEncoded = Uri.encodeComponent(mensagem);
    return 'https://wa.me/$numeroFormatado?text=$mensagemEncoded';
  }

  /// Constrói uma mensagem formatada de comprovante de venda fiada.
  static String formatarMensagemVenda({
    required String comercianteNome,
    required String clienteNome,
    required String descricao,
    required double valor,
    required DateTime vencimento,
  }) {
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy');

    return '''
Olá, $clienteNome! 🏪 *Comprovante de Compra - $comercianteNome*

Registramos uma nova compra em seu caderninho de fiado:

📝 *Produto/Serviço:* $descricao
💰 *Valor:* ${formatadorMoeda.format(valor)}
📅 *Data de Vencimento:* ${formatadorData.format(vencimento)}

Obrigado pela preferência e confiança! Se tiver qualquer dúvida, estamos à disposição.
''';
  }

  /// Constrói uma mensagem de lembrete de saldo em aberto.
  static String formatarMensagemLembrete({
    required String comercianteNome,
    required String clienteNome,
    required double saldoDevedor,
  }) {
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');

    return '''
Olá, $clienteNome! 🏪 *Lembrete de Pagamento - $comercianteNome*

Verificamos que você ainda possui um saldo em aberto de *${formatadorMoeda.format(saldoDevedor)}*.

Por favor, faça o pagamento assim que possível para manter seu caderninho em dia.

Qualquer dúvida estamos à disposição. Obrigado pela preferência!
''';
  }

  /// Constrói uma mensagem formatada de comprovante de pagamento com amortizações em cascata.
  static String formatarMensagemPagamento({
    required String comercianteNome,
    required String clienteNome,
    required double valorPago,
    required double saldoRestante,
    double creditoGerado = 0,
    required List<Map<String, dynamic>> amortizacoes,
  }) {
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');

    StringBuffer buffer = StringBuffer();
    buffer.writeln(
      'Olá, $clienteNome! 💸 *Comprovante de Pagamento - $comercianteNome*',
    );
    buffer.writeln();
    buffer.writeln(
      'Recebemos o seu pagamento de *${formatadorMoeda.format(valorPago)}* e já aplicamos no seu saldo devedor!',
    );
    buffer.writeln();
    buffer.writeln('📌 *Contas Abatidas:*');

    for (var a in amortizacoes) {
      final desc = a['descricao_venda'] ?? 'Compra';
      final valorAbatido = a['valor_amortizado'] as num;
      buffer.writeln(
        '• $desc: Abatido ${formatadorMoeda.format(valorAbatido)}',
      );
    }

    buffer.writeln();
    if (creditoGerado > 0) {
      buffer.writeln(
        '💰 *O valor excedente de ${formatadorMoeda.format(creditoGerado)} virou crédito para sua próxima compra.*',
      );
    } else if (saldoRestante <= 0) {
      buffer.writeln(
        '🎉 *Excelente! Suas contas foram totalmente quitadas! Seu saldo devedor atual é R\$ 0,00.*',
      );
    } else {
      buffer.writeln(
        '📉 *Seu saldo devedor restante atual é:* *${formatadorMoeda.format(saldoRestante)}*',
      );
    }

    buffer.writeln();
    buffer.writeln('Qualquer dúvida estamos por aqui. Obrigado pelo acerto!');

    return buffer.toString();
  }

  /// Constrói uma mensagem de recibo de pagamento formal.
  static String formatarMensagemReciboPagamento({
    required String comercianteNome,
    required String clienteNome,
    required double valorPago,
    required DateTime dataPagamento,
    required double saldoAnterior,
    required double saldoAtual,
    double? valorAmortizado,
    double creditoGerado = 0,
    double creditoUtilizado = 0,
  }) {
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final formatadorData = DateFormat('dd/MM/yyyy');
    final valorUsadoNasVendas = valorAmortizado ?? valorPago;

    StringBuffer buffer = StringBuffer();
    buffer.writeln('Olá, $clienteNome! 💸');
    buffer.writeln();
    buffer.writeln('*Recibo de Pagamento - $comercianteNome*');
    buffer.writeln();
    buffer.writeln(
      'Recebemos hoje, *${formatadorData.format(dataPagamento)}*, o valor de:',
    );
    buffer.writeln();
    buffer.writeln('💰 *${formatadorMoeda.format(valorPago)}*');
    buffer.writeln();
    buffer.writeln('═════════════════════════════');
    buffer.writeln('📋 *Detalhes do Recebimento:*');
    buffer.writeln('• Valor recebido em dinheiro: ${formatadorMoeda.format(valorPago)}');
    if (creditoUtilizado > 0) {
      buffer.writeln(
        '• Crédito utilizado: ${formatadorMoeda.format(creditoUtilizado)}',
      );
    }
    if (valorUsadoNasVendas != valorPago || creditoGerado > 0) {
      buffer.writeln(
        '• Valor usado para quitar vendas: ${formatadorMoeda.format(valorUsadoNasVendas)}',
      );
    }
    if (creditoGerado > 0) {
      buffer.writeln(
        '• Crédito para compras futuras: ${formatadorMoeda.format(creditoGerado)}',
      );
    }
    buffer.writeln('• Data: ${formatadorData.format(dataPagamento)}');
    buffer.writeln('═════════════════════════════');
    buffer.writeln();
    buffer.writeln('📊 *Seu Saldo em Aberto:*');
    buffer.writeln(
      '• Saldo anterior: ${formatadorMoeda.format(saldoAnterior)}',
    );
    buffer.writeln(
      '• Menos valor quitado: - ${formatadorMoeda.format(valorUsadoNasVendas)}',
    );
    buffer.writeln('─────────────────────────────');
    buffer.writeln('• *Novo saldo: ${formatadorMoeda.format(saldoAtual)}*');
    buffer.writeln();

    if (saldoAtual <= 0) {
      buffer.writeln('🎉 *Parabéns! Suas contas foram totalmente quitadas!*');
    } else {
      buffer.writeln('Ainda há saldo em aberto. Atualize-nos quando puder!');
    }
    if (creditoGerado > 0) {
      buffer.writeln('Seu crédito ficará disponível para compras futuras.');
    }

    buffer.writeln();
    buffer.writeln('Obrigado pela confiança e volte sempre! 🙏');

    return buffer.toString();
  }
}
