import 'package:flutter/material.dart';

import '../auth_page.dart';
import '../database/rent_request.dart';
import '../utils/date_time_format.dart';

class RentRequestDetailScreen extends StatelessWidget {
  final RentRequestDetails request;

  const RentRequestDetailScreen({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    final route = [
      request.destinationFrom ?? 'Unavailable',
      request.destinationTo ?? 'Unavailable',
    ].join(' to ');

    return Scaffold(
      appBar: AppBar(title: const Text('Request details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                AuthFormCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.code,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      _StatusBadge(status: request.status),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _detailSection(context, 'Vehicle and driver', [
                  _DetailRow(
                    label: 'Driver',
                    value: request.driverName?.isNotEmpty == true
                        ? request.driverName!
                        : 'Unassigned',
                  ),
                  if (request.driverRatingCount > 0 &&
                      request.driverAverageRating != null)
                    _DetailRow(
                      label: 'Driver rating',
                      value:
                          '${request.driverAverageRating!.toStringAsFixed(1)} / 5 '
                          '(${request.driverRatingCount} '
                          '${request.driverRatingCount == 1 ? 'rating' : 'ratings'})',
                    ),
                  _DetailRow(
                    label: 'Unit',
                    value: request.unitName ?? 'Unavailable',
                  ),
                  _DetailRow(
                    label: 'Unit code',
                    value: request.unitCode ?? 'Unavailable',
                  ),
                  _DetailRow(
                    label: 'Plate number',
                    value: request.plateNumber ?? 'Unavailable',
                  ),
                  _DetailRow(label: 'Route', value: route),
                  _DetailRow(
                    label: 'Distance',
                    value: request.kilometers == null
                        ? 'Unavailable'
                        : '${request.kilometers} km',
                  ),
                ]),
                const SizedBox(height: 12),
                _detailSection(context, 'Rental details', [
                  _DetailRow(
                    label: 'Request created',
                    value: formatDateTime(context, request.createdAt),
                  ),
                  _DetailRow(
                    label: 'Passengers',
                    value: request.passengerCount.toString(),
                  ),
                  _DetailRow(
                    label: 'Rental days',
                    value: request.days.toString(),
                  ),
                  _DetailRow(
                    label: 'Rate per day',
                    value: request.rate.toStringAsFixed(2),
                  ),
                  _DetailRow(
                    label: 'Total',
                    value: (request.rate * request.days).toStringAsFixed(2),
                    emphasize: true,
                  ),
                ]),
                if (_hasReceipt(request)) ...[
                  const SizedBox(height: 12),
                  _detailSection(context, 'Rental receipt', [
                    _DetailRow(
                      label: 'Approved',
                      value: formatDateTime(context, request.completedAt),
                    ),
                    _DetailRow(label: 'Rent status', value: request.status),
                    _DetailRow(
                      label: 'Amount tendered',
                      value: (request.amountTendered ?? 0).toStringAsFixed(2),
                    ),
                    _DetailRow(
                      label: 'Discount',
                      value: '${request.discount ?? 0}%',
                    ),
                    _DetailRow(
                      label: 'Change',
                      value: (request.change ?? 0).toStringAsFixed(2),
                    ),
                    if (request.rentNotes?.isNotEmpty == true)
                      _DetailRow(label: 'Notes', value: request.rentNotes!),
                    _DetailRow(
                      label: 'Driver first name',
                      value: request.driverFirstName?.isNotEmpty == true
                          ? request.driverFirstName!
                          : 'Unavailable',
                    ),
                    _DetailRow(
                      label: 'Driver last name',
                      value: request.driverLastName?.isNotEmpty == true
                          ? request.driverLastName!
                          : 'Unavailable',
                    ),
                    _DetailRow(
                      label: 'Driver email',
                      value: request.driverEmail?.isNotEmpty == true
                          ? request.driverEmail!
                          : 'Unavailable',
                    ),
                    _DetailRow(
                      label: 'Driver contact',
                      value: request.driverContact?.isNotEmpty == true
                          ? request.driverContact!
                          : 'Unavailable',
                    ),
                  ]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailSection(BuildContext context, String title, List<Widget> rows) {
    return AuthFormCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }
}

bool _hasReceipt(RentRequestDetails request) =>
    request.completedAt != null &&
    const {'Occupied', 'Returned', 'On situation'}.contains(request.status);

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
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
