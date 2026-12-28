import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:wallet_unsaac/core/utils/money.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';

/// Formulario de alta y edición de un movimiento.
///
/// En modo edición recibe [movementId] y busca el movimiento en el estado del
/// bloc. Si el identificador ya no existe (por ejemplo, se eliminó en otra
/// pestaña), muestra un aviso en lugar de crear un duplicado.
class MovementFormPage extends StatefulWidget {
  const MovementFormPage({super.key, this.movementId});

  final String? movementId;

  @override
  State<MovementFormPage> createState() => _MovementFormPageState();
}

class _MovementFormPageState extends State<MovementFormPage> {
  static const List<String> _categories = <String>[
    'Alimentación',
    'Transporte',
    'Educación',
    'Servicios',
    'Vivienda',
    'Ocio',
    'Trabajo',
    'Beca',
    'Ingreso extra',
    'Otros',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  Movement? _existing;
  late MovementType _type;
  late DateTime _date;
  late String _category;
  bool _notFound = false;

  bool get _editing => widget.movementId != null;

  @override
  void initState() {
    super.initState();
    _type = MovementType.expense;
    _date = DateTime.now();
    _category = _categories.first;

    if (_editing) {
      final state = context.read<MovementsBloc>().state;
      if (state is MovementsReady) {
        for (final movement in state.summary.movements) {
          if (movement.id == widget.movementId) {
            _existing = movement;
            break;
          }
        }
      }
      if (_existing == null) {
        _notFound = true;
      } else {
        _titleController.text = _existing!.title;
        _amountController.text = _existing!.amount.toStringAsFixed(2);
        _type = _existing!.type;
        _date = _existing!.date;
        _category = _categories.contains(_existing!.category)
            ? _existing!.category
            : _categories.last;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Fecha del movimiento',
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    final movement = Movement(
      id: _existing?.id ?? '',
      title: _titleController.text.trim(),
      category: _category,
      amount: amount,
      type: _type,
      date: _date,
    );

    final bloc = context.read<MovementsBloc>();
    if (_editing) {
      bloc.add(MovementUpdated(movement));
    } else {
      bloc.add(MovementAdded(movement));
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_notFound) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar movimiento')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.search_off, size: 44),
                const SizedBox(height: 12),
                const Text(
                  'El movimiento ya no existe. Puede haber sido eliminado.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => context.pop(),
                  child: const Text('Volver'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar movimiento' : 'Nuevo movimiento'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              _editing
                  ? 'Ajusta los datos y guarda los cambios.'
                  : 'Registra un ingreso o un egreso de tu billetera.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            _FieldLabel('Tipo de movimiento'),
            const SizedBox(height: 8),
            SegmentedButton<MovementType>(
              segments: const [
                ButtonSegment(
                  value: MovementType.expense,
                  label: Text('Egreso'),
                  icon: Icon(Icons.north_east),
                ),
                ButtonSegment(
                  value: MovementType.income,
                  label: Text('Ingreso'),
                  icon: Icon(Icons.south_west),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) =>
                  setState(() => _type = selection.first),
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const ValueKey('movement-title'),
              controller: _titleController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                hintText: 'Ejemplo: Almuerzo en el comedor',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < 3) {
                  return 'Escribe una descripción de al menos 3 caracteres.';
                }
                return null;
              },
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const ValueKey('movement-amount'),
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Monto',
                hintText: '0.00',
                prefixText: 'S/ ',
                prefixIcon: Icon(Icons.attach_money),
              ),
              validator: (value) {
                final parsed = double.tryParse(
                  (value ?? '').trim().replaceAll(',', '.'),
                );
                if (parsed == null || parsed <= 0) {
                  return 'Ingresa un monto mayor a cero.';
                }
                if (parsed > 1000000) {
                  return 'El monto parece demasiado alto.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _FieldLabel('Categoría'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const ValueKey('movement-category'),
              initialValue: _category,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 18),
            _FieldLabel('Fecha'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(formatShortDate(_date)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                alignment: Alignment.centerLeft,
              ),
            ),
            const SizedBox(height: 26),
            FilledButton.icon(
              key: const ValueKey('movement-save'),
              onPressed: _submit,
              icon: const Icon(Icons.save_outlined),
              label: Text(_editing ? 'Guardar cambios' : 'Registrar movimiento'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
