import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../../core/config/app_config.dart';
import '../../../core/plano/plano_provider.dart';
import '../../../core/plano/upgrade_dialog.dart';
import 'clientes_controller.dart';

class CadastrarClienteScreen extends ConsumerStatefulWidget {
  const CadastrarClienteScreen({super.key});

  @override
  ConsumerState<CadastrarClienteScreen> createState() => _CadastrarClienteScreenState();
}

class _CadastrarClienteScreenState extends ConsumerState<CadastrarClienteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _telefoneAlternativoController = TextEditingController();
  final _emailController = TextEditingController();
  final _enderecoController = TextEditingController();
  bool _salvando = false;

  @override
  void dispose() {
    _nomeController.dispose();
    _telefoneController.dispose();
    _telefoneAlternativoController.dispose();
    _emailController.dispose();
    _enderecoController.dispose();
    super.dispose();
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;

    // Verifica se o usuário está autenticado
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Você precisa estar autenticado para cadastrar um cliente.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
      return;
    }

    setState(() => _salvando = true);

    final controller = ref.read(clientesControllerProvider.notifier);
    bool sucesso = false;
    try {
      sucesso = await controller.cadastrarNovoCliente(
        userId: currentUser.id,
        nome: _nomeController.text.trim(),
        telefone: _telefoneController.text.trim(),
        telefoneAlternativo: _telefoneAlternativoController.text.trim().isNotEmpty ? _telefoneAlternativoController.text.trim() : null,
        email: _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
        endereco: _enderecoController.text.trim().isNotEmpty ? _enderecoController.text.trim() : null,
        ref: ref,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      if (isLimiteClientesError(e)) {
        await mostrarUpgradeDialog(
          context,
          titulo: 'Limite do plano gratuito',
          descricao:
              'Você atingiu o limite de ${AppConfig.limiteClientesGratis} clientes do plano gratuito. '
              'Faça upgrade para cadastrar clientes ilimitados.',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao salvar cliente. Tente novamente.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
      return;
    }

    setState(() => _salvando = false);

    if (mounted) {
      if (sucesso) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cliente cadastrado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao salvar cliente. Tente novamente.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadastrar Cliente'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Novo Cliente',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Insira os dados do microcomerciante ou cliente local para gerenciar o caderninho de fiados.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),

                // Campo Nome
                TextFormField(
                  controller: _nomeController,
                  decoration: const InputDecoration(
                    labelText: 'Nome Completo',
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Por favor, informe o nome do cliente.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Campo Telefone/WhatsApp
                TextFormField(
                  controller: _telefoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp / Telefone',
                    prefixIcon: Icon(Icons.phone_rounded),
                    hintText: '(DDD) 99999-9999',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Por favor, informe o telefone.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Telefone Alternativo
                TextFormField(
                  controller: _telefoneAlternativoController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefone Alternativo',
                    prefixIcon: Icon(Icons.phone_android_rounded),
                    hintText: '(DDD) 99999-9999',
                  ),
                ),
                const SizedBox(height: 16),

                // Email Opcional
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (opcional)',
                    prefixIcon: Icon(Icons.email_rounded),
                  ),
                  validator: (value) {
                    if (value != null && value.trim().isNotEmpty) {
                      final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                      if (!emailPattern.hasMatch(value.trim())) {
                        return 'Informe um email válido ou deixe em branco.';
                      }
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Endereço Opcional
                TextFormField(
                  controller: _enderecoController,
                  keyboardType: TextInputType.streetAddress,
                  decoration: const InputDecoration(
                    labelText: 'Endereço (opcional)',
                    prefixIcon: Icon(Icons.location_on_rounded),
                  ),
                ),
                const SizedBox(height: 40),

                // Botão de Envio
                ElevatedButton(
                  onPressed: _salvando ? null : _submeter,
                  child: _salvando
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Salvar Cliente'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
