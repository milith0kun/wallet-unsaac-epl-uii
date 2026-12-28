# Informe breve de rendimiento — Wallet UNSAAC RC 2

> **Plantilla.** Complétala en el Hito 5 (prompt P7). Adjunta capturas de
> Flutter DevTools (Performance/CPU) y describe hallazgos y correcciones
> concretas. No basta con afirmar que «la app es rápida».

## 1. Entorno de medición

| Elemento | Valor |
|---|---|
| Dispositivo / emulador | |
| Versión de Android | |
| Flutter / Dart | |
| Modo (debug / profile / release) | |
| Fecha de medición | |

## 2. Escenarios observados

| Escenario | Acción del usuario | Métrica observada | Captura |
|---|---|---|---|
| Arranque e inicio de sesión | | | |
| Carga de la billetera | | | |
| Alta/edición de movimiento | | | |
| Navegación al panel | | | |
| Gráficas con 10–30 movimientos | | | |
| Error de clima + reintento | | | |

## 3. Hallazgos y correcciones

| N.º | Hallazgo | Evidencia | Cambio aplicado | Antes / después |
|---|---|---|---|---|
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |

Revisa, como mínimo:

- reconstrucciones innecesarias (`BlocBuilder` demasiado amplio,
  `BlocSelector` donde corresponde);
- uso de `const` y widgets ligeros;
- listas con `ListView.builder` o `SliverList` cuando el volumen crece;
- cálculo del panel fuera del `build` o memoizado si corresponde;
- animaciones de gráficas y costo de reconstruir el panel;
- tamaño del APK/AAB y dependencias no usadas.

## 4. Pruebas de rendimiento

Comandos y resultados:

```bash
flutter analyze
flutter test --coverage
flutter run --profile
```

Opcional: benchmark de `DashboardCalculator` con 1 000 movimientos. Si lo
implementas, indica el tiempo antes/después y el archivo de prueba.

## 5. Conclusión

- Principal cuello de botella:
- Impacto de las correcciones:
- Limitaciones de la medición:
