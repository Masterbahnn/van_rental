import 'package:flutter/material.dart';

import '../../database/account.dart';
import '../../database/rent_completed.dart';
import '../../services/app_errors.dart';
import '../../utils/date_time_format.dart';

class RentConfirmation extends StatefulWidget {
  final Account account;
  final Future<List<RentCompletedDetails>> Function()? loadConfirmations;
  final Future<bool> Function(RentCompletedDetails rent, bool accepted)?
  decideConfirmation;

  const RentConfirmation({
    super.key,
    required this.account,
    this.loadConfirmations,
    this.decideConfirmation,
  });

  @override
  State<RentConfirmation> createState() => RentConfirmationState();
}

class RentConfirmationState extends State<RentConfirmation> {
  late Future<List<RentCompletedDetails>> _confirmations;
  final Set<int> _updating = {};

  @override
  void initState() {
    super.initState();
    _confirmations = _fetchConfirmations();
  }

  Future<List<RentCompletedDetails>> _fetchConfirmations() =>
      widget.loadConfirmations?.call() ??
      RentCompleted.fetchPendingConfirmations(widget.account.id);

  void reload() {
    setState(() {
      _confirmations = _fetchConfirmations();
    });
  }

  Future<void> _refresh() async {
    final confirmations = _fetchConfirmations();
    setState(() {
      _confirmations = confirmations;
    });
    await confirmations;
  }

  Future<void> _openConfirmation(RentCompletedDetails rent) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => _DriverConfirmationDetails(
          rent: rent,
          saving: _updating.contains(rent.id),
          onDecision: (accepted) => _decide(rent, accepted),
        ),
      ),
    );
    if (mounted) reload();
  }

  Future<void> _decide(RentCompletedDetails rent, bool accepted) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accepted ? 'Accept this rental?' : 'Decline this rental?'),
        content: Text(
          accepted
              ? 'You will be assigned to ${rent.requestCode}. The requester will receive the rental receipt and your contact details.'
              : 'This rental will be declined and the unit released.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(accepted ? 'Accept rental' : 'Decline rental'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _updating.add(rent.id));
    try {
      final queued =
          await (widget.decideConfirmation?.call(rent, accepted) ??
              RentCompleted(
                id: rent.id,
                requestId: rent.requestId,
                amountTendered: rent.amountTendered,
                discount: rent.discount,
                change: rent.change,
                unitStatus: rent.unitStatus,
                notes: rent.notes,
              ).confirmByDriver(
                driverAccountId: widget.account.id,
                accepted: accepted,
              ));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accepted
                ? queued
                      ? 'Rental accepted. The requester receipt email was queued.'
                      : 'Rental accepted, but the requester receipt email could not be queued.'
                : 'Rental declined.',
          ),
          backgroundColor: accepted && !queued
              ? Theme.of(context).colorScheme.error
              : null,
        ),
      );
      reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppErrorMessage(
              formatAppError(
                code: AppErrorCodes.rentStatusUpdate,
                message: 'Unable to save the driver confirmation.',
                error: error,
              ),
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating.remove(rent.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.account.accountType != 'driver') {
      return const Scaffold(
        body: Center(child: Text('Only drivers can confirm assigned rents.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirmation List'),
        actions: [
          IconButton(
            tooltip: 'Refresh confirmations',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<RentCompletedDetails>>(
        future: _confirmations,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppErrorMessage(
                      formatAppError(
                        code: AppErrorCodes.rentLoad,
                        message: 'Unable to load rental confirmations.',
                        error: snapshot.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: reload,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            );
          }
          final rents = snapshot.data ?? const <RentCompletedDetails>[];
          return RefreshIndicator(
            onRefresh: _refresh,
            child: rents.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 140),
                      Center(child: Text('No rental confirmations to review.')),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: rents.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final rent = rents[index];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.assignment_outlined),
                          title: Text(rent.requestCode),
                          subtitle: Text(
                            '${rent.customerName} · ${rent.unitName}\n'
                            '${rent.days} days · Total ${rent.total.toStringAsFixed(2)}'
                            '${rent.createdAt == null ? '' : '\nAssigned: ${formatDateTime(context, rent.createdAt)}'}',
                          ),
                          isThreeLine: true,
                          trailing: _updating.contains(rent.id)
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: _updating.contains(rent.id)
                              ? null
                              : () => _openConfirmation(rent),
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

class _DriverConfirmationDetails extends StatelessWidget {
  final RentCompletedDetails rent;
  final bool saving;
  final ValueChanged<bool> onDecision;

  const _DriverConfirmationDetails({
    required this.rent,
    required this.saving,
    required this.onDecision,
  });

  @override
  Widget build(BuildContext context) {
    final route = [
      rent.destinationFrom?.trim(),
      rent.destinationTo?.trim(),
    ].whereType<String>().where((place) => place.isNotEmpty).join(' to ');
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm rental')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rent.requestCode,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text('Status: ${rent.unitStatus}'),
                  if (rent.createdAt != null)
                    Text(
                      'Assigned: ${formatDateTime(context, rent.createdAt)}',
                    ),
                ],
              ),
            ),
          ),
          _infoCard(context, 'Requester and route', [
            _InfoRow('Requester', rent.customerName),
            _InfoRow(
              'Requester contact',
              rent.customerContact?.isNotEmpty == true
                  ? rent.customerContact!
                  : 'Unavailable',
            ),
            _InfoRow('Route', route.isEmpty ? 'Unavailable' : route),
            _InfoRow('Passengers', '${rent.passengerCount}'),
          ]),
          _infoCard(context, 'Vehicle and rental', [
            _InfoRow('Unit', rent.unitName),
            _InfoRow('Unit code', rent.unitCode),
            _InfoRow('Plate number', rent.plateNumber),
            _InfoRow('Rental days', '${rent.days}'),
            _InfoRow('Rate per day', rent.rate.toStringAsFixed(2)),
            _InfoRow('Total', rent.total.toStringAsFixed(2)),
            if (rent.notes.isNotEmpty) _InfoRow('Notes', rent.notes),
          ]),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: saving ? null : () => onDecision(false),
                  child: const Text('Deny'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: saving ? null : () => onDecision(true),
                  child: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoCard(BuildContext context, String title, List<_InfoRow> rows) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...rows.map(
                (row) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          row.label,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Expanded(child: Text(row.value)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _InfoRow {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);
}
