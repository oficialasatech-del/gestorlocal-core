import 'package:flutter/services.dart';

/// Input formatter que formata valores monetários enquanto digita.
/// 
/// Comportamento:
/// - Input "1" → Display "0,01"
/// - Input "12" → Display "0,12"
/// - Input "123" → Display "1,23"
/// - Input "1234" → Display "12,34"
/// - Máximo 10 dígitos (até 99.999,99)
class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Se não tem entrada, retorna
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Remove tudo que não é dígito
    final digitsOnly = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Limita a 10 dígitos
    if (digitsOnly.length > 10) {
      return oldValue;
    }

    // Se tem menos de 3 dígitos, adiciona zeros à esquerda
    final padded = digitsOnly.padLeft(3, '0');

    // Separa inteiros e centavos
    final inteiros = padded.substring(0, padded.length - 2);
    final centavos = padded.substring(padded.length - 2);

    // Remove zeros à esquerda dos inteiros
    final inteirosFormatted = inteiros.replaceAll(RegExp(r'^0+'), '') == ''
        ? '0'
        : inteiros.replaceAll(RegExp(r'^0+'), '');

    // Formata com vírgula
    final formatted = '$inteirosFormatted,$centavos';

    // Calcula nova posição do cursor
    int cursorPos;
    if (newValue.selection.baseOffset > 0) {
      // Está adicionando: cursor no final
      cursorPos = formatted.length;
    } else {
      // Está deletando ou posição inválida
      cursorPos = newValue.selection.baseOffset;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorPos),
    );
  }
}
