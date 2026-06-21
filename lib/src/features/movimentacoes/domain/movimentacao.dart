/// Um evento no histórico de uma dívida (fiado ou empréstimo):
/// um pagamento recebido, juros pagos, abatimento, quitação ou o lançamento.
class Movimentacao {
  /// Data do evento.
  final DateTime data;

  /// Rótulo do evento (ex.: "Pagamento", "Juros pagos", "Quitação total").
  final String titulo;

  /// Dinheiro que entrou neste evento (recebido do cliente).
  final double valorEntrou;

  /// Parcela de juros paga neste evento, se houver.
  final double juros;

  /// Saldo da dívida após o evento, quando conhecido (empréstimos).
  final double? saldoApos;

  const Movimentacao({
    required this.data,
    required this.titulo,
    required this.valorEntrou,
    this.juros = 0,
    this.saldoApos,
  });
}
