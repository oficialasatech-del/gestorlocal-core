/// Classes de exceções customizadas para melhor tratamento de erros na aplicação
abstract class AppException implements Exception {
  final String message;
  AppException(this.message);

  @override
  String toString() => message;
}

/// Exceção lançada quando um cliente não é encontrado
class ClienteNotFoundException extends AppException {
  ClienteNotFoundException(String id) : super('Cliente $id não encontrado');
}

/// Exceção lançada quando uma venda não é encontrada
class VendaNotFoundException extends AppException {
  VendaNotFoundException(String id) : super('Venda $id não encontrada');
}

/// Exceção lançada quando um pagamento falha
class PagamentoException extends AppException {
  PagamentoException(String message) : super(message);
}

/// Exceção lançada durante operações de autenticação
class AuthenticationException extends AppException {
  AuthenticationException(String message) : super(message);
}

/// Exceção lançada quando há erro na comunicação com banco de dados
class DatabaseException extends AppException {
  DatabaseException(String message) : super(message);
}

/// Exceção lançada quando há erro de rede
class NetworkException extends AppException {
  NetworkException(String message) : super(message);
}

/// Exceção genérica do aplicativo
class AppError extends AppException {
  AppError(String message) : super(message);
}
