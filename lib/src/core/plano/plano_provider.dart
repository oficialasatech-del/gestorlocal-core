import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/loja/presentation/loja_controller.dart';

/// Indica se o usuário atual tem plano premium.
///
/// Enquanto o perfil da loja está carregando, ou se não houver loja cadastrada,
/// assume-se o plano gratuito (acesso restrito). O desbloqueio é sempre baseado
/// na verificação server-side do campo `plano` na tabela `lojas`.
final isPremiumProvider = Provider<bool>((ref) {
  final lojaAsync = ref.watch(lojaProfileProvider);
  return lojaAsync.maybeWhen(
    data: (loja) => loja?.isPremium ?? false,
    orElse: () => false,
  );
});

/// Detecta se um erro veio do trigger de limite de clientes do plano gratuito
/// (`raise exception 'LIMITE_CLIENTES_GRATIS'` no banco).
bool isLimiteClientesError(Object e) {
  return e.toString().contains('LIMITE_CLIENTES_GRATIS');
}
