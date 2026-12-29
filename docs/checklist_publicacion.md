# Checklist de publicación — Wallet UNSAAC RC 2

- **Proyecto:** Wallet UNSAAC (`pe.edu.unsaac.wallet_unsaac`, versión `2.0.0+2`)
- **Estudiante:** Edmil Jampier Saire Bustamante (Código `174449`, modalidad individual) · EPIIS – UNSAAC · Semestre 2026-II
- **Rama / etiqueta:** `release/2.0-rc2` · `v2.0.0-rc2`
- **Alcance académico:** generación y verificación criptográfica del App Bundle (`app-release.aab`) firmado localmente; **no se publica en Google Play Store**.

## 1. Versión y configuración

- [x] `pubspec.yaml` declara `version: 2.0.0+2` y el `versionCode` (`2`) es mayor que el de la entrega anterior (`1`).
- [x] `applicationId` es `pe.edu.unsaac.wallet_unsaac` (verificado en `android/app/build.gradle.kts` y en el manifiesto fusionado release).
- [x] `minSdk` (`24`, Android 7.0 Nougat), `targetSdk` (`36`, Android 16) y `compileSdk` (`36`, valores heredados de `flutter.*` en Flutter `3.44.9`) están verificados en el manifiesto fusionado release y explicados en el informe.
- [x] El permiso `android.permission.INTERNET` está en `android/app/src/main/AndroidManifest.xml` (no solo en debug/profile).
- [x] La app funciona en el emulador `sdk_gphone64_x86_64` (`emulator-5554`, Android 16 / API 36) con `flutter run` / `flutter run --profile` y compila en release con `GRADLE_OPTS='-Dorg.gradle.project.kotlin.incremental=false' flutter build appbundle --release`.

## 2. Firma y AAB

- [x] `android/key.properties.example` documenta las variables necesarias (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`) sin secretos reales.
- [x] `android/key.properties` y el almacén de claves RSA 2048 (`../keystore_privado/wallet-unsaac.jks`) existen **solo** en el equipo local; no están versionados (verificado con `git check-ignore -v` y `git ls-files`).
- [x] `android/app/build.gradle.kts` configura `signingConfigs.release` y lo usa en `buildTypes.release` cuando hay credenciales válidas (con respaldo `debug` y advertencia explícita vía `logger.warn(...)` si faltan).
- [x] `.gitignore` excluye `android/key.properties`, `key.properties`, `*.jks`, `*.keystore`, `*.p12`, `android/keystore/`, `android/app/google-services.json`, `google-services.json`, `.env` y `.env.*`.
- [x] `GRADLE_OPTS='-Dorg.gradle.project.kotlin.incremental=false' flutter build appbundle --release` generó (recompilado tras `63402fa`/`fe98066` en cierre P9) `build/app/outputs/bundle/release/app-release.aab` (**`53.51 MB`**, `56,112,759 bytes`, SHA-256 `5D454CE8EDDC91BF7DB5C5DE9263ED023C4D26C1A091ABBE8218148479B845CA`; copia externa en `../wallet_unsaac_v2.0.0-rc2_release.aab`). La opción `GRADLE_OPTS` resuelve la compilación incremental de Kotlin entre unidades `C:` y `D:` en Windows.
- [x] El AAB se verificó criptográficamente con `jarsigner -verify` (`jar verified.`) y `keytool -printcert` (`CN=Edmil Jampier Saire Bustamante, OU=EPIIS, O=UNSAAC, L=Cusco, ST=Cusco, C=PE`, algoritmo `SHA384withRSA`), y la aplicación se instaló y validó en `emulator-5554` en modo `debug` y `--profile`. *(No se usó `bundletool` para despliegue en Play Store por alcance académico).*

## 3. Firebase y seguridad

- [x] Corren las reglas de `firestore.rules` y se probaron en vivo con dos usuarios distintos (`user-a` y `user-b`), usuario anónimo, 6 payloads inválidos y rutas fuera de subcolección en Cloud Firestore Emulator (`127.0.0.1:8080`, `demo-unsaac-wallet`): **16/16 pruebas aprobadas** (`../capturas/h3_reglas_emulador.png`).
- [x] No hay reglas globales `allow read, write: if true` ni comodines (`match /{document=**}`).
- [x] No hay `google-services.json`, cuentas de servicio, contraseñas ni claves privadas en el repositorio (`git ls-files` limpio y `tool/verificar_entrega.sh` sin hallazgos).
- [x] Las claves de Firebase se tratan como públicas y la autorización real está en las reglas y en Auth (`lib/firebase_options.dart` conserva marcadores `REEMPLAZAR_...` en el repositorio público; el proyecto `unsaac-wallet` se reutiliza solo localmente).
- [x] El cierre de sesión limpia el estado (`ValueKey('session-$sessionKey')` en `WalletApp`) y redirige al login (`authRedirect` + `GoRouterRefreshStream`).
- [x] `flutter analyze` termina sin observaciones (`No issues found!`).

## 4. Contenido de tienda (si aplica)

> **Nota de alcance:** La aplicación **no se publica en Google Play Store** (ni en producción ni en pista interna); los ítems dependientes de Google Play Console permanecen sin marcar porque no aplican a la entrega académica.

- [ ] Nombre de la app, descripción corta y descripción completa en Google Play Console *(no aplica: sin publicación en Play Store; metadatos documentados en el informe)*.
- [ ] Ícono y gráfico promocional cargados en consola *(no aplica: sin publicación en Play Store)*.
- [ ] Clasificación de contenido y público objetivo en consola *(no aplica: sin publicación en Play Store)*.
- [ ] Política de privacidad y formulario de **Seguridad de los datos** en consola *(no aplica: sin publicación en Play Store)*.
- [x] Capturas de pantalla actualizadas (`../capturas/app_01_login.png` a `app_07_weather_error.png`, `devtools_rendimiento.png`, `h3_reglas_emulador.png`, `arquitectura.png`, `integracion_flujo.png`).
- [ ] Ficha revisada por el docente antes de subir a pista interna *(no aplica: no se sube a pista interna)*.

## 5. Evidencias para el informe

| Evidencia | Archivo o captura | Estado |
|---|---|---|
| `flutter analyze` | Salida `No issues found!` vía `bash tool/verificar_entrega.sh --coverage` | Verificado (`0` issues) |
| `flutter test` | **138/138** pruebas en verde (`46` aceptación + `72` base + `20` widget) | Verificado (`100 %`) |
| Cobertura | `coverage/lcov.info`: **`90.83 %`** (`1 446 / 1 592` líneas; Dominio `95.10 %`, Datos `86.77 %`, Presentación `92.67 %`, Core/App `83.06 %`) | Verificado (`>= 70 %`) |
| Reglas probadas | `firestore.rules`, `../capturas/h3_reglas_emulador.png` (**16/16** en Firestore Emulator `127.0.0.1:8080`) y `test/acceptance/hito3_rules_test.dart` (`2/2`) | Verificado |
| AAB firmado | `build/app/outputs/bundle/release/app-release.aab` (`53.51 MB`, `56,112,759 bytes`, SHA-256 `5D454CE8EDDC91BF7DB5C5DE9263ED023C4D26C1A091ABBE8218148479B845CA`, `jarsigner -verify`: `jar verified.`, copia en `../wallet_unsaac_v2.0.0-rc2_release.aab`) | Verificado |
| Instalación en dispositivo | Ejecución y perfilado en `emulator-5554` (Android 16 / API 36), `../capturas/app_01_login.png`–`app_07_weather_error.png` y `../capturas/devtools_rendimiento.png` | Verificado |
| Revisión de seguridad | `docs/seguridad.md` (OWASP MASVS, Firestore, secretos y hallazgos) | Completo |

## 6. Cierre

- [x] `README.md` actualizado con estado final, comandos verificados y limitaciones.
- [x] `docs/seguridad.md`, `docs/rendimiento.md` y `docs/bitacora_prompts.md` completos.
- [x] Tag `v2.0.0-rc2` creado y publicado en el remoto (`https://github.com/milith0kun/wallet-unsaac-epl-uii`, rama `release/2.0-rc2`) tras auditoría adversarial P9.
- [x] Informe PDF y DOCX editable generados según la plantilla común (`EPL-UII_Informe_SaireBustamante_174449.pdf/.docx`).
- [x] Guion y preguntas de defensa individual preparados (5 minutos, Anexo D del informe).
