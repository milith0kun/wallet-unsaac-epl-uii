# Informe breve de rendimiento — Wallet UNSAAC RC 2

- **Proyecto:** Wallet UNSAAC (`pe.edu.unsaac.wallet_unsaac`, versión `2.0.0+2`)
- **Responsable:** Edmil Jampier Saire Bustamante (Código `174449`) · EPIIS – UNSAAC · Semestre 2026-II
- **Rama / commit de referencia:** `release/2.0-rc2` · optimización en `63402fa`

## 1. Entorno de medición

| Elemento | Valor |
|---|---|
| Dispositivo / emulador | Android Emulator `sdk_gphone64_x86_64` (`emulator-5554`, `1080×2400 @ 420 dpi`) sobre Windows 11 |
| Versión de Android | Android 16 (API 36) |
| Flutter / Dart | Flutter `3.44.9` · Dart `3.12.2` · DevTools `2.57.0` |
| Modo (debug / profile / release) | `profile` (`flutter run --profile --trace-startup`) para arranque, timeline de frames y memoria; `release` para tamaño de AAB; Dart VM para microbenchmark de `DashboardCalculator` |
| Fecha de medición | `28/12/2026` |

## 2. Escenarios observados

| Escenario | Acción del usuario | Métrica observada | Captura |
|---|---|---|---|
| Arranque e inicio de sesión | Lanzamiento en frío en modo `--profile` hasta primer frame rasterizado y acceso en `AuthPage` | `timeToFrameworkInit`: **`383.87 ms`** · `timeToFirstFrame`: **`1,127.54 ms`** · `timeToFirstFrameRasterized`: **`1,220.93 ms`** (< 2,000 ms, fuente `build/start_up_info.json`). | `../capturas/app_01_login.png`, `../capturas/devtools_rendimiento.png` |
| Carga de la billetera | Autenticación y suscripción inicial a `MovementsBloc` con render de `BalanceCard` y movimientos | Memoria tras navegación inicial (`dumpsys meminfo`): TOTAL PSS **`138.05 MiB`**. Render inmediato sin bloqueos en hilo UI. | `../capturas/app_02_wallet.png` |
| Alta/edición de movimiento | Apertura de `MovementFormPage`, validación de formulario y actualización reactiva en lista | Propagación instantánea vía stream `watchSummary()`. En la sesión perfilada (`N = 359` frames), hilo UI: P50 **`1.04 ms`**, P90 **`1.95 ms`**, P95 **`5.38 ms`**, P99 **`6.45 ms`**, máx. **`8.03 ms`** (**`0 / 359` jank UI, `0.00 %`**). | `../capturas/app_03_movement_form.png` |
| Navegación al panel | Cambio de pestañas (`NavigationBar`), scroll continuo y activación de tema oscuro en `ProfilePage` | Dart VM Service Timeline (`N = 359` frames): Raster Impeller OpenGLES P50 **`2.01 ms`**, P90 **`6.69 ms`**, P95 **`16.07 ms`**, P99 **`17.38 ms`** (**`96.38 %`** <= 16.67 ms; `13 / 359` frames > 16.67 ms en GPU virtualizada). Memoria tras uso intensivo: TOTAL PSS **`139.77 MiB`** (`+1.72 MiB`, estable sin fuga). | `../capturas/app_04_dashboard.png`, `../capturas/app_06_profile.png`, `../capturas/devtools_rendimiento.png` |
| Gráficas con 10–30 movimientos (y estrés de 1 000) | Filtrado por tipo/periodo, cambio a filtro vacío y render de `CategoryChart` (`PieChart`) y `MonthlyChart` (`BarChart`) | Sin desbordamientos ni en pantallas de `320 px` (verificado con widget tests). Microbenchmark `DashboardCalculator.calculate` (1 000 movimientos, 100 corridas en caliente): mediana **`0.170 ms`** sin filtro (antes `9.380 ms`) y **`6.801 ms`** con filtro de 6 meses. | `../capturas/app_04b_dashboard_charts.png`, `../capturas/app_05_dashboard_ingresos_vacio.png` |
| Error de clima + reintento | Consulta HTTPS real a Open-Meteo (Cusco: `11.7 °C`, viento `2.4 km/h`) y manejo de error + botón «Reintentar» | Latencia real Open-Meteo: **`781 ms`** frío (DNS + TLS), **`176 ms`** y **`173 ms`** tibio (promedio tibio **`174.5 ms`**), payload **`432 bytes`**, timeout configurado **`8 s`**. Estado de error y reintento sin congelar UI. | `../capturas/app_07_weather_error.png` |

## 3. Hallazgos y correcciones

| N.º | Hallazgo | Evidencia | Cambio aplicado | Antes / después |
|---|---|---|---|---|
| 1 | `DashboardCalculator.calculate` invocaba `dateOnly(movement.date)` (instanciando un `DateTime` por elemento) incluso cuando no había filtro de rango de fechas (`from == null && to == null`). | Microbenchmark sobre 1 000 movimientos (100 corridas en caliente) y análisis de `lib/features/dashboard/domain/services/dashboard_calculator.dart`. | Se introdujo la guarda booleana `hasDateBounds` (activa solo cuando `fromDay` o `toDay` no son nulos) omitiendo la normalización de fechas cuando no existe rango activo (commit `63402fa`). | **Antes:** mediana `9.380 ms` (prom. `10.164 ms`, P95 `15.140 ms`). **Después:** mediana `0.170 ms` (prom. `0.187 ms`, P95 `0.423 ms`) → **aceleración de 55.2× (`-98.2 %`)**. |
| 2 | Re-disparar `MovementsStarted` (botón «Actualizar» o `RefreshIndicator`) o `AuthStarted` con el transformer por defecto podía mantener suscripciones concurrentes en memoria. | Revisión adversarial `R-H1` sobre `movements_bloc.dart` y `WalletHomePage`/`DashboardPage`. | Se registró transformador puro `_restartable()` (semántica `switchMap`) sobre `emit.forEach` en `MovementsBloc` (`db028fe`) y `AuthBloc` (`3cfefd2`), garantizando cancelación previa. | **Antes:** riesgo de múltiples streams activos y reconstrucciones duplicadas. **Después:** exactamente 1 suscripción activa verificada en pruebas unitarias de regresión. |
| 3 | Ancho mínimo fijo de `8 px` en `MonthlyChart` provocaba solapamiento al crecer el número de meses en pantallas angostas (`320 px`), y existían 13 picos raster > `16.67 ms` en transiciones de gráficas sobre emulador. | Revisión adversarial `R-H4b` y trazas Impeller OpenGLES (`N = 359` frames). | Se ajustó `barWidth` adaptativo (piso `3.0 px`), formato de ejes adaptado a `appliedInterval` y cálculo unificado en `CategoryChart` (`f60fe19`). | UI thread mantenido en **`0 / 359` jank (`0.00 %`)**, **`96.38 %`** de frames raster <= `16.67 ms` en emulador y 0 overflows verificados en series de hasta 24 meses a `320 px`. |

Revisión explícita de prácticas de rendimiento Flutter:

- **Reconstrucciones (`BlocBuilder` / `BlocSelector`):** `WeatherCard` encapsula su propio `BlocBuilder<WeatherBloc, WeatherState>` evitando reconstruir todo `DashboardPage` al actualizar el clima; `WalletApp` solo reconstruye el árbol de sesión cuando cambia el `uid` autenticado o `ThemeMode`. Como mejora menor futura, `AuthPage` podría usar `BlocSelector<AuthBloc, AuthState, bool>` para reconstruir únicamente el botón de envío al cambiar `isLoading`.
- **Uso de `const` y widgets ligeros:** constructores `const` en eventos, estados, tarjetas vacías (`_EmptyWallet`, `_EmptyState`), `WeatherCard`, espaciadores e íconos, manteniendo bajo el costo de construcción (`UI P50 1.04 ms`).
- **Listas (`ListView` vs `ListView.builder`):** `WalletHomePage` utiliza `ListView` con `...movements.map(...)`, lo que ofrece excelente fluidez para el volumen típico de la evaluación sin jank en hilo UI; si el historial escalara a cientos de movimientos, se recomienda migrar a `CustomScrollView` con `SliverList.builder`.
- **Cálculo del panel:** `DashboardCalculator.calculate` es una función pura determinista sin llamadas a red ni a `DateTime.now()`. Tras la optimización `hasDateBounds` (`63402fa`), procesar 1 000 movimientos sin filtro toma `0.170 ms` (1.0 % del presupuesto de `16.67 ms` a 60 fps), evitando introducir cachés con estado innecesarias.
- **Animaciones de gráficas:** `PieChart` y `BarChart` de `fl_chart 1.3.0` operan dentro del presupuesto de UI (`máx. 8.03 ms`); los 13 frames raster > `16.67 ms` (`P99 17.38 ms`) ocurren durante transiciones iniciales sobre la GPU virtualizada del emulador.
- **Tamaño del AAB y dependencias:** `build/app/outputs/bundle/release/app-release.aab` ocupa **`53.51 MB` (`56,112,759 bytes`, SHA-256 `5D454CE8EDDC91BF7DB5C5DE9263ED023C4D26C1A091ABBE8218148479B845CA`)** al empaquetar las arquitecturas nativas (`armeabi-v7a`, `arm64-v8a`, `x86_64`), el motor Flutter/Impeller y los SDK de Firebase; Google Play entrega solo el *split* de la arquitectura del dispositivo. Todas las dependencias declaradas en `pubspec.yaml` (`flutter_bloc`, `go_router`, `equatable`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `http`, `fl_chart`, `cupertino_icons`) se utilizan activamente.

## 4. Pruebas de rendimiento

Comandos ejecutados y resultados verificados (`28/12/2026`):

```bash
flutter analyze
# Resultado: No issues found!

flutter test --coverage
# Resultado: 138/138 pruebas en verde (46 aceptación + 72 base + 20 widget)
# Cobertura (coverage/lcov.info): 90.83 % (1 446 / 1 592 líneas)
#   Dominio: 136/143 (95.10 %) · Datos: 223/257 (86.77 %)
#   Presentación: 935/1009 (92.67 %) · Core/App: 152/183 (83.06 %)

flutter run --profile --trace-startup
# Resultado en emulator-5554 (build/start_up_info.json):
#   timeToFrameworkInit: 383.87 ms
#   timeToFirstFrame: 1,127.54 ms
#   timeToFirstFrameRasterized: 1,220.93 ms

adb shell dumpsys meminfo pe.edu.unsaac.wallet_unsaac
# Resultado: TOTAL PSS 138.05 MiB (navegación inicial) -> 139.77 MiB (tras uso intensivo)
```

**Benchmark implementado (`DashboardCalculator` con 1 000 movimientos):**

- **Archivo de prueba:** `test/widget/weather_and_benchmark_test.dart` (grupo `Benchmark · DashboardCalculator con 1 000 movimientos`, commit `63402fa`), que verifica exactitud de totales, orden de categorías, 12 balances mensuales y presupuesto de tiempo tanto sin filtro como filtrado por tipo y periodo de 6 meses.
- **Resultados medidos (100 corridas en caliente en Dart VM):**
  - Sin filtro — **Antes:** mediana `9.380 ms` (prom. `10.164 ms`, P95 `15.140 ms`).
  - Sin filtro — **Después (`hasDateBounds`):** mediana **`0.170 ms`** (prom. `0.187 ms`, P95 `0.423 ms`) → **55.2× más rápido (`-98.2 %`)**.
  - Con filtro de 6 meses (`MovementType.expense`, `01/03/2026–31/08/2026`, `378` coincidencias): mediana **`6.801 ms`**.

## 5. Conclusión

- **Principal cuello de botella:** en lógica Dart, la normalización redundante de fechas en `DashboardCalculator.calculate` cuando no había rango activo (corregido); en ejecución sobre emulador, los picos de rasterización Impeller OpenGLES durante transiciones con gráficas (`13 / 359` frames > `16.67 ms`, P99 `17.38 ms`) y la latencia inicial DNS+TLS de Open-Meteo (`781 ms` en frío frente a `174.5 ms` en tibio).
- **Impacto de las correcciones:** reducción de **`-98.2 %`** (`55.2×`) en el cálculo del panel para 1 000 registros sin filtro, **`0.00 %` de jank en el hilo UI** (`359 / 359` frames <= `8.03 ms`), arranque en frío en **`1,220.93 ms`** (< 2 s) y memoria PSS estable (`138.05 MiB` → `139.77 MiB`) sin señales de fuga.
- **Limitaciones de la medición:** el perfilado gráfico y de memoria se realizó sobre emulador Android `x86_64` (Android 16 / API 36) en Windows 11, donde la virtualización OpenGLES introduce mayor variabilidad de rasterización que un dispositivo físico con GPU dedicada; asimismo, el estrés de 1 000 movimientos se validó a nivel de dominio en Dart VM y no sobre una lista renderizada de 1 000 widgets simultáneos.
