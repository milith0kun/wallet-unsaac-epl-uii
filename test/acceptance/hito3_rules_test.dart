import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pruebas de aceptación del Hito 3 — Reglas de seguridad de Firestore.
///
/// No sustituyen la verificación en el emulador o en Firebase Console, pero
/// detectan los descuidos más graves: reglas abiertas, ausencia de autenticación
/// o falta de coincidencia entre el uid de la sesión y el de la ruta.
void main() {
  late String rules;

  setUpAll(() {
    final file = File('firestore.rules');
    expect(
      file.existsSync(),
      isTrue,
      reason: 'Debe existir firestore.rules en la raíz del proyecto.',
    );
    rules = file.readAsStringSync();
  });

  String compact(String source) =>
      source.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  test('H3 · reglas: la colección se protege por uid', () {
    final normalized = compact(rules);

    expect(
      normalized,
      contains('match /users/{uid}/transactions/{txid}'),
      reason: 'La ruta debe ser users/{uid}/transactions/{txId}.',
    );
    expect(
      normalized,
      contains('request.auth != null'),
      reason: 'Debe exigir una sesión autenticada.',
    );
    expect(
      normalized,
      contains('request.auth.uid == uid'),
      reason: 'Debe comparar el uid de la sesión con el de la ruta.',
    );
  });

  test('H3 · reglas: no debe quedar un comodín abierto', () {
    final normalized = compact(rules);

    expect(
      normalized,
      isNot(contains('match /{document=**}')),
      reason: 'No se permite una regla global que cubra toda la base.',
    );
    expect(
      normalized,
      isNot(contains('allow read, write: if true')),
      reason: 'Ninguna colección debe quedar abierta a lectura y escritura.',
    );
    expect(
      normalized,
      isNot(contains('if true;')),
      reason: 'Revisa cualquier condición `if true` en las reglas.',
    );
  });
}
