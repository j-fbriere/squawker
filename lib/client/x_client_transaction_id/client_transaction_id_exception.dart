/// Thrown when the transaction id generator could not be built, whatever the reason.
class ClientTransactionIdException implements Exception {
  final String message;

  /// The error that prevented it, such as a refused request or a lost connection.
  final Object? cause;

  const ClientTransactionIdException(this.message, {this.cause});

  @override
  String toString() => message;
}

const clientTransactionIdReportMarker = '<!-- quax:client-transaction-id -->';
