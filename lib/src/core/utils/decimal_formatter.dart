import 'package:intl/intl.dart';

/// Classe utilitária para formatação e parsing de valores decimais com vírgula.
class DecimalFormatter {
  /// Converte string com vírgula ou ponto para double.
  /// Ex: "1000,50" → 1000.50, "1000.50" → 1000.50
  static double? parseDecimal(String input) {
    if (input.isEmpty) return null;
    
    // Normaliza: qualquer vírgula vira ponto
    final normalized = input.replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  /// Formata double com vírgula como separador decimal.
  /// Ex: 1000.50 → "1000,50"
  static String formatDecimal(double value, {int decimals = 2}) {
    final formatted = value.toStringAsFixed(decimals);
    return formatted.replaceAll('.', ',');
  }

  /// Formata double como moeda brasileira (R$ 1.000,50).
  static String formatCurrency(double value) {
    final formatter = NumberFormat.simpleCurrency(locale: 'pt_BR');
    return formatter.format(value);
  }

  /// Formata input enquanto digita: converte . em , automaticamente.
  /// Usado em TextFormField com onChanged.
  /// Ex: "100.50" → "100,50" (mas mantém o cursor na posição correta)
  static String formatInputDecimal(String value) {
    // Se já tem vírgula, deixa como está
    if (value.contains(',')) {
      return value;
    }
    // Se tem ponto, converte para vírgula
    if (value.contains('.')) {
      return value.replaceAll('.', ',');
    }
    return value;
  }
}
