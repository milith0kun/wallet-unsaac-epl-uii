import 'package:wallet_unsaac/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:wallet_unsaac/features/weather/domain/entities/weather_snapshot.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';

/// Datos deterministas compartidos por las pruebas.
///
/// Se usan fechas fijas para que los cálculos del panel y las gráficas no
/// dependan del día en que se ejecute la suite.

final Movement incomeNovember = Movement(
  id: 'tx-a',
  title: 'Sueldo de noviembre',
  category: 'Trabajo',
  amount: 1000,
  type: MovementType.income,
  date: DateTime(2026, 11, 2),
);

final Movement foodNovember = Movement(
  id: 'tx-b',
  title: 'Almuerzo',
  category: 'Alimentación',
  amount: 100,
  type: MovementType.expense,
  date: DateTime(2026, 11, 3),
);

final Movement transportNovember = Movement(
  id: 'tx-c',
  title: 'Pasajes',
  category: 'Transporte',
  amount: 50,
  type: MovementType.expense,
  date: DateTime(2026, 11, 4),
);

final Movement incomeOctober = Movement(
  id: 'tx-d',
  title: 'Sueldo de octubre',
  category: 'Trabajo',
  amount: 500,
  type: MovementType.income,
  date: DateTime(2026, 10, 10),
);

final Movement foodOctober = Movement(
  id: 'tx-e',
  title: 'Mercado',
  category: 'Alimentación',
  amount: 200,
  type: MovementType.expense,
  date: DateTime(2026, 10, 11),
);

final Movement transportNovemberLate = Movement(
  id: 'tx-f',
  title: 'Taxi al terminal',
  category: 'Transporte',
  amount: 150,
  type: MovementType.expense,
  date: DateTime(2026, 11, 20),
);

/// Conjunto base para el panel: 6 movimientos, 2 meses y 2 categorías de gasto.
final List<Movement> sampleMovements = <Movement>[
  incomeNovember,
  foodNovember,
  transportNovember,
  incomeOctober,
  foodOctober,
  transportNovemberLate,
];

final WeatherSnapshot sampleWeather = const WeatherSnapshot(
  location: 'Cusco',
  temperatureC: 17.4,
  windKmh: 9.6,
  weatherCode: 2,
  description: 'Parcialmente nublado',
);

final List<CategoryTotal> sampleCategoryTotals = const <CategoryTotal>[
  CategoryTotal(category: 'Alimentación', amount: 300),
  CategoryTotal(category: 'Transporte', amount: 200),
];

final List<MonthlyBalance> sampleMonthlyBalances = const <MonthlyBalance>[
  MonthlyBalance(year: 2026, month: 10, balance: 300),
  MonthlyBalance(year: 2026, month: 11, balance: 700),
];

/// Respuesta mínima de Open-Meteo para el endpoint `/v1/forecast`.
const String openMeteoSuccessBody = '''
{
  "latitude": -13.5318,
  "longitude": -71.9675,
  "current": {
    "temperature_2m": 17.4,
    "wind_speed_10m": 9.6,
    "weather_code": 2
  }
}
''';
