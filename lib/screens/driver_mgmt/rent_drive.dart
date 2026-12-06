import 'package:flutter/material.dart';

import '../../database/account.dart';
import '../../database/rent_completed.dart';
import '../../services/app_errors.dart';
import '../../utils/date_time_format.dart';
import '../../utils/rent_status_confirmation.dart';
import 'driving_info.dart';

class RentDrive extends StatefulWidget {
  final Account account;
  final Future<List<RentCompletedDetails>> Function()? loadRents;
  final Future<void> Function(RentCompletedDetails rent, String status)?
  updateStatus;

  const RentDrive({
    super.key,
    required this.account,
    this.loadRents,
    this.updateStatus,
  });

  @override
  State<RentDrive> createState() => _RentDriveState();
}

class _RentDriveState extends State<RentDrive> {
  static const _statusFilters = ['All', ...RentCompleted.driverStatuses];

  late Future<List<RentCompletedDetails>> _rents;
  final Set<int> _updating = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All';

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
    return widget.loadRents?.call() ??
        RentCompleted.fetchForDriver(widget.account.id);
  }

  Future<bool> _saveStatus(RentCompletedDetails rent, String status) async {
    final updateStatus = widget.updateStatus;
    if (updateStatus != null) {
      await updateStatus(rent, status);
      return true;
    }
    return RentCompleted(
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
      final notificationQueued = await _saveStatus(rent, status);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              notificationQueued
                  ? '${rent.requestCode} updated to $status.'
                  : 'Status updated, but the management notification could not be started.',
            ),
            backgroundColor: notificationQueued
                ? null
                : Theme.of(context).colorScheme.error,
          ),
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

  Future<void> _openRent(RentCompletedDetails rent) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => DrivingInfo(
          account: widget.account,
          rent: rent,
          updateStatus: (status) => _saveStatus(rent, status),
        ),
      ),
    );
    if (changed == true && mounted) reload();
  }

  Widget _buildList(List<RentCompletedDetails> rents) {
    final filteredRents = rents.where(_matchesFilters).toList();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredRents.isEmpty ? 3 : filteredRents.length + 2,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('driver-rent-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search assigned rents',
                hintText: 'Request, customer, unit, route or notes',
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
              key: const ValueKey('driver-rent-status-filter'),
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
          if (filteredRents.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  rents.isEmpty
                      ? 'There are no approved rentals assigned to you.'
                      : 'No assigned rents match your search and status filter.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final rent = filteredRents[index - 2];
          final subtitleLines = [
            '${rent.customerName} · ${rent.unitName}',
            '${rent.days} days · Total ${rent.total.toStringAsFixed(2)}',
            if (rent.createdAt != null)
              'Approved: ${formatDateTime(context, rent.createdAt)}',
          ];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.receipt_long_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(rent.requestCode),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(subtitleLines.join('\n')),
                  ),
                  isThreeLine: rent.createdAt != null,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openRent(rent),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 12, 4),
                  child: Row(
                    children: [
                      const Text('Unit condition:'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<String>(
                          key: ValueKey('driver-rent-status-${rent.id}'),
                          isExpanded: true,
                          value:
                              RentCompleted.driverStatuses.contains(
                                rent.unitStatus,
                              )
                              ? rent.unitStatus
                              : null,
                          hint: const Text('Select condition'),
                          items: rent.driverStatusOptions
                              .map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(status),
                                ),
                              )
                              .toList(),
                          onChanged:
                              _updating.contains(rent.id) ||
                                  rent.unitStatus == 'Returned'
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
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  bool _matchesFilters(RentCompletedDetails rent) {
    if (_statusFilter != 'All' && rent.unitStatus != _statusFilter) {
      return false;
    }

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final searchableText = [
      rent.requestCode,
      rent.customerName,
      rent.customerContact,
      rent.unitName,
      rent.unitCode,
      rent.plateNumber,
      rent.driverName,
      rent.unitStatus,
      rent.notes,
      rent.destinationFrom,
      rent.destinationTo,
      rent.createdAt?.toString(),
      rent.requestCreatedAt?.toString(),
      '${rent.passengerCount} passengers',
      '${rent.days} days',
      rent.total.toStringAsFixed(2),
    ].whereType<String>().join(' ').toLowerCase();
    return searchableText.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.account.accountType != 'driver') {
      return const Scaffold(
        body: Center(child: Text('Only drivers can access assigned rents.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Management'),
        actions: [
          IconButton(
            tooltip: 'Refresh assigned rents',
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
                        message: 'Unable to load your assigned rentals.',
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
