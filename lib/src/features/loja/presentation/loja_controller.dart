import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/loja_repository.dart';
import '../domain/loja.dart';

final lojaProfileProvider = FutureProvider<Loja?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final repository = ref.watch(lojaRepositoryProvider);
  return repository.getLojaDoUsuario(user.id);
});
