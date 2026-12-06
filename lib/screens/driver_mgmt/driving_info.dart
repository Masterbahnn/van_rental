import 'package:flutter/material.dart';

import '../../database/account.dart';
import '../../database/rent_completed.dart';
import '../../services/app_errors.dart';
import '../../utils/date_time_format.dart';
import '../../utils/rent_status_confirmation.dart';

class DrivingInfo extends StatefulWidget {
  final Account account;
  final RentCompletedDetails rent;
  final Future<bool> Function(String status)? updateStatus;

  const DrivingInfo({
    super.key,
    required this.account,
    required this.rent,
    this.updateStatus,
  });

  @override
  State<DrivingInfo> createState() => _DrivingInfoState();
}

class _DrivingInfoState extends State<DrivingInfo> {
  bool _savingStatus = false;

  Future<void> _updateStatus(String status) async {
    if (status == 'Returned' &&
        widget.rent.unitStatus != 'Returned' &&
        !await confirmRentalReturn(context)) {
      return;
    }
    setState(() => _savingStatus = true);
    try {
      final updateStatus = widget.updateStatus;
      late final bool notificationQueued;
      if (updateStatus != null) {
        notificationQueued = await updateStatus(status);
      } else {
        final rent = widget.rent;
        notificationQueued =
            await RentCompleted(
              id: rent.id,
              requestId: rent.requestId,
              amountTendered: rent.amountTendered,
              discount: rent.discount,
              change: rent.change,
              unitStatus: rent.unitStatus,
              notes: rent.notes,
            ).updateAssignedDriverStatus(
              driverAccountId: widget.account.id,
              status: status,
            );
      }

      if (mounted) {
        if (!notificationQueued) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Status updated, but the management notification could not be started.',
              ),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppErrorMessage(
              formatAppError(
                code: AppErrorCodes.rentStatusUpdate,
                message: 'Unable to update the rental status.',
                error: error,
              ),
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rent = widget.rent;
    final route = [
      rent.destinationFrom?.trim(),
      rent.destinationTo?.trim(),
    ].whereType<String>().where((place) => place.isNotEmpty).join(' to ');
    final driverName = rent.driverName.isEmpty
        ? '${widget.account.firstName} ${widget.account.lastName}'.trim()
        : rent.driverName;

    return Scaffold(
      appBar: AppBar(title: const Text('Assigned rent details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _section(context, rent.requestCode, [
                  _DetailRow(label: 'Status', value: rent.unitStatus),
                  if (rent.createdAt != null)
                    _DetailRow(
                      label: 'Approved',
                      value: formatDateTime(context, rent.createdAt),
                    ),
                  _DetailRow(
                    label: 'Requested',
                    value: formatDateTime(context, rent.requestCreatedAt),
                  ),
                ]),
                const SizedBox(height: 12),
                _section(context, 'Customer and route', [
                  _DetailRow(
                    label: 'Customer',
                    value: rent.customerName.isEmpty
                        ? 'Unavailable'
                        : rent.customerName,
                  ),
                  _DetailRow(
                    label: 'Contact',
                    value: rent.customerContact?.isNotEmpty == true
                        ? rent.customerContact!
                        : 'Unavailable',
                  ),
                  _DetailRow(
                    label: 'Route',
                    value: route.isEmpty ? 'Unavailable' : route,
                  ),
                  _DetailRow(
                    label: 'Passengers',
                    value: rent.passengerCount.toString(),
                  ),
                ]),
                const SizedBox(height: 12),
                _section(context, 'Vehicle and driver', [
                  _DetailRow(label: 'Driver', value: driverName),
                  _DetailRow(label: 'Unit', value: rent.unitName),
                  _DetailRow(label: 'Unit code', value: rent.unitCode),
                  _DetailRow(label: 'Plate number', value: rent.plateNumber),
                ]),
                const SizedBox(height: 12),
                _section(context, 'Rental and payment details', [
                  _DetailRow(label: 'Rental days', value: '${rent.days}'),
                  _DetailRow(
                    label: 'Rate per day',
                    value: rent.rate.toStringAsFixed(2),
                  ),
                  _DetailRow(
                    label: 'Total',
                    value: rent.total.toStringAsFixed(2),
                    emphasize: true,
                  ),
                  _DetailRow(
                    label: 'Amount tendered',
                    value: rent.amountTendered.toStringAsFixed(2),
                  ),
                  _DetailRow(label: 'Discount', value: '${rent.discount}%'),
                  _DetailRow(
                    label: 'Change',
                    value: rent.change.toStringAsFixed(2),
                  ),
                  if (rent.notes.isNotEmpty)
                    _DetailRow(label: 'Notes', value: rent.notes),
                ]),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Unit condition',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DropdownButton<String>(
                          key: const ValueKey('driver-detail-rent-status'),
                          value:
                              RentCompleted.driverStatuses.contains(
                                rent.unitStatus,
                              )
                              ? rent.unitStatus
                              : null,
                          items: rent.driverStatusOptions
                              .map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(status),
                                ),
                              )
                              .toList(),
                          onChanged:
                              _savingStatus || rent.unitStatus == 'Returned'
                              ? null
                              : (status) {
                                  if (status != null &&
                                      status != rent.unitStatus) {
                                    _updateStatus(status);
                                  }
                                },
                        ),
                        if (_savingStatus)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> rows) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;

  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: emphasize
                  ? Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w700)
                  : Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
