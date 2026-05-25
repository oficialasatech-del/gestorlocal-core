import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'clientes_controller.dart';

class EditarClienteScreen extends ConsumerStatefulWidget {
  final String clienteId;
  final String nomeInicial;
  final String telefoneInicial;
  final String? telefoneAlternativoInicial;
  final String? emailInicial;
  final String? enderecoInicial;

  const EditarClienteScreen({
    super.key,
    required this.clienteId,
    required this.nomeInicial,
    required this.telefoneInicial,
    this.telefoneAlternativoInicial,
    this.emailInicial,
    this.enderecoInicial,
  });

  @override
  ConsumerState<EditarClienteScreen> createState() => _EditarClienteScreenState();
}

class _EditarClienteScreenState extends ConsumerState<EditarClienteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeController;
  late final TextEditingController _telefoneController;
  late final TextEditingController _telefoneAlternativoController;
  late final TextEditingController _emailController;
  late final TextEditingController _enderecoController;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _nomeController = TextEditingController(text: widget.nomeInicial);
    _telefoneController = TextEditingController(text: widget.telefoneInicial);
    _telefoneAlternativoController = TextEditingController(text: widget.telefoneAlternativoInicial ?? '');
    _emailController = TextEditingController(text: widget.emailInicial ?? '');
    _enderecoController = TextEditingController(text: widget.enderecoInicial ?? '');
  }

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

    setState(() => _salvando = true);

    final controller = ref.read(clientesControllerProvider.notifier);
    final sucesso = await controller.atualizarCliente(
      clienteId: widget.clienteId,
      nome: _nomeController.text.trim(),
      telefone: _telefoneController.text.trim(),
      telefoneAlternativo: _telefoneAlternativoController.text.trim().isNotEmpty
          ? _telefoneAlternativoController.text.trim()
          : null,
      email: _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
      endereco: _enderecoController.text.trim().isNotEmpty ? _enderecoController.text.trim() : null,
    );

    setState(() => _salvando = false);

    if (mounted) {
      if (sucesso) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cliente atualizado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.of(context).pop(true); // Retorna true para indicar sucesso
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao atualizar cliente. Tente novamente.'),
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
        title: const Text('Editar Cliente'),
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
                  'Editar Cliente',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Atualize os dados do cliente',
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
                      final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+\$');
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
                      : const Text('Salvar Alterações'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
