# Wallet UNSAAC — Release Candidate 2.0 (EPL-UII)

Proyecto Flutter del curso **Desarrollo de Software II (`IF616BIN`)** de la
Escuela Profesional de Ingeniería Informática y de Sistemas de la UNSAAC
(Semestre 2026-II · Docente: Mtro. Ing. Yover Collantes Valer). Corresponde a
la **Evaluación Práctica de Laboratorio de la Unidad II (EPL-UII)**:
«Wallet UNSAAC: del prototipo al producto».

- **Estudiante:** Edmil Jampier Saire Bustamante (Código `174449`, modalidad individual).
- **Repositorio:** <https://github.com/milith0kun/wallet-unsaac-epl-uii>
- **Rama / etiqueta:** `release/2.0-rc2` · `v2.0.0-rc2`.
- **Versión:** `2.0.0+2` (release candidate 2).
- **Plataforma:** Android (`pe.edu.unsaac.wallet_unsaac` · `minSdk 24`, `targetSdk 36`, `compileSdk 36`).
- **Entorno verificado:** Flutter `3.44.9` · Dart `3.12.2` · DevTools `2.57.0` · Git `2.56.1` · Firebase CLI `15.11.0` · OpenJDK `21.0.11` · Windows 11 · Android Emulator `sdk_gphone64_x86_64` (`emulator-5554`, Android 16 / API 36).
- **Estado final:** **Hitos H1–H5 y cierre P9 completados.** `flutter analyze` termina sin observaciones (`No issues found!`), **138/138 pruebas en verde** (46 aceptación + 72 base + 20 widget), cobertura de líneas **`90.83 %` (`1 446 / 1 592`)**, reglas de Cloud Firestore validadas en vivo (**16/16** en Cloud Firestore Emulator) y App Bundle de release firmado y verificado desde `HEAD` (**`53.51 MB`**, `jarsigner -verify`: `jar verified.`).

> Todas las pruebas originales de `test/acceptance/` permanecen intactas y
> aprueban en su totalidad (`46/46`). Cada hito fue implementado en commits
> atómicos con revisión adversarial y documentación de respaldo en `docs/`.

## Inicio rápido

Requisitos verificados: Flutter `3.44.9` (canal estable), Dart `3.12.2`,
Android SDK / emulador (`API 36`), OpenJDK `21.0.11`, Git `2.56.1` y
(opcional para probar reglas en vivo) Firebase CLI `15.11.0`.

```bash
flutter pub get
flutter analyze
flutter test                          # suite completa: 138/138 en verde
flutter test --coverage               # cobertura: 90.83 % (1 446 / 1 592 líneas)
bash tool/verificar_entrega.sh --coverage
flutter run                           # modo demo, sin credenciales Firebase
```

Credenciales del modo demo: `demo@unsaac.edu.pe` / `demo1234`.

### Modos de ejecución

| Modo | Comando | Comportamiento |
|---|---|---|
| Demo (por defecto) | `flutter run` | Auth y billetera en memoria; clima real de Open-Meteo (Cusco). |
| Demo sin red | `flutter run --dart-define=USE_LIVE_WEATHER=false` | Clima de respaldo local de Cusco sin tráfico externo. |
| Perfilado | `flutter run --profile --trace-startup` | Medición de arranque (`1,220.93 ms`), timeline de frames y memoria PSS. |
| Firebase | `flutter run --dart-define=USE_FIREBASE=true` | Firebase Auth + Cloud Firestore reales. Requiere `flutterfire configure` local. |

Si `USE_FIREBASE=true` pero `lib/firebase_options.dart` conserva los
marcadores `REEMPLAZAR_...`, la app se detiene con un mensaje explícito.

## Arquitectura

El proyecto se organiza por funcionalidades y respeta la regla de dependencia
unidireccional (ver diagrama en `docs/arquitectura.png` y detalle en `docs/ARQUITECTURA.md`):

```text
presentation  →  domain  ←  data
      │             │
      └──── core ───┘
```

- `domain`: entidades, contratos de repositorio, errores y cálculos puros (`WalletSummary`, `DashboardCalculator`). No importa Flutter, Firebase ni HTTP.
- `data`: adaptadores (memoria, Firestore, HTTP), mappers y excepciones de infraestructura. Implementan los contratos de `domain`.
- `presentation`: pantallas, widgets y blocs. No acceden a Firebase ni a `http`; consumen repositorios inyectados.
- `core`: tema, rutas, configuración, utilidades y widgets transversales.
- `app.dart` y `app_dependencies.dart`: composición e inyección; único punto que decide entre modo demo y Firebase.

Mapa de carpetas:

```text
lib/
├── main.dart                      # bootstrap de dependencias y runApp
├── app.dart                       # providers, GoRouter y MaterialApp
├── app_dependencies.dart          # demo vs Firebase; clima real vs demo
├── firebase_options.dart          # plantilla limpia (sin credenciales en Git)
├── core/
│   ├── config/                    # AppConfig, FirebaseBootstrap
│   ├── router/                    # rutas, authRedirect, GoRouterRefreshStream
│   ├── theme/                     # Material 3 + ThemeCubit
│   └── utils/                     # formato de soles y fechas
├── features/
│   ├── auth/                      # entidad, repo, AuthBloc, AuthErrorMapper y pantallas
│   ├── wallet/                    # movimientos, resumen, MovementsBloc, FirestoreWalletRepository
│   ├── weather/                   # HttpWeatherRepository (Open-Meteo), excepciones, WeatherBloc
│   ├── dashboard/                 # DashboardCalculator, filtros, CategoryChart, MonthlyChart
│   └── navigation/                # HomeShell con NavigationBar
├── firestore.rules                # reglas estrictas por uid + validación de esquema
├── firebase.json                  # puertos de emuladores y deploy de reglas
└── tool/verificar_entrega.sh      # verificación automática de la entrega
```

Decisiones relevantes:

1. **Repositorio reactivo y stream reiniciable.** `WalletRepository.watchSummary()` emite el estado vigente y cada cambio; `MovementsBloc` y `AuthBloc` emplean `emit.forEach` con transformador puro `_restartable()` para evitar suscripciones duplicadas.
2. **BLoC y dominio puro por encima de la UI.** La pantalla no calcula saldos ni filtros; `WalletSummary` y `DashboardCalculator` ejecutan toda la lógica de negocio sin dependencias de Flutter.
3. **Rutas protegidas declarativas.** `authRedirect` es una función pura reevaluada por `GoRouter` mediante `GoRouterRefreshStream`, y `WalletApp` recrea los blocs de sesión (`ValueKey('session-$sessionKey')`) al cambiar de cuenta o cerrar sesión.
4. **Firestore aislado por usuario.** La ruta `users/{uid}/transactions/{txId}` se deriva siempre de la sesión; `firestore.rules` exige `request.auth != null && request.auth.uid == uid` y valida el esquema `isValidTransaction`.
5. **Modo demo primero.** El proyecto se ejecuta de inmediato sin secretos ni conexión; los adaptadores de Firebase se activan mediante `--dart-define=USE_FIREBASE=true`.
6. **Inyección por constructor.** Blocs y repositorios reciben dependencias por constructor, habilitando pruebas deterministas con `bloc_test`, `mocktail`, `fake_cloud_firestore` y `MockClient`.

## Mapa de hitos completados y trazabilidad

| Hito | Commit | Implementación verificada | Archivos clave | Pruebas verificadas | Estado |
|---|---|---|---|---|---|
| Base | `b5bbb04` | Línea base RC 2.0 del proyecto | Estructura base | `30/30` base (`+5 / -41` aceptación) | Completado |
| H1 · Arquitectura y BLoC | `db028fe` | `MovementUpdated`, `_runMutation`, `on Object`, recuperación de error de stream y `_restartable()` | `movements_bloc.dart` | `hito1_movements_bloc_test.dart` (`6/6`) + `movements_bloc_test.dart` (`8/8`) | Completado |
| H2 · Acceso y rutas | `3cfefd2` | `AuthStarted` con `emit.forEach` + `_restartable()`, 9 códigos en `AuthErrorMapper`, matriz `authRedirect` | `auth_bloc.dart`, `auth_error_mapper.dart`, `auth_redirect.dart` | `hito2_auth_router_test.dart` (`12/12`) + `auth_hito2_test.dart` (`6/6`) | Completado |
| H3 · Firestore y reglas | `9e49732` | `FirestoreWalletRepository` por `uid`, `WriteBatch` (<= 500 ops), `_mapWriteError` y `firestore.rules` con `isValidTransaction` | `firestore_wallet_repository.dart`, `firestore.rules` | `hito3_*` (`10/10`) + `firestore_wallet_repository_test.dart` (`11/11`) + **16/16** emulador | Completado |
| H4a · Cliente REST Open-Meteo | `6c23e96` | Orden estricto de excepciones en `HttpWeatherRepository.fetchCurrent()`, `WeatherRetryRequested` | `http_weather_repository.dart`, `weather_bloc.dart` | `hito4_weather_test.dart` (`7/7`) + `http_weather_repository_test.dart` (`7/7`) | Completado |
| H4b · Panel y gráficas | `f60fe19` | `DashboardCalculator.calculate` con filtros/ordenamiento, `CategoryChart` (`PieChart`) y `MonthlyChart` (`BarChart`) | `dashboard_calculator.dart`, `category_chart.dart`, `monthly_chart.dart` | `hito4_dashboard_test.dart` (`11/11`) + `dashboard_hito4_test.dart` (`10/10`) | Completado |
| H5a · Calidad y rendimiento | `63402fa` | Suite `test/widget/` (`20` pruebas), cobertura `90.83 %`, perfilado `--profile` y optimización `hasDateBounds` (`55.2×`) | `dashboard_calculator.dart`, `test/widget/*.dart` | `138/138` totales · benchmark 1 000 mov. (`9.380 ms` → `0.170 ms`) | Completado |
| H5b · Seguridad y release | `fe98066` | Permiso `INTERNET`, firma condicional en Gradle, `key.properties.example`, `.gitignore`, AAB firmado y `docs/` | `AndroidManifest.xml`, `build.gradle.kts`, `.gitignore`, `docs/`, `README.md` | `tool/verificar_entrega.sh --coverage` (`0` fallos) + `jarsigner -verify` | Completado |
| Cierre · Auditoría P9 | `v2.0.0-rc2` | Revisión adversarial del diff completo, recompilación de AAB desde `HEAD` (`H-01`), ajuste documental (`H-02`) y etiqueta remota | `docs/`, `README.md`, `app-release.aab` | `138/138`, `90.83 %`, `Fallos: 0`, SHA-256 actualizado | Completado |

### Estado verificado de las pruebas y cobertura

```text
test/acceptance/   46 pruebas   ✓ 46/46 en verde (intactas)
test/base/         72 pruebas   ✓ 72/72 en verde (30 iniciales + 42 propias)
test/widget/       20 pruebas   ✓ 20/20 en verde (flujos UI, router reactivo y benchmark)
─────────────────────────────────────────────────────────────────────────────────────────
TOTAL             138 pruebas   ✓ 138/138 en verde · flutter analyze: No issues found!
```

Cobertura medida con `flutter test --coverage` (`coverage/lcov.info`):

| Capa | Líneas cubiertas | Total líneas | Porcentaje |
|---|---:|---:|---:|
| Dominio | 136 | 143 | `95.10 %` |
| Datos | 223 | 257 | `86.77 %` |
| Presentación | 935 | 1 009 | `92.67 %` |
| Core / App | 152 | 183 | `83.06 %` |
| **Total global** | **1 446** | **1 592** | **`90.83 %`** |

## Verificación de la entrega

```bash
bash tool/verificar_entrega.sh              # analyze + tests + comprobaciones
bash tool/verificar_entrega.sh --coverage   # además mide cobertura (>= 70 %)
bash tool/verificar_entrega.sh --skip-tests # solo comprobaciones estáticas
```

Resultado verificado el `28/12/2026` con `--coverage`: **`0` fallos, `2` avisos**
(aviso 1: `lcov` no está instalado en Windows y el script calculó automáticamente
la cobertura con `awk`; aviso 2: existencia local de `android/key.properties`,
verificado como ignorado en `.gitignore`).

El script valida:

- `flutter analyze` sin observaciones y suite completa (`138/138`) en verde;
- cobertura de líneas >= `70 %` (`90.83 %` alcanzado);
- `firestore.rules` sin comodín global ni `if true`, con aislamiento por `uid`;
- `android.permission.INTERNET` en el manifiesto principal;
- `android/key.properties.example`, firma condicional en Gradle y exclusiones en `.gitignore`;
- existencia de `docs/checklist_publicacion.md`, `docs/seguridad.md`, `docs/rendimiento.md` y presencia de `app-release.aab`;
- ausencia de patrones evidentes de credenciales de API o claves privadas en archivos versionables.

## Firebase (H3 y H5)

Para ejecutar contra un proyecto Firebase real en entorno local:

1. Crea o selecciona el proyecto en <https://console.firebase.google.com/> (en pruebas locales se reutilizó el proyecto académico `unsaac-wallet`).
2. Registra la app Android con `applicationId` `pe.edu.unsaac.wallet_unsaac`.
3. Habilita **Authentication → Correo electrónico/contraseña** y crea **Cloud Firestore** en modo producción.
4. Ejecuta `flutterfire configure` seleccionando Android (genera localmente `lib/firebase_options.dart` y `android/app/google-services.json`, ambos sin subir credenciales reales a Git).
5. Despliega las reglas: `firebase deploy --only firestore:rules`.
6. Ejecuta `flutter run --dart-define=USE_FIREBASE=true`.

Modelo de datos:

```text
users/{uid}/transactions/{txId}
  title:    string (1..100 caracteres no vacíos)
  category: string (1..60 caracteres no vacíos)
  amount:   number (> 0 y <= 1 000 000)
  type:     "income" | "expense"
  date:     Timestamp
```

No se versionan `android/app/google-services.json`, `android/key.properties`,
`*.jks`, `*.keystore`, `*.p12`, `.env`, cuentas de servicio ni contraseñas. En el
repositorio público `lib/firebase_options.dart` conserva los marcadores de
posición `REEMPLAZAR_...` para evitar exposición de identificadores/claves del
proyecto en Git.

### Emulador de Cloud Firestore (verificación en vivo)

```bash
firebase emulators:start --only firestore
```

El archivo `firebase.json` declara los puertos de Auth (`9099`), Firestore (`8080`)
y UI (`4000`). Sobre el emulador local (`127.0.0.1:8080`, `demo-unsaac-wallet`)
se ejecutaron **16/16 pruebas en vivo** contra `firestore.rules` verificando CRUD
del dueño (`HTTP 200`), bloqueo cruzado `user-a`/`user-b` (`HTTP 403`), bloqueo
anónimo (`HTTP 403`), rechazo de 6 payloads inválidos (`HTTP 403`) y denegación
por defecto en rutas ajenas `/public/doc1` y `/users/user-a` (`HTTP 403`).

## Clima (H4)

Se consume la API pública de Open-Meteo sin API key (<https://open-meteo.com/en/docs>):

```text
GET https://api.open-meteo.com/v1/forecast
  ?latitude=-13.5318
  &longitude=-71.9675
  &current=temperature_2m,wind_speed_10m,weather_code
  &timezone=America/Lima
```

`HttpWeatherRepository` inyecta `http.Client` y `timeout` (`8 s`), y traduce
errores de transporte, timeout, HTTP y formato a excepciones de dominio. En
medición real contra Open-Meteo (Cusco: `11.7 °C`, viento `2.4 km/h`), el tiempo
de respuesta fue **`781 ms`** en frío (DNS + TLS) y **`174.5 ms`** promedio en
tibio (`176 ms`, `173 ms`) con un payload de **`432 bytes`**.

## Compilación release y firma Android (H5)

1. Copia `android/key.properties.example` como `android/key.properties` (ignorado en `.gitignore`) y apunta `storeFile` a tu almacén `.jks` ubicado **fuera del repositorio** (p. ej. `../../keystore_privado/wallet-unsaac.jks`).
2. Compila el Android App Bundle firmado (en Windows con unidades `C:` y `D:`, desactiva la compilación incremental de Kotlin para evitar conflictos de rutas relativas):

```bash
GRADLE_OPTS='-Dorg.gradle.project.kotlin.incremental=false' flutter build appbundle --release
```

Artefacto generado y verificado (`28/12/2026`, recompilado desde `HEAD` tras auditoría P9):

- **Ruta local:** `build/app/outputs/bundle/release/app-release.aab` (copia de resguardo fuera del repo en `../wallet_unsaac_v2.0.0-rc2_release.aab`).
- **Tamaño:** **`53.51 MB`** (`56,112,759 bytes`).
- **SHA-256:** `5D454CE8EDDC91BF7DB5C5DE9263ED023C4D26C1A091ABBE8218148479B845CA`.
- **Verificación de firma:** `jarsigner -verify` → `jar verified.`; `keytool -printcert` → `CN=Edmil Jampier Saire Bustamante, OU=EPIIS, O=UNSAAC, L=Cusco, ST=Cusco, C=PE` (`SHA384withRSA`, clave RSA 2048).
- **Distribución:** alcance estrictamente académico; **no publicado en Google Play Store**.

## Flujo de trabajo Git

```bash
git switch release/2.0-rc2
git log --oneline
# fe98066 chore(release): manifest INTERNET, firma condicional, .gitignore y documentación
# 63402fa test: amplía suite de widgets (90.8 % cobertura) y optimiza DashboardCalculator
# f60fe19 feat(dashboard): cálculo con filtros y gráficas PieChart y BarChart
# 6c23e96 feat(weather): cliente REST Open-Meteo con excepciones de dominio y reintento
# 9e49732 feat(firestore): repositorio por usuario, batch y reglas de aislamiento
# 3cfefd2 feat(auth): restaura sesión, mapea errores y protege rutas con authRedirect
# db028fe feat(wallet): implementa MovementUpdated, manejo de errores y stream reiniciable
# b5bbb04 chore: línea base del release candidate 2.0

git tag -a v2.0.0-rc2 -m "Release candidate 2 de Wallet UNSAAC"
git push origin release/2.0-rc2 --tags
```

## Documentación de apoyo

- `docs/ARQUITECTURA.md` y `docs/arquitectura.png`: mapa de capas, flujos y decisiones técnicas.
- `docs/checklist_publicacion.md`: checklist de release verificado con evidencias reales.
- `docs/seguridad.md`: revisión de seguridad, reglas Firestore, OWASP MASVS y verificación de secretos.
- `docs/rendimiento.md`: perfilado `--profile` (`emulator-5554`), memoria PSS y benchmark de `DashboardCalculator`.
- `docs/bitacora_prompts.md`: registro cronológico de prompts (`P0`–`P9`) e iteraciones de reparación (`P2-R1`, `P4-R1`, `P6-R1`, `P7-R1`).

## Limitaciones conocidas del release candidate 2.0

- **Modo demo por defecto:** el arranque estándar usa repositorios en memoria y muestra credenciales demo en `AuthPage` para facilitar la evaluación sin servidor; para producción se recomienda ocultar el bloque demo cuando `USE_FIREBASE=true`.
- **Configuración de Firebase fuera de Git:** `lib/firebase_options.dart` conserva los marcadores `REEMPLAZAR_...` en el repositorio público y `google-services.json` está excluido; quien ejecute el modo Firebase debe correr `flutterfire configure` localmente.
- **Sin publicación en Google Play:** el AAB firmado se validó criptográficamente de forma local, pero no se subió a pista interna ni producción de Play Console.
- **Perfilado en emulador:** las métricas de arranque (`1,220.93 ms`), frames (`96.38 %` raster <= `16.67 ms`, `0.00 %` jank UI) y memoria (`138.05→139.77 MiB`) se midieron en emulador `x86_64` (Android 16) y no en hardware físico de gama baja.
- **Seguridad y escalabilidad futuras:** no incluye Firebase App Check, MFA, *certificate pinning* ni paginación / `SliverList.builder` para miles de movimientos simultáneos en `WalletHomePage`.

## Uso de IA

El desarrollo siguió el método Devin con **Antigravity (Google / Gemini)**
mediante prompts estructurados por contexto, alcance, criterios verificables y
auditoría adversarial previa a cada commit. Todas las interacciones relevantes,
correcciones (`P2-R1`, `P4-R1`, `P6-R1`, `P7-R1`) y evidencias de verificación
están trazadas en `docs/bitacora_prompts.md` y en el Anexo A del informe, sin
incluir secretos ni datos personales de terceros.
