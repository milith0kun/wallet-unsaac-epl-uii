# Revisión de seguridad — Wallet UNSAAC RC 2

> **Plantilla.** Complétala en el Hito 5 (prompts P7 y P8). Cada afirmación debe
> poder verificarse con un comando, una captura o una regla concreta. No pegues
> secretos reales en este archivo.

## 1. Alcance y modelo de amenazas

- Activos: datos financieros del usuario, credenciales de acceso, configuración
  de Firebase y almacén de claves de firma.
- Actores: usuario autenticado, usuario anónimo, cliente con la app modificada.
- Fuera de alcance: seguridad del dispositivo físico, ingeniería inversa
  avanzada y ataques a la infraestructura de Google.

## 2. Autenticación y sesión

| Control | Evidencia | Resultado |
|---|---|---|
| Registro/inicio con correo y contraseña | | |
| Restauración de sesión al reiniciar | | |
| Cierre de sesión limpia el estado | | |
| Rutas privadas bloqueadas sin sesión | | |
| Errores sin filtrar detalles internos | | |

## 3. Reglas de Cloud Firestore

Pega aquí la versión final de `firestore.rules` o enlaza el commit.

```text
[Versión final de las reglas]
```

Pruebas de aislamiento realizadas:

| Caso | Usuario A | Usuario B | Resultado esperado | Evidencia |
|---|---|---|---|---|
| Leer colección propia | | | Permitido | |
| Leer colección ajena | | | Denegado | |
| Crear documento en ruta ajena | | | Denegado | |
| Cliente sin sesión | — | — | Denegado | |

## 4. Secretos y configuración

| Archivo | ¿Versionado? | Justificación |
|---|---|---|
| `lib/firebase_options.dart` | | Claves públicas de identificación |
| `android/app/google-services.json` | | |
| `android/key.properties` | | |
| `*.jks` / `*.keystore` | | |
| `android/key.properties.example` | | |

Comandos de verificación ejecutados:

```bash
git ls-files | grep -E 'key\.properties|\.jks|google-services|serviceAccount' || true
./tool/verificar_entrega.sh --skip-tests
```

## 5. OWASP MASVS (revisión académica)

Marca los controles aplicables y explica brevemente la evidencia. No se exige
certificación ni pentest profesional; se valora la revisión razonada.

| Control MASVS | Aplica | Evidencia / decisión |
|---|---|---|
| AUT-1: autenticación consistente | | |
| AUT-2: gestión de sesiones | | |
| NET-1: TLS y comunicación segura | | |
| NET-2: configuración de red | | |
| STORAGE-1: almacenamiento de credenciales | | |
| STORAGE-2: datos sensibles | | |
| PRIVACY-1: minimización de datos | | |
| RESILIENCE-1: manejo de errores | | |
| CODE-1: calidad y análisis estático | | |
| PLATFORM-1: configuración de plataforma | | |

## 6. Hallazgos

| N.º | Hallazgo | Riesgo (alto/medio/bajo) | Acción tomada | Estado |
|---|---|---|---|---|
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |

## 7. Conclusión

- Nivel de riesgo residual:
- Limitaciones aceptadas y justificación:
- Responsable de la revisión:
