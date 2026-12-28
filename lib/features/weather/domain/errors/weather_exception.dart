/// Errores de dominio del servicio del clima.
///
/// Cada subtipo representa una causa distinta y lleva un mensaje apto para el
/// usuario. El bloc no muestra `toString()` de la excepción original: muestra
/// [message], de modo que la interfaz no filtra detalles técnicos.
sealed class WeatherException implements Exception {
  const WeatherException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// La petición superó el tiempo máximo de espera.
final class WeatherTimeoutException extends WeatherException {
  const WeatherTimeoutException([
    super.message =
        'El servicio del clima tardó demasiado en responder. Intenta nuevamente.',
  ]);
}

/// No hubo conectividad o el socket se cerró antes de obtener respuesta.
final class WeatherNetworkException extends WeatherException {
  const WeatherNetworkException([
    super.message =
        'No se pudo conectar con el servicio del clima. Revisa tu conexión.',
  ]);
}

/// El servidor respondió con un código distinto de 200.
final class WeatherHttpException extends WeatherException {
  const WeatherHttpException(this.statusCode)
    : super(
        'El servicio del clima respondió con error $statusCode. '
        'Intenta más tarde.',
      );

  final int statusCode;
}

/// La respuesta no tuvo el formato JSON esperado.
final class WeatherFormatException extends WeatherException {
  const WeatherFormatException([
    super.message = 'El servicio del clima devolvió una respuesta inesperada.',
  ]);
}

/// Cualquier otro fallo no clasificado.
final class WeatherUnknownException extends WeatherException {
  const WeatherUnknownException([
    super.message = 'No se pudo consultar el clima. Intenta nuevamente.',
  ]);
}
