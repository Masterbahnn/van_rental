import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../database/rent_completed.dart';
import '../../database/rent_request.dart';
import '../../services/app_errors.dart';
import '../../services/rent_request_email.dart';
import '../../services/rent_request_notification.dart';
import '../../utils/date_time_format.dart';
import '../../utils/date_sort.dart';

class RentRequestsManagement extends StatefulWidget {
  final Future<List<RentRequestDetails>> Function()? loadRequests;
  final Future<List<Account>> Function()? loadDrivers;

  const RentRequestsManagement({
    super.key,
    this.loadRequests,
    this.loadDrivers,
  });

  @override
  State<RentRequestsManagement> createState() => RentRequestsManagementState();
}

class RentRequestsManagementState extends State<RentRequestsManagement> {
  static const _statusFilters = [
    'All',
    'Pending',
    'Waiting Driver Confirmation',
    'Approved',
    'Denied',
  ];

  late Future<List<RentRequestDetails>> _requests;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All';
  bool _newestFirst = true;

  @override
  void initState() {
    super.initState();
    _requests = _fetchRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<RentRequestDetails>> _fetchRequests() {
    return widget.loadRequests?.call() ?? RentRequest.fetchForManagement();
  }

  void reload() {
    setState(() {
      _requests = _fetchRequests();
    });
  }

  Future<void> _refresh() async {
    final requests = _fetchRequests();
    setState(() => _requests = requests);
    await requests;
  }

  Future<void> _openRequest(RentRequestDetails request) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => _ManagementRequestDetails(
          request: request,
          loadDrivers: widget.loadDrivers,
        ),
      ),
    );
    if (changed == true && mounted) reload();
  }

  Widget _buildList(List<RentRequestDetails> requests) {
    final filteredRequests = sortByDate(
      requests.where(_matchesFilters),
      dateOf: (request) => request.createdAt,
      newestFirst: _newestFirst,
    );

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredRequests.isEmpty ? 4 : filteredRequests.length + 3,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('rental-request-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search requests',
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
              key: const ValueKey('rental-request-status-filter'),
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
              key: const ValueKey('rental-request-date-sort'),
              initialValue: _newestFirst,
              decoration: const InputDecoration(labelText: 'Sort by date'),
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
          if (filteredRequests.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  requests.isEmpty ? 'There are no rental requests.' : 'No rental requests match your search and status filter.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final request = filteredRequests[index - 3];
          final driverName = request.driverName?.isNotEmpty == true
              ? request.driverName!
              : 'Unassigned';
          final driverRating = request.driverRatingCount > 0
              ? request.driverAverageRating
              : null;
          final route = [
            request.destinationFrom,
            request.destinationTo,
          ].whereType<String>().join(' to ');
          return Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(request.code),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      request.customerName?.isNotEmpty == true
                          ? request.customerName!
                          : 'Customer unavailable',
                      request.unitName ?? 'Unit unavailable',
                      'Driver: $driverName${driverRating == null ? '' : ' · Rating ${driverRating.toStringAsFixed(1)}/5'}',
                      if (route.isNotEmpty) route,
                      request.status,
                    ].join(' · '),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (request.createdAt != null)
                    Text(
                      'Requested: ${formatDateTime(context, request.createdAt)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openRequest(request),
            ),
          );
        },
      ),
    );
  }

  bool _matchesFilters(RentRequestDetails request) {
    final statusMatches = switch (_statusFilter) {
      'Pending' => request.status == 'Pending',
      'Denied' => request.status == 'Denied',
      'Waiting Driver Confirmation' =>
        request.status == 'Waiting Driver Confirmation',
      'Approved' => const {
        'Occupied',
        'Returned',
        'On situation',
      }.contains(request.status),
      _ => true,
    };
    if (!statusMatches) return false;

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final searchableText = [
      request.code,
      request.customerName,
      request.customerEmail,
      request.customerContact,
      request.unitName,
      request.unitCode,
      request.plateNumber,
      request.driverName,
      request.destinationFrom,
      request.destinationTo,
      request.status,
    ].whereType<String>().join(' ').toLowerCase();
    return searchableText.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rental Requests'),
        actions: [
          IconButton(
            tooltip: 'Refresh requests',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<RentRequestDetails>>(
        future: _requests,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _LoadError(
              message: formatAppError(
                code: AppErrorCodes.requestLoad,
                message: 'Unable to load rental requests.',
                error: snapshot.error,
              ),
              onRetry: reload,
            );
          }
          return _buildList(snapshot.data ?? const []);
        },
      ),
    );
  }
}

class _ManagementRequestDetails extends StatefulWidget {
  final RentRequestDetails request;
  final Future<List<Account>> Function()? loadDrivers;

  const _ManagementRequestDetails({required this.request, this.loadDrivers});

  @override
  State<_ManagementRequestDetails> createState() =>
      _ManagementRequestDetailsState();
}

class _ManagementRequestDetailsState extends State<_ManagementRequestDetails> {
  bool _saving = false;

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _deny() async {
    var enteredNotes = '';
    final notes = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deny this request?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Request ${widget.request.code} will be recorded as denied.',
              ),
              const SizedBox(height: 12),
              TextField(
                maxLines: 3,
                maxLength: 255,
                onChanged: (value) => enteredNotes = value,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, enteredNotes.trim()),
            child: const Text('Deny request'),
          ),
        ],
      ),
    );
    if (notes == null) return;
    await _saveDecision(status: 'Denied', notes: notes);
  }

  Future<void> _approve() async {
    final request = widget.request;
    final due = request.rate * request.days;
    var tenderedText = due.toStringAsFixed(2);
    var discountText = '0';
    var notesText = '';
    var selectedDriverId = request.driverAccountId;
    final driversFuture = widget.loadDrivers?.call() ?? Account.searchDrivers();
    final payment =
        await showDialog<
          ({double tendered, int discount, String notes, Account driver})
        >(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => FutureBuilder<List<Account>>(
              future: driversFuture,
              builder: (context, driversSnapshot) {
                final drivers = driversSnapshot.data ?? const <Account>[];
                final selectedDriverExists = drivers.any(
                  (driver) => driver.id == selectedDriverId,
                );
                final selectedDriver = selectedDriverExists
                    ? drivers.firstWhere(
                        (driver) => driver.id == selectedDriverId,
                      )
                    : null;

                return AlertDialog(
                  insetPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  title: const Text('Approve rental request'),
                  content: SizedBox(
                    width: 420,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _approvalFieldLabel(context, 'Rental total'),
                          Text(
                            due.toStringAsFixed(2),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 16),
                          _approvalFieldLabel(context, 'Assigned driver'),
                          if (driversSnapshot.connectionState ==
                              ConnectionState.waiting)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          else if (driversSnapshot.hasError)
                            AppErrorMessage(
                              formatAppError(
                                code: AppErrorCodes.driverLoad,
                                message: 'Unable to load drivers.',
                                error: driversSnapshot.error,
                              ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            )
                          else if (drivers.isEmpty)
                            const Text('No driver accounts are available.')
                          else
                            DropdownButtonFormField<int>(
                              key: const ValueKey('approval-driver-picker'),
                              initialValue: selectedDriverExists
                                  ? selectedDriverId
                                  : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                hintText: 'Choose a driver',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              items: drivers
                                  .map(
                                    (driver) => DropdownMenuItem(
                                      value: driver.id,
                                      child: Text(
                                        '${_driverLabel(driver)} · ${driver.email}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (driverId) {
                                setDialogState(
                                  () => selectedDriverId = driverId,
                                );
                              },
                            ),
                          const SizedBox(height: 16),
                          _approvalFieldLabel(context, 'Amount tendered'),
                          TextFormField(
                            initialValue: tenderedText,
                            onChanged: (value) => tenderedText = value,
                            decoration: const InputDecoration(
                              hintText: 'Enter amount',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _approvalFieldLabel(context, 'Discount (%)'),
                          TextFormField(
                            initialValue: discountText,
                            onChanged: (value) => discountText = value,
                            decoration: const InputDecoration(
                              hintText: 'Enter discount percentage',
                            ),
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 12),
                          _approvalFieldLabel(context, 'Notes (optional)'),
                          TextField(
                            maxLines: 3,
                            maxLength: 255,
                            onChanged: (value) => notesText = value,
                            decoration: const InputDecoration(
                              hintText: 'Add notes for the customer',
                              alignLabelWithHint: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: selectedDriver == null
                          ? null
                          : () {
                              final tendered = double.tryParse(
                                tenderedText.trim(),
                              );
                              final discount = int.tryParse(
                                discountText.trim(),
                              );
                              if (tendered == null ||
                                  !tendered.isFinite ||
                                  discount == null ||
                                  discount < 0 ||
                                  discount > 100) {
                                _showMessage(
                                  'Enter a valid tender amount and a discount from 0 to 100%.',
                                  isError: true,
                                );
                                return;
                              }
                              final discountedTotal =
                                  due * (100 - discount) / 100;
                              if (tendered < discountedTotal) {
                                _showMessage(
                                  'Amount tendered must cover the discounted rental total.',
                                  isError: true,
                                );
                                return;
                              }
                              Navigator.pop(context, (
                                tendered: tendered,
                                discount: discount,
                                notes: notesText.trim(),
                                driver: selectedDriver,
                              ));
                            },
                      child: const Text('Approve'),
                    ),
                  ],
                );
              },
            ),
          ),
        );
    if (payment == null) return;

    await _saveDecision(
      status: 'Waiting Driver Confirmation',
      amountTendered: payment.tendered,
      discount: payment.discount,
      change: payment.tendered - due * (100 - payment.discount) / 100,
      notes: payment.notes,
      assignedDriver: payment.driver,
    );
  }

  Future<void> _saveDecision({
    required String status,
    double amountTendered = 0,
    int discount = 0,
    double change = 0,
    String notes = '',
    Account? assignedDriver,
  }) async {
    final request = widget.request;
    final unitId = request.unitId;
    if (unitId == null) {
      _showMessage('The requested unit could not be found.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await RentCompleted.recordDecision(
        requestId: request.id,
        unitId: unitId,
        status: status,
        driverAccountId: assignedDriver?.id,
        amountTendered: amountTendered,
        discount: discount,
        change: change,
        notes: notes,
      );
      String? emailError;
      if (status == 'Denied') {
        final recipient = request.customerEmail?.trim() ?? '';
        if (recipient.isEmpty) {
          emailError = 'The customer email address is unavailable.';
        } else {
          try {
            final email = buildRentRequestDecisionEmail(
              request: request,
              approved: false,
              notes: notes,
            );
            await sendEmailNotification(
              recipient: recipient,
              subject: email.subject,
              body: email.body,
            );
          } catch (error) {
            emailError = error is NotificationSendException ? error.message : 'Check that the notification server is running and reachable.';
          }
        }
      }

      if (mounted && emailError != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Request updated'),
            content: Text(
              'The request was saved, but its email notification could not be sent.\n${formatAppError(code: AppErrorCodes.notification, message: 'The notification email could not be sent.', error: emailError)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.requestDecision,
            message: 'Unable to update the rental request.',
            error: error,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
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
                _detailSection(context, 'Customer details', [
                  _DetailRow(
                    label: 'Request created',
                    value: formatDateTime(context, request.createdAt),
                  ),
                  _DetailRow(
                    label: 'Customer',
                    value: request.customerName?.isNotEmpty == true
                        ? request.customerName!
                        : 'Unavailable',
                  ),
                  _DetailRow(
                    label: 'Email',
                    value: request.customerEmail ?? 'Unavailable',
                  ),
                  _DetailRow(
                    label: 'Contact',
                    value: request.customerContact ?? 'Unavailable',
                  ),
                ]),
                const SizedBox(height: 12),
                _detailSection(context, 'Rental details', [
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
                  _DetailRow(
                    label: 'Passengers',
                    value: request.passengerCount.toString(),
                  ),
                  _DetailRow(
                    label: 'Rental days',
                    value: request.days.toString(),
                  ),
                ]),
                const SizedBox(height: 12),
                _detailSection(context, 'Charges', [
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
                if (request.status == 'Pending') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AuthActionButton(
                          onPressed: _saving ? null : _deny,
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.close, size: 18),
                              SizedBox(width: 6),
                              Text('Deny'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AuthActionButton(
                          onPressed: _saving ? null : _approve,
                          child: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.check, size: 18),
                                    SizedBox(width: 6),
                                    Text('Approve'),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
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
      padding: const EdgeInsets.symmetric(vertical: 9),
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

Widget _approvalFieldLabel(BuildContext context, String label) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

String _driverLabel(Account driver) {
  final name = '${driver.firstName} ${driver.lastName}'.trim();
  if (name.isNotEmpty) return name;
  return driver.accountCode.isEmpty ? 'Assigned driver' : driver.accountCode;
}

class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppErrorMessage(message),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
