/// Configurações de produto/monetização do Caderninho Digital.
///
/// Os valores de contato de vendas podem ser sobrescritos em build de release
/// via `--dart-define` (ex.: `--dart-define=WHATSAPP_VENDAS=5511999999999`),
/// mantendo o padrão abaixo para builds de debug.
class AppConfig {
  AppConfig._();

  /// Número do WhatsApp de vendas/suporte (com DDI, somente dígitos).
  /// TODO: substituir pelo número real antes do lançamento.
  static const String whatsappVendas = String.fromEnvironment(
    'WHATSAPP_VENDAS',
    defaultValue: '5599999999999',
  );

  /// URL da landing page onde os planos são vendidos (Pix / Mercado Pago).
  /// TODO: substituir pela URL real antes do lançamento.
  static const String siteVendas = String.fromEnvironment(
    'SITE_VENDAS',
    defaultValue: 'https://caderninhodigital.com.br',
  );

  /// Limite de clientes ativos no plano gratuito.
  static const int limiteClientesGratis = 10;

  /// Preço de referência exibido na tela de upgrade (apenas informativo).
  static const String precoMensal = 'R\$ 19,90/mês';
  static const String precoAnual = 'R\$ 159/ano';
}
