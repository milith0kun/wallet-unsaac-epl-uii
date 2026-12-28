import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:wallet_unsaac/core/router/app_routes.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/movement.dart';
import 'package:wallet_unsaac/features/wallet/domain/entities/wallet_summary.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_bloc.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_event.dart';
import 'package:wallet_unsaac/features/wallet/presentation/blocs/movements/movements_state.dart';
import 'package:wallet_unsaac/features/wallet/presentation/widgets/balance_card.dart';
import 'package:wallet_unsaac/features/wallet/presentation/widgets/movement_tile.dart';

/// Pantalla principal de la billetera.
///
/// Es una vista tonta: no calcula saldos ni conoce el repositorio. Solo traduce
/// los estados del [MovementsBloc] a widgets y envía eventos de usuario.
class WalletHomePage extends StatelessWidget {
  const WalletHomePage({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    Movement movement,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar movimiento?'),
        content: Text(
          'Se eliminará «${movement.title}» por ${movement.category}. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    context.read<MovementsBloc>().add(MovementRemoved(movement.id));
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Vaciar el historial?'),
        content: const Text(
          'Se eliminarán todos los movimientos de tu cuenta. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Vaciar historial'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    context.read<MovementsBloc>().add(const MovementsCleared());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet UNSAAC'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () =>
                context.read<MovementsBloc>().add(const MovementsStarted()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.movementNew),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo movimiento'),
      ),
      body: BlocBuilder<MovementsBloc, MovementsState>(
        builder: (context, state) {
          return switch (state) {
            MovementsInitial() || MovementsLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            MovementsFailure(:final message) => _WalletError(
              message: message,
              onRetry: () => context.read<MovementsBloc>().add(
                const MovementsStarted(),
              ),
            ),
            MovementsReady(:final summary) => _WalletContent(
              summary: summary,
              onEdit: (movement) =>
                  context.push(AppRoutes.movement(movement.id)),
              onDelete: (movement) => _confirmDelete(context, movement),
              onClear: () => _confirmClear(context),
            ),
          };
        },
      ),
    );
  }
}

class _WalletContent extends StatelessWidget {
  const _WalletContent({
    required this.summary,
    required this.onEdit,
    required this.onDelete,
    required this.onClear,
  });

  final WalletSummary summary;
  final ValueChanged<Movement> onEdit;
  final ValueChanged<Movement> onDelete;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final movements = summary.movements;
    return RefreshIndicator(
      onRefresh: () async {
        context.read<MovementsBloc>().add(const MovementsStarted());
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          BalanceCard(summary: summary),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Movimientos recientes',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (movements.isNotEmpty)
                TextButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Vaciar'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (movements.isEmpty)
            const _EmptyWallet()
          else
            ...movements.map(
              (movement) => MovementTile(
                movement: movement,
                onEdit: () => onEdit(movement),
                onDelete: () => onDelete(movement),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyWallet extends StatelessWidget {
  const _EmptyWallet();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 42,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              'Aún no hay movimientos registrados.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Pulsa «Nuevo movimiento» para registrar tu primer ingreso o egreso.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletError extends StatelessWidget {
  const _WalletError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
