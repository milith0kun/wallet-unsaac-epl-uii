# Revisión de seguridad — Wallet UNSAAC RC 2

- **Proyecto:** Wallet UNSAAC (`pe.edu.unsaac.wallet_unsaac`, versión `2.0.0+2`)
- **Curso:** Desarrollo de Software II (`IF616BIN`) · EPIIS – UNSAAC · Semestre 2026-II
- **Responsable:** Edmil Jampier Saire Bustamante (Código `174449`, modalidad individual)
- **Rama / etiqueta:** `release/2.0-rc2` · `v2.0.0-rc2`
- **Fecha de revisión:** `28/12/2026`

## 1. Alcance y modelo de amenazas

- **Activos:** datos financieros personales del usuario (`users/{uid}/transactions/{txId}`), credenciales de autenticación, configuración del proyecto Firebase y almacén de claves de firma Android (`keystore`).
- **Actores:** usuario autenticado (propietario de sus registros), usuario autenticado tercero (intentando acceso cruzado), usuario anónimo sin sesión y cliente con la aplicación modificada o solicitudes directas a la API REST de Firestore.
- **Superficie revisada:** autenticación y enrutamiento (`AuthBloc`, `AuthErrorMapper`, `authRedirect`, `WalletApp`), reglas de seguridad `firestore.rules`, gestión de secretos y firma release en Android, y cliente HTTPS de Open-Meteo (`HttpWeatherRepository`).
- **Fuera de alcance:** seguridad física o *root* del dispositivo, ingeniería inversa avanzada, ataques a la infraestructura de Google/Firebase y despliegue público en Google Play Store.

## 2. Autenticación y sesión

| Control | Evidencia | Resultado |
|---|---|---|
| Registro/inicio con correo y contraseña | `AuthPage` valida formato de correo y longitud mínima de 6 caracteres con `obscureText: true`; `AuthBloc` delega en `AuthRepository` (`FirebaseAuthRepository` / `DemoAuthRepository`). Verificado en `test/base/auth_bloc_test.dart`, `test/base/demo_auth_repository_test.dart` y `test/widget/auth_profile_router_test.dart` (commits `3cfefd2`, `63402fa`). | Aprobado |
| Restauración de sesión al reiniciar | `AuthBloc._onStarted` escucha `repository.authStateChanges()` con `emit.forEach` y transformador `_restartable()`, emitiendo `AuthAuthenticated` o `AuthUnauthenticated` al iniciar `WalletApp`. Verificado en `test/acceptance/hito2_auth_router_test.dart` (`12/12`) y `test/base/auth_hito2_test.dart` (`6/6`). | Aprobado |
| Cierre de sesión limpia el estado | `AuthSignOutRequested` transiciona a `AuthUnauthenticated`; `WalletApp` recrea `MovementsBloc` y `WeatherBloc` mediante `ValueKey('session-$sessionKey')` (`uid` → `'anon'`), descartando cualquier stream previo; `GoRouterRefreshStream` redirige a `/login`. Verificado en `test/widget/auth_profile_router_test.dart`. | Aprobado |
| Rutas privadas bloqueadas sin sesión | `authRedirect` (`lib/core/router/auth_redirect.dart`) redirige a `/login` las rutas privadas (`/wallet`, `/dashboard`, `/profile`, `/movement/new`, `/movement/:id`) ante estados `AuthInitial`, `AuthLoading`, `AuthFailure` y `AuthUnauthenticated`. Verificado en `test/acceptance/hito2_auth_router_test.dart` (`12/12`). | Aprobado |
| Errores sin filtrar detalles internos | `AuthErrorMapper` traduce 9 códigos de error a mensajes fijos en español y unifica `user-not-found`, `wrong-password` e `invalid-credential` en `AuthErrorMessages.invalidCredentials` (previene enumeración de cuentas). `FirestoreWalletRepository._mapWriteError` traduce `FirebaseException` a `WalletDataException`. | Aprobado |

## 3. Reglas de Cloud Firestore

Versión final versionada en `firestore.rules` (commit `9e49732`), sin comodín global `match /{document=**}` ni condiciones `if true`:

```text
rules_version = '2';

// ---------------------------------------------------------------------------
// REGLAS DE CLOUD FIRESTORE — WALLET UNSAAC
//
// Principio de mínimo privilegio:
//   - Solo usuarios autenticados acceden a su propia subcolección
//     users/{uid}/transactions/{txId}.
//   - Las escrituras (create y update) validan el esquema esperado por
//     MovementMapper: campos exactos, tipos correctos, longitudes acotadas,
//     monto positivo acotado y tipo dentro del dominio permitido.
//   - Cualquier otra colección o documento queda denegado por defecto.
// ---------------------------------------------------------------------------
service cloud.firestore {
  match /databases/{database}/documents {
    function isValidTransaction(data) {
      return data.keys().hasAll(['title', 'category', 'amount', 'type', 'date'])
        && data.keys().hasOnly(['title', 'category', 'amount', 'type', 'date'])
        && data.title is string
        && data.title.trim().size() > 0
        && data.title.size() <= 100
        && data.category is string
        && data.category.trim().size() > 0
        && data.category.size() <= 60
        && data.amount is number
        && data.amount > 0
        && data.amount <= 1000000
        && data.type is string
        && data.type in ['income', 'expense']
        && data.date is timestamp;
    }

    match /users/{uid}/transactions/{txId} {
      allow read, delete: if request.auth != null
        && request.auth.uid == uid;
      allow create, update: if request.auth != null
        && request.auth.uid == uid
        && isValidTransaction(request.resource.data);
    }
  }
}
```

Pruebas de aislamiento y validación de esquema ejecutadas **en vivo** contra Cloud Firestore Emulator (`127.0.0.1:8080`, proyecto `demo-unsaac-wallet`): **16/16 pruebas aprobadas** (captura `../capturas/h3_reglas_emulador.png`), complementadas por las pruebas automatizadas `test/acceptance/hito3_rules_test.dart` (`2/2`), `test/acceptance/hito3_firestore_repository_test.dart` (`8/8`) y `test/base/firestore_wallet_repository_test.dart` (`11/11`).

| Caso | Usuario A | Usuario B | Resultado esperado | Evidencia |
|---|---|---|---|---|
| Leer colección propia (y alta/lectura/baja del dueño) | `user-a` sobre `/users/user-a/transactions/{txId}` | — | Permitido (`HTTP 200`) | Caso 1 en Firestore Emulator (`127.0.0.1:8080`): `PATCH` (creación `1a`), `GET` (`1b`) y `DELETE` (`1c`) con payload válido respondieron `HTTP 200`. |
| Leer colección ajena | `user-a` sobre `/users/user-b/transactions/{txId}` | `user-b` (propietario) | Denegado (`HTTP 403`) | Caso 2 en Firestore Emulator: lectura cruzada (`GET`, `2a`) rechazada con `HTTP 403 PERMISSION_DENIED`. |
| Crear/escribir documento en ruta ajena | `user-a` escribe en `/users/user-b/transactions/{txId}` | `user-b` (propietario) | Denegado (`HTTP 403`) | Caso 2 en Firestore Emulator: escritura cruzada (`PATCH`, `2b`) rechazada con `HTTP 403 PERMISSION_DENIED`. |
| Cliente sin sesión | — (anónimo) | — | Denegado (`HTTP 403`) | Caso 3 en Firestore Emulator: lectura y escritura anónima sobre `/users/user-a/transactions/...` rechazadas con `HTTP 403`. |
| Payloads inválidos del propio usuario (6 variantes) | `user-a` sobre su propia ruta | — | Denegado (`HTTP 403`) | Caso 4 en Firestore Emulator: rechazados `amount: -10`, `amount: 0`, `amount: 2000000`, `type: "transfer"`, campo `extra: "hack"` y `title: "   "` (6/6 `HTTP 403`). |
| Rutas fuera de la subcolección permitida | `user-a` sobre `/public/doc1` y `/users/user-a` | — | Denegado (`HTTP 403`) | Caso 5 en Firestore Emulator: denegación por defecto (`No matching allow statements`, `HTTP 403`). |

> **Nota técnica sobre pruebas unitarias:** `FakeFirebaseFirestore` valida rutas y operaciones CRUD en memoria pero no evalúa reglas CEL de servidor; por ello la verificación real de aislamiento y esquema se ejecutó directamente en el Cloud Firestore Emulator oficial.

## 4. Secretos y configuración

| Archivo | ¿Versionado? | Justificación |
|---|---|---|
| `lib/firebase_options.dart` | Sí (solo plantilla con marcadores `REEMPLAZAR_...`) | Las opciones cliente de Firebase son identificadores públicos del proyecto (la autorización real vive en Firebase Auth y `firestore.rules`). En el repositorio público se conservan los marcadores de posición para evitar falsos positivos en escáneres de credenciales de `tool/verificar_entrega.sh` y mantener el modo demo reproducible; el proyecto existente `unsaac-wallet` se reutiliza localmente sin subir credenciales. |
| `android/app/google-services.json` | No (excluido en `.gitignore`) | Archivo de configuración de proyecto Firebase dependiente del entorno local; nunca se sube al control de versiones. |
| `android/key.properties` | No (excluido en `.gitignore`) | Contiene ruta y contraseñas locales del almacén de claves de firma Android; existe únicamente en el equipo local. |
| `*.jks` / `*.keystore` / `*.p12` | No (excluidos en `.gitignore`) | Contienen la clave de firma de publicación. El keystore RSA 2048 (`wallet-unsaac.jks`) se generó y resguarda fuera del repositorio (`../keystore_privado/wallet-unsaac.jks`). |
| `android/key.properties.example` | Sí | Plantilla documentada sin secretos reales (`CAMBIAR_POR_...`) para reproducir la firma release localmente. |
| `.env` / `.env.*` | No (excluidos en `.gitignore`) | Prevención ante posibles variables de entorno locales. |

Comandos de verificación ejecutados y resultados reales (`28/12/2026`):

```bash
git ls-files | grep -E 'key\.properties|\.jks|google-services|serviceAccount' || true
# Resultado: salida vacía (0 archivos sensibles versionados)

git check-ignore -v android/key.properties android/app/google-services.json .env
# Resultado: los tres archivos coinciden con las reglas de exclusión de .gitignore

bash tool/verificar_entrega.sh --coverage
# Resultado: Fallos: 0 · Avisos: 2
# (Aviso 1: lcov no instalado en Windows -> cálculo con awk sobre coverage/lcov.info;
#  Aviso 2: presencia local de android/key.properties, verificado como ignorado en Git)
```

## 5. OWASP MASVS (revisión académica)

Revisión razonada de controles OWASP MASVS aplicables al alcance académico de Wallet UNSAAC RC 2.0:

| Control MASVS | Aplica | Evidencia / decisión |
|---|---|---|
| AUT-1: autenticación consistente | Sí | Flujo centralizado en `AuthBloc` (`AuthStarted`, `AuthSignInRequested`, `AuthSignUpRequested`, `AuthSignOutRequested`), validaciones cliente y servidor (`FirebaseAuthRepository`), y `AuthErrorMapper` sin enumeración de correos (`3cfefd2`). |
| AUT-2: gestión de sesiones | Sí | Sesión restaurada por stream `authStateChanges()` (`emit.forEach` + `_restartable()`). Al cerrar sesión o cambiar de cuenta, `WalletApp` destruye y recrea `MovementsBloc` y `WeatherBloc` (`ValueKey('session-$sessionKey')`) y `authRedirect` expulsa de rutas privadas. |
| NET-1: TLS y comunicación segura | Sí | Todas las peticiones externas usan HTTPS/TLS (`https://api.open-meteo.com`, Firebase Auth y Cloud Firestore). `AndroidManifest.xml` no habilita `usesCleartextTraffic` ni desactiva la verificación de certificados TLS. |
| NET-2: configuración de red | Sí | Permiso `android.permission.INTERNET` declarado en `android/app/src/main/AndroidManifest.xml`; `HttpWeatherRepository` impone timeout de `8 s` (`AppConfig.weatherTimeout`). No se implementa *certificate pinning* por alcance académico. |
| STORAGE-1: almacenamiento de credenciales | Sí | No se persisten contraseñas en código, archivos planos ni `SharedPreferences`. En modo Firebase la sesión la administra el SDK nativo; el keystore release reside fuera del repo (`../keystore_privado/wallet-unsaac.jks`) y `android/key.properties` está ignorado. |
| STORAGE-2: datos sensibles | Sí | Los movimientos se guardan solo en memoria (modo demo) o aislados por `uid` en Cloud Firestore; los campos de contraseña emplean `obscureText: true`; no existen `print`/`debugPrint` con contraseñas, tokens ni montos financieros. |
| PRIVACY-1: minimización de datos | Sí | Cada transacción almacena estrictamente 5 campos (`title`, `category`, `amount`, `type`, `date`), forzados por `data.keys().hasOnly(...)` en `firestore.rules`. Open-Meteo usa coordenadas fijas de Cusco sin solicitar ubicación GPS ni SDKs de analítica/publicidad. |
| RESILIENCE-1: manejo de errores | Sí | Captura `on Object` en `MovementsBloc`, `AuthBloc`, `WeatherBloc` y `HttpWeatherRepository`; traducción de excepciones de transporte, protocolo, formato y Firestore a mensajes estables de dominio sin exponer trazas ni cuerpos HTTP crudos. |
| CODE-1: calidad y análisis estático | Sí | `flutter analyze` con `flutter_lints ^6.0.0` termina con `No issues found!`; `138/138` pruebas aprobadas; cobertura de líneas `90.83 %` (`1 446 / 1 592`); AAB firmado recompilado desde `HEAD` y verificado con `jarsigner -verify` (`jar verified.`). |
| PLATFORM-1: configuración de plataforma | Sí | `applicationId = pe.edu.unsaac.wallet_unsaac`, `minSdk = 24`, `targetSdk = 36`, `compileSdk = 36`; única actividad exportada (`MainActivity` con `MAIN/LAUNCHER`); firma condicional `release` en `build.gradle.kts` con certificado `SHA384withRSA`. |

## 6. Hallazgos

| N.º | Hallazgo | Riesgo (alto/medio/bajo) | Acción tomada | Estado |
|---|---|---|---|---|
| 1 | `firestore.rules` inicial contenía comodín global `match /{document=**}` y `allow read, write: if true;`, exponiendo todos los documentos sin autenticación. | Alto | Reemplazado en commit `9e49732` por aislamiento estricto en `match /users/{uid}/transactions/{txId}` con `request.auth != null && request.auth.uid == uid` y validación de esquema `isValidTransaction` (longitudes `<= 100`/`<= 60`, `0 < amount <= 1 000 000`). Validado `16/16` en Cloud Firestore Emulator. | Resuelto |
| 2 | Rutas privadas accesibles sin sesión (`authRedirect` devolvía `null`) y sesión no restaurada al reiniciar (`AuthStarted` vacío). | Alto | Implementados `AuthStarted` (`emit.forEach` + `_restartable()`), `AuthErrorMapper` (9 códigos sin enumeración de cuentas) y matriz exhaustiva de `authRedirect` en commit `3cfefd2`, verificados con `12/12` pruebas de aceptación y pruebas de widget. | Resuelto |
| 3 | Riesgo de acumulación de suscripciones en `MovementsBloc` ante refrescos repetidos y fuga de excepciones no tipadas (`Error` / `FirebaseException` crudo). | Medio | Se introdujo transformador `_restartable()`, captura `on Object` (`db028fe`) y mapeo `_mapWriteError` a `WalletDataException` en `FirestoreWalletRepository` (`9e49732`), con pruebas de regresión en `test/base/`. | Resuelto |
| 4 | Faltaban el permiso `INTERNET` en el manifiesto principal, la configuración de firma release y las exclusiones de credenciales en `.gitignore`. | Medio | Se declaró `android.permission.INTERNET` en `AndroidManifest.xml`, se configuró firma condicional en `build.gradle.kts` con `android/key.properties.example`, se amplió `.gitignore`, se generó el keystore fuera del repo (`../keystore_privado/wallet-unsaac.jks`) y se validó el AAB firmado (`jarsigner -verify`). | Resuelto |
| 5 | El modo demo muestra credenciales de prueba (`demo@unsaac.edu.pe` / `demo1234`) en `AuthPage`, y el alcance académico no contempla Firebase App Check ni *certificate pinning*. | Bajo | Documentado explícitamente como comportamiento del modo demo de laboratorio; para despliegue productivo real se recomienda ocultar el bloque demo cuando `AppConfig.useFirebase == true` y habilitar Firebase App Check. | Aceptado (alcance académico) |

## 7. Conclusión

- **Nivel de riesgo residual:** **Bajo** para el alcance académico (release candidate 2.0 validado en entorno local, emulador Android y emulador oficial de Cloud Firestore).
- **Limitaciones aceptadas y justificación:** (1) el bloque de credenciales demo en `AuthPage` se conserva para facilitar la evaluación sin servidor; (2) no se implementan MFA, Firebase App Check, *certificate pinning* ni ofuscación avanzada por estar fuera del alcance de la EPL-UII; (3) `lib/firebase_options.dart` conserva marcadores de posición en Git para evitar subir claves de proyecto al repositorio público (el proyecto `unsaac-wallet` se reutiliza solo localmente); (4) las pruebas en vivo de `firestore.rules` se ejecutaron sobre Cloud Firestore Emulator (`16/16`), con el mismo motor CEL v2 de producción.
- **Responsable de la revisión:** Edmil Jampier Saire Bustamante (Código `174449`), EPIIS – UNSAAC, `28/12/2026`.
