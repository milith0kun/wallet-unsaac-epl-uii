# Checklist de publicación — Wallet UNSAAC RC 2

> **Plantilla.** Complétala en el Hito 5 (prompt P8) con evidencia real.
> Marca `[x]` solo cuando exista una verificación reproducible. No publiques
> la app en Google Play de forma pública: el alcance académico es la pista de
> prueba interna o un AAB firmado. No incluyas credenciales en el repositorio.

## 1. Versión y configuración

- [ ] `pubspec.yaml` declara `version: 2.0.0+2` y el `versionCode` es mayor que
      el de la entrega anterior.
- [ ] `applicationId` es `pe.edu.unsaac.wallet_unsaac`.
- [ ] `minSdk`, `targetSdk` y `compileSdk` están explicados en el informe.
- [ ] El permiso `android.permission.INTERNET` está en
      `android/app/src/main/AndroidManifest.xml` (no solo en debug).
- [ ] La app funciona en un emulador o dispositivo con `flutter run` y en
      compilación release con `flutter build appbundle` (si el entorno lo
      permite).

## 2. Firma y AAB

- [ ] `android/key.properties.example` documenta las variables necesarias.
- [ ] `android/key.properties` y el almacén de claves existen **solo** en el
      equipo local; no están versionados.
- [ ] `android/app/build.gradle.kts` configura `signingConfigs.release` y lo
      usa en `buildTypes.release` cuando hay credenciales.
- [ ] `.gitignore` excluye `key.properties`, `*.jks`, `*.keystore`,
      `google-services.json` y archivos de entorno.
- [ ] `flutter build appbundle --release` genera
      `build/app/outputs/bundle/release/app-release.aab` (o se documenta por
      qué no se pudo generar en el laboratorio).
- [ ] El AAB se verificó con `bundletool` o se instaló la variante de prueba.

## 3. Firebase y seguridad

- [ ] Corren las reglas de `firestore.rules` y se probaron con dos usuarios
      distintos (aislamiento).
- [ ] No hay reglas globales `allow read, write: if true` ni comodines.
- [ ] No hay `google-services.json`, cuentas de servicio, contraseñas ni
      claves privadas en el repositorio.
- [ ] Las claves de Firebase se tratan como públicas; la autorización real está
      en las reglas y en Auth.
- [ ] El cierre de sesión limpia el estado y redirige al login.
- [ ] `flutter analyze` termina sin observaciones.

## 4. Contenido de tienda (si aplica)

- [ ] Nombre de la app, descripción corta y descripción completa.
- [ ] Ícono y gráfico promocional (si se entrega).
- [ ] Clasificación de contenido y público objetivo.
- [ ] Política de privacidad y formulario de **Seguridad de los datos**.
- [ ] Capturas de pantalla actualizadas.
- [ ] Ficha revisada por el docente antes de subir a pista interna.

## 5. Evidencias para el informe

| Evidencia | Archivo o captura | Estado |
|---|---|---|
| `flutter analyze` | | |
| `flutter test` | | |
| Cobertura | | |
| Reglas probadas | | |
| AAB firmado | | |
| Instalación en dispositivo | | |
| Revisión de seguridad | | |

## 6. Cierre

- [ ] README actualizado con estado final, comandos y limitaciones.
- [ ] `docs/seguridad.md` y `docs/rendimiento.md` completos.
- [ ] Tag `v2.0.0-rc2` creado y publicado en el remoto.
- [ ] Informe PDF entregado según la plantilla común.
- [ ] Defensa individual preparada (5 minutos).
