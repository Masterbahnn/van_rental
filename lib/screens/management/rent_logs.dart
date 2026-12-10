import 'package:flutter/material.dart';

import '../../database/rent_completed.dart';
import '../../services/app_errors.dart';
import '../../utils/date_time_format.dart';
import '../../utils/date_sort.dart';
import '../../utils/rent_status_confirmation.dart';

class RentLogs extends StatefulWidget {
  final Future<List<RentCompletedDetails>> Function()? loadRents;

  const RentLogs({super.key, this.loadRents});

  @override
  State<RentLogs> createState() => RentLogsState();
}

class RentLogsState extends State<RentLogs> {
  static const _statusFilters = [
    'All',
    'Approved',
    'Denied',
    'Returned',
    'On situation',
    'Waiting Driver Confirmation',
  ];

  late Future<List<RentCompletedDetails>> _rents;
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _updating = {};
  String _searchQuery = '';
  String _statusFilter = 'All';
  bool _newestFirst = true;

  @override
  void initState() {
    super.initState();
    _rents = _fetchRents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<RentCompletedDetails>> _fetchRents() {
    return widget.loadRents?.call() ?? RentCompleted.fetchAll();
  }

  void reload() {
    setState(() {
      _rents = _fetchRents();
    });
  }

  Future<void> _refresh() async {
    final rents = _fetchRents();
    setState(() => _rents = rents);
    await rents;
  }

  Future<void> _updateStatus(RentCompletedDetails rent, String status) async {
    if (status == 'Returned' &&
        rent.unitStatus != 'Returned' &&
        !await confirmRentalReturn(context)) {
      return;
    }
    setState(() => _updating.add(rent.id));
    try {
      await RentCompleted(
        id: rent.id,
        requestId: rent.requestId,
        amountTendered: rent.amountTendered,
        discount: rent.discount,
        change: rent.change,
        unitStatus: rent.unitStatus,
        notes: rent.notes,
      ).updateUnitStatus(status);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${rent.requestCode} updated to $status.')),
        );
        reload();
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
      if (mounted) setState(() => _updating.remove(rent.id));
    }
  }

  Widget _buildList(List<RentCompletedDetails> rents) {
    final filteredRents = sortByDate(
      rents.where(_matchesFilters),
      dateOf: (rent) => rent.createdAt,
      newestFirst: _newestFirst,
    );

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredRents.isEmpty ? 4 : filteredRents.length + 3,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('completed-rent-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search completed rents',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            );
          }
          if (index == 1) {
            return DropdownButtonFormField<String>(
              key: const ValueKey('completed-rent-status-filter'),
              initialValue: _statusFilter,
              decoration: const InputDecoration(labelText: 'Filter by status'),
              items: _statusFilters
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status == 'All' ? 'All statuses' : status),
                    ),
                  )
                  .toList(),
              onChanged: (status) {
                if (status != null) {
                  setState(() => _statusFilter = status);
                }
              },
            );
          }
          if (index == 2) {
            return DropdownButtonFormField<bool>(
              key: const ValueKey('completed-rent-date-sort'),
              initialValue: _newestFirst,
              decoration: const InputDecoration(labelText: 'Sort by rent date'),
              items: const [
                DropdownMenuItem(value: true, child: Text('Newest first')),
                DropdownMenuItem(value: false, child: Text('Oldest first')),
              ],
              onChanged: (newestFirst) {
                if (newestFirst != null) {
                  setState(() => _newestFirst = newestFirst);
                }
              },
            );
          }
          if (filteredRents.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  rents.isEmpty ? 'There are no completed rental records.' : 'No completed rents match your search and status filter.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final rent = filteredRents[index - 3];
          final driverName = rent.driverName.isEmpty
              ? 'Unassigned'
              : rent.driverName;
          final driverRating = rent.driverRatingCount > 0
              ? rent.driverAverageRating
              : null;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rent.requestCode,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text('${rent.customerName} · ${rent.unitName}'),
                  if (rent.createdAt != null)
                    Text(
                      'Rent recorded: ${formatDateTime(context, rent.createdAt)}',
                    ),
                  if (rent.requestCreatedAt != null)
                    Text(
                      'Requested: ${formatDateTime(context, rent.requestCreatedAt)}',
                    ),
                  Text(
                    'Driver: $driverName${driverRating == null ? '' : ' · Rating ${driverRating.toStringAsFixed(1)}/5'}',
                  ),
                  if (rent.driverEmail?.isNotEmpty == true)
                    Text('Driver email: ${rent.driverEmail}'),
                  if (rent.driverContact?.isNotEmpty == true)
                    Text('Driver contact: ${rent.driverContact}'),
                  Text('${rent.unitCode} · ${rent.plateNumber}'),
                  Text(
                    '${rent.days} days · Total ${rent.total.toStringAsFixed(2)}',
                  ),
                  Text(
                    'Tendered ${rent.amountTendered.toStringAsFixed(2)} · '
                    'Discount ${rent.discount}% · '
                    'Change ${rent.change.toStringAsFixed(2)}',
                  ),
                  if (rent.notes.isNotEmpty) Text('Notes: ${rent.notes}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Unit condition:'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value:
                              RentCompleted.statuses.contains(rent.unitStatus)
                              ? rent.unitStatus
                              : null,
                          hint: const Text('Select condition'),
                          items:
                              (rent.unitStatus == 'Returned'
                                      ? const ['Returned']
                                      : RentCompleted.statuses)
                                  .map(
                                    (status) => DropdownMenuItem(
                                      value: status,
                                      child: Text(status),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              _updating.contains(rent.id) ||
                                  rent.unitStatus == 'Returned' ||
                                  rent.unitStatus ==
                                      'Waiting Driver Confirmation'
                              ? null
                              : (status) {
                                  if (status != null &&
                                      status != rent.unitStatus) {
                                    _updateStatus(rent, status);
                                  }
                                },
                        ),
                      ),
                      if (_updating.contains(rent.id))
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  bool _matchesFilters(RentCompletedDetails rent) {
    final statusMatches = switch (_statusFilter) {
      'Approved' => const {
        'Occupied',
        'Returned',
        'On situation',
      }.contains(rent.unitStatus),
      'Denied' => rent.unitStatus == 'Denied',
      'Returned' => rent.unitStatus == 'Returned',
      'On situation' => rent.unitStatus == 'On situation',
      'Waiting Driver Confirmation' =>
        rent.unitStatus == 'Waiting Driver Confirmation',
      _ => true,
    };
    if (!statusMatches) return false;

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final searchableText = [
      rent.requestCode,
      rent.customerName,
      rent.unitName,
      rent.unitCode,
      rent.plateNumber,
      rent.driverName,
      rent.unitStatus,
      rent.notes,
    ].join(' ').toLowerCase();
    return searchableText.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Completed Rents'),
        actions: [
          IconButton(
            tooltip: 'Refresh completed rents',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<RentCompletedDetails>>(
        future: _rents,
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
                        message: 'Unable to load completed rents.',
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
          return _buildList(snapshot.data ?? const []);
        },
      ),
    );
  }
}
