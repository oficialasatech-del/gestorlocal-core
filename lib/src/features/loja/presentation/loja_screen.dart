import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/loja_repository.dart';
import '../domain/loja.dart';
import 'loja_controller.dart';

class LojaScreen extends ConsumerStatefulWidget {
  const LojaScreen({super.key});

  @override
  ConsumerState<LojaScreen> createState() => _LojaScreenState();
}

class _LojaScreenState extends ConsumerState<LojaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _enderecoController = TextEditingController();
  bool _camposInicializados = false;
  bool _salvando = false;

  @override
  void dispose() {
    _nomeController.dispose();
    _telefoneController.dispose();
    _enderecoController.dispose();
    super.dispose();
  }

  Future<void> _salvarLoja() async {
    if (!_formKey.currentState!.validate()) return;
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() => _salvando = true);

    try {
      final repository = ref.read(lojaRepositoryProvider);
      await repository.salvarLoja(
        Loja(
          id: '',
          userId: currentUser.id,
          nome: _nomeController.text.trim(),
          telefone: _telefoneController.text.trim().isEmpty
              ? null
              : _telefoneController.text.trim(),
          endereco: _enderecoController.text.trim().isEmpty
              ? null
              : _enderecoController.text.trim(),
          createdAt: DateTime.now(),
        ),
      );

      final _ = ref.refresh(lojaProfileProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dados da loja salvos com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar loja: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _salvando = false);
      }
    }
  }

  void _inicializarCampos(Loja? loja) {
    if (_camposInicializados) return;
    _camposInicializados = true;
    _nomeController.text = loja?.nome ?? '';
    _telefoneController.text = loja?.telefone ?? '';
    _enderecoController.text = loja?.endereco ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lojaAsync = ref.watch(lojaProfileProvider);

    lojaAsync.whenData((loja) => _inicializarCampos(loja));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dados da Loja'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: lojaAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Text('Erro ao carregar os dados da loja: $error'),
            ),
            data: (_) => SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cadastro da sua loja',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Informe o nome do estabelecimento que aparecerá nas mensagens e comprovantes.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _nomeController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do Estabelecimento',
                        prefixIcon: Icon(Icons.storefront_rounded),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Informe o nome da sua loja.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _telefoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefone da Loja (opcional)',
                        prefixIcon: Icon(Icons.phone_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _enderecoController,
                      keyboardType: TextInputType.streetAddress,
                      decoration: const InputDecoration(
                        labelText: 'Endereço da Loja (opcional)',
                        prefixIcon: Icon(Icons.location_on_rounded),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _salvando ? null : _salvarLoja,
                      child: _salvando
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text('Salvar Loja'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
