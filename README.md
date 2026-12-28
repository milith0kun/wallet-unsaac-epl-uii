# Wallet UNSAAC — código base de la EPL-UII

Proyecto Flutter del curso **Desarrollo de Software II (IF616BIN)** de la
Escuela Profesional de Ingeniería Informática y de Sistemas de la UNSAAC.
Es el punto de partida de la **Evaluación Práctica de Laboratorio de la
Unidad II (EPL-UII)**: «Wallet UNSAAC: del prototipo al producto».

- **Versión:** `2.0.0+2` (release candidate 2).
- **Plataforma:** Android (`pe.edu.unsaac.wallet_unsaac`).
- **Entorno verificado:** Flutter 3.44.9 · Dart 3.12.2.
- **Estado inicial:** la app arranca en modo demo, `flutter analyze` está
  limpio y las pruebas base pasan. Las pruebas de aceptación de los hitos 1 a 4
  fallan en su mayoría a propósito (41 de 46; 5 ya pasan como línea base
  parcial): son la especificación ejecutable de la evaluación.

> Este repositorio **no contiene la solución**. Los `TODO(hitoN)` marcan los
> puntos que debes completar con ayuda de la guía y de la IA generativa. Lee la
> guía antes de pedir código: el método Devin exige contexto, alcance,
> criterios de aceptación y verificación.

## Inicio rápido

Requisitos: Flutter 3.44.9 o superior (canal estable), Dart 3.12.0 o superior,
Android Studio con SDK de Android y un emulador/dispositivo; Git.

```bash
flutter pub get
flutter analyze
flutter test test/base          # línea base: debe pasar
flutter test test/acceptance    # hitos pendientes: falla al inicio
flutter run                      # modo demo, sin Firebase
```

Credenciales del modo demo: `demo@unsaac.edu.pe` / `demo1234`.

### Modos de ejecución

| Modo | Comando | Comportamiento |
|---|---|---|
| Demo (por defecto) | `flutter run` | Auth y billetera en memoria; clima real de Open-Meteo. |
| Demo sin red | `flutter run --dart-define=USE_LIVE_WEATHER=false` | Clima de respaldo de Cusco. |
| Firebase | `flutter run --dart-define=USE_FIREBASE=true` | Firebase Auth + Cloud Firestore reales. Requiere `flutterfire configure`. |

Si `USE_FIREBASE=true` pero `lib/firebase_options.dart` conserva los
marcadores `REEMPLAZAR_...`, la app se detiene con un mensaje explícito.

## Arquitectura

El proyecto se organiza por funcionalidades y respeta la regla de dependencia
unidireccional:

```text
presentation  →  domain  ←  data
      │             │
      └──── core ───┘
```

- `domain`: entidades, contratos de repositorio, errores y cálculos puros. No
  importa Flutter, Firebase ni HTTP.
- `data`: adaptadores (memoria, Firestore, HTTP), mappers y excepciones de
  infraestructura. Implementan los contratos de `domain`.
- `presentation`: pantallas, widgets y blocs. No acceden a Firebase ni a
  `http`; leen repositorios inyectados.
- `core`: tema, rutas, configuración, utilidades y widgets transversales.
- `app.dart` y `app_dependencies.dart`: composición e inyección. El único lugar
  que decide entre demo y Firebase.

Mapa de carpetas:

```text
lib/
├── main.dart                      # bootstrap de dependencias y runApp
├── app.dart                       # providers, GoRouter y MaterialApp
├── app_dependencies.dart          # demo vs Firebase; clima real vs demo
├── firebase_options.dart          # plantilla de flutterfire configure
├── core/
│   ├── config/                    # AppConfig, FirebaseBootstrap
│   ├── router/                    # rutas, authRedirect, refresh stream
│   ├── theme/                     # Material 3 + ThemeCubit
│   └── utils/                     # formato de soles y fechas
├── features/
│   ├── auth/                      # entidad, repo, AuthBloc y pantallas
│   ├── wallet/                    # movimientos, resumen, BLoC y CRUD
│   ├── weather/                   # Open-Meteo, excepciones, WeatherBloc
│   ├── dashboard/                 # cálculo, filtros y gráficas
│   └── navigation/                # HomeShell con NavigationBar
├── firestore.rules                # reglas (inseguras al inicio)
├── firebase.json                  # emuladores y deploy de reglas
└── tool/verificar_entrega.sh      # verificación automática de la entrega
```

Decisiones relevantes:

1. **Repositorio reactivo.** `WalletRepository.watchSummary()` emite el estado
   vigente y cada cambio; las escrituras no devuelven el resumen. El bloc usa
   `emit.forEach` y el stream es la fuente de verdad.
2. **BLoC por encima de la UI.** La pantalla no calcula saldos ni filtros; el
   dominio (`WalletSummary`, `DashboardCalculator`) lo hace y se prueba sin
   widgets.
3. **Rutas protegidas declarativas.** `authRedirect` es una función pura y
   `GoRouter` la reevalúa con `refreshListenable`; el cierre de sesión expulsa
   del área privada sin navegación manual.
4. **Firestore aislado por usuario.** La ruta `users/{uid}/transactions` se
   deriva de la sesión; las reglas deben exigir `request.auth.uid == uid`.
5. **Modo demo primero.** El laboratorio debe poder ejecutarse sin credenciales
   ni conexión; los adaptadores reales se activan por `--dart-define`.
6. **Inyección por constructor.** Blocs y repositorios reciben sus dependencias
   por constructor, lo que permite pruebas deterministas con `bloc_test`,
   `mocktail` y `fake_cloud_firestore`.

## Mapa de trabajo (TODOs y pruebas de aceptación)

| Hito | Sesiones | Qué falta | Archivos clave | Pruebas de aceptación |
|---|---|---|---|---|
| H1 · Arquitectura y BLoC | S1–S2, S6 | `MovementUpdated`, manejo de errores de stream y operaciones | `movements_bloc.dart` | `test/acceptance/hito1_movements_bloc_test.dart` |
| H2 · Acceso y rutas | S3–S4 | `AuthStarted`, `AuthErrorMapper`, `authRedirect` y cableado | `auth_bloc.dart`, `auth_error_mapper.dart`, `auth_redirect.dart`, `app_router.dart` | `test/acceptance/hito2_auth_router_test.dart` |
| H3 · Firestore y reglas | S5–S6 | `FirestoreWalletRepository`, `firestore.rules`, pruebas de aislamiento | `firestore_wallet_repository.dart`, `firestore.rules`, `movement_mapper.dart` | `test/acceptance/hito3_firestore_repository_test.dart`, `test/acceptance/hito3_rules_test.dart` |
| H4 · REST y panel | S7–S8 | Manejo de errores HTTP, reintento, cálculo de panel y gráficas | `http_weather_repository.dart`, `weather_bloc.dart`, `dashboard_calculator.dart`, `category_chart.dart`, `monthly_chart.dart` | `test/acceptance/hito4_weather_test.dart`, `test/acceptance/hito4_dashboard_test.dart` |
| H5 · Calidad y release | S9–S10 | Pruebas nuevas, cobertura, manifest, firma, documentación y checklist | `AndroidManifest.xml`, `build.gradle.kts`, `.gitignore`, `docs/`, `README.md` | `tool/verificar_entrega.sh` + evidencias |

> La guía de la EPL-UII asigna un prompt efectivo (P0–P9) a cada hito. No
> empieces a programar sin leer el contexto y los criterios de aceptación.

### Estado esperado de las pruebas

```text
test/base/       30 pruebas   ✓ pasan desde el inicio
test/acceptance/ 46 pruebas   ✗ 41 fallan al inicio · 5 pasan (línea base parcial)
```

Al terminar, `flutter test` debe ejecutar **toda** la suite sin fallos. Las
pruebas de aceptación no son un adorno: definen el comportamiento mínimo
observable. Si una prueba no cubre un caso que consideras importante, agrega
la tuya en `test/base/` o en un archivo nuevo y documéntala en el informe.

## Verificación de la entrega

```bash
./tool/verificar_entrega.sh              # analyze + tests + comprobaciones
./tool/verificar_entrega.sh --coverage   # además mide cobertura
./tool/verificar_entrega.sh --skip-tests # solo comprobaciones estáticas
```

El script verifica, entre otros:

- `flutter analyze` sin observaciones y suite completa en verde;
- `firestore.rules` sin comodín global ni `if true`, con aislamiento por uid;
- `android.permission.INTERNET` en el manifiesto principal;
- `android/key.properties.example`, firma condicional en Gradle y `.gitignore`;
- existencia y contenido mínimo de los documentos de release, seguridad y
  rendimiento;
- ausencia de patrones de credenciales evidentes (`AIza...`, claves privadas).

La cobertura se genera con `flutter test --coverage`; el resumen se obtiene con
`lcov --summary coverage/lcov.info` (si `lcov` está instalado) o revisando
`coverage/lcov.info`. Objetivo de la evaluación: **≥ 70 % de líneas** y pruebas
significativas en los flujos críticos.

## Firebase (H3 y H5)

1. Crea el proyecto en <https://console.firebase.google.com/>.
2. Registra la app Android con `applicationId` `pe.edu.unsaac.wallet_unsaac`.
3. Habilita **Authentication → Correo electrónico/contraseña**.
4. Crea **Cloud Firestore** en modo producción.
5. Ejecuta `flutterfire configure` y selecciona el proyecto y Android. Esto
   reemplaza `lib/firebase_options.dart` y puede generar
   `android/app/google-services.json`.
6. Despliega las reglas: `firebase deploy --only firestore:rules` (requiere
   `firebase-tools` y sesión iniciada). También puedes pegarlas en la consola.
7. Ejecuta `flutter run --dart-define=USE_FIREBASE=true`.

Modelo de datos:

```text
users/{uid}/transactions/{txId}
  title:    string
  category: string
  amount:   number (siempre positivo)
  type:     "income" | "expense"
  date:     Timestamp
```

No se versionan `android/app/google-services.json`, `android/key.properties`,
`*.jks`, `*.keystore`, cuentas de servicio ni contraseñas. `firebase_options.dart`
contiene claves públicas de identificación; la autorización real vive en las
reglas y en Firebase Auth.

### Emulador opcional

Si tienes Firebase CLI y Java:

```bash
firebase emulators:start --only auth,firestore
```

El archivo `firebase.json` ya declara los puertos de Auth (9099), Firestore
(8080) y UI (4000). Para conectar la app al emulador debes agregar la
inicialización de emuladores en `main.dart` o en una variante de bootstrap;
no es obligatorio para la evaluación.

## Clima (H4)

Se usa la API pública de Open-Meteo, sin API key:

```text
GET https://api.open-meteo.com/v1/forecast
  ?latitude=-13.5318
  &longitude=-71.9675
  &current=temperature_2m,wind_speed_10m,weather_code
  &timezone=America/Lima
```

La documentación oficial está en <https://open-meteo.com/en/docs>. El cliente
`HttpWeatherRepository` recibe `http.Client` y `timeout` por constructor para
poder probarse con `MockClient`. La tarjeta del panel muestra carga, éxito y
error con acción de reintento.

## Flujo de trabajo Git sugerido

```bash
# Si el repositorio aún no está inicializado:
git init
git add .
git commit -m "chore: línea base del release candidate 2.0"

git switch -c release/2.0-rc2
# commits atómicos por hito; mensajes en imperativo y con alcance
git commit -m "feat(wallet): implementa MovementUpdated y manejo de errores"
# ...
git tag -a v2.0.0-rc2 -m "Release candidate 2 de Wallet UNSAAC"
git push origin release/2.0-rc2 --tags
```

El informe debe poder rastrear cada cambio a un commit, un prompt y una prueba.
Evita un único commit gigante: impide evaluar el proceso y la autoría.

## Documentación de apoyo

- `docs/ARQUITECTURA.md`: mapa detallado de capas, flujos y decisiones.
- `docs/checklist_publicacion.md`: checklist de release que debes completar.
- `docs/seguridad.md`: revisión de seguridad y reglas (plantilla).
- `docs/rendimiento.md`: evidencia de perfilado con DevTools (plantilla).
- `docs/bitacora_prompts.md`: registro de prompts y correcciones (plantilla).
- `../01_Guia_Evaluacion/`: guía con el método Devin, prompts P0–P9 y
  criterios de aceptación.
- `../02_Plantilla_Informe/`: formato común del informe.
- `../04_Rubrica/`: rúbrica analítica de 100 puntos.

## Limitaciones conocidas del estado inicial

- El botón de editar abre el formulario, pero `MovementUpdated` aún no está
  implementado en el bloc.
- Al reiniciar la app, la sesión no se restaura (`AuthStarted` pendiente).
- Las rutas privadas son accesibles sin sesión (`authRedirect` pendiente).
- En modo Firebase, el repositorio de Firestore lanza `UnimplementedError` y
  las reglas están abiertas.
- El clima colapsa todos los errores en un mensaje genérico y el botón
  «Reintentar» aún no recarga.
- El panel muestra totales, pero sin filtros efectivos, categorías ni gráficas.
- No hay firma de release ni permiso de Internet en el manifiesto principal.
- No se incluyen credenciales ni proyecto Firebase real.

Cada limitación corresponde a un hito y a un prompt de la guía. Al terminarlos,
actualiza este README y los documentos de `docs/` con tus resultados reales.

## Uso de IA

La evaluación permite Devin (devin.ai, Cognition) u otra IA generativa. No se
califica la marca, sino el método: contexto, alcance, criterios verificables,
iteración y revisión humana. Guarda cada prompt relevante, la respuesta
resumida, lo que aceptaste o rechazaste y cómo lo verificaste. La plantilla de
informe tiene una sección y una bitácora para ello. No pegues secretos,
credenciales ni datos personales en un chat de IA.
