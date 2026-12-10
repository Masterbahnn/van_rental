import 'package:flutter/material.dart';

import '../database/account.dart';
import '../database/rent_request.dart';
import '../services/app_errors.dart';
import '../utils/date_time_format.dart';
import '../utils/date_sort.dart';
import 'rent_request.dart';

class RentRequests extends StatefulWidget {
  final Account account;
  final Future<List<RentRequestDetails>> Function()? loadRequests;

  const RentRequests({super.key, required this.account, this.loadRequests});

  @override
  RentRequestsState createState() => RentRequestsState();
}

class RentRequestsState extends State<RentRequests> {
  late Future<List<RentRequestDetails>> _requests;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _newestFirst = true;

  @override
  void initState() {
    super.initState();
    _requests = _fetchRequests();
  }

  Future<List<RentRequestDetails>> _fetchRequests() {
    return widget.loadRequests?.call() ??
        RentRequest.fetchForAccount(widget.account.id);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final requests = _fetchRequests();
    setState(() => _requests = requests);
    await requests;
  }

  List<RentRequestDetails> _searchRequests(List<RentRequestDetails> requests) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return requests;

    return requests.where((request) {
      final searchableText = [
        request.code,
        request.status,
        request.unitName,
        request.unitCode,
        request.plateNumber,
        request.driverName,
        request.destinationFrom,
        request.destinationTo,
      ].whereType<String>().join(' ').toLowerCase();
      return searchableText.contains(query);
    }).toList();
  }

  Widget _buildRequests(List<RentRequestDetails> requests) {
    final filteredRequests = sortByDate(
      _searchRequests(requests),
      dateOf: (request) => request.createdAt,
      newestFirst: _newestFirst,
    );
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: filteredRequests.isEmpty ? 3 : filteredRequests.length + 2,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('my-request-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search requests',
                hintText: 'Code, unit, route or driver',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                      ),
              ),
            );
          }
          if (index == 1) {
            return DropdownButtonFormField<bool>(
              key: const ValueKey('my-request-date-sort'),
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
                  requests.isEmpty
                      ? 'You have no rental requests yet.'
                      : 'No requests match your search.',
                ),
              ),
            );
          }

          final request = filteredRequests[index - 2];
          final driverName = request.driverName?.isNotEmpty == true
              ? request.driverName!
              : 'Unassigned';
          final driverRating = request.driverRatingCount > 0
              ? request.driverAverageRating
              : null;
          final route = _routeLabel(
            request.destinationFrom,
            request.destinationTo,
          );
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      RentRequestDetailScreen(request: request),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  request.code,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              _RequestStatusChip(status: request.status),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            request.unitName ?? 'Unit unavailable',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          if (route.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            _RequestMeta(
                              icon: Icons.route_outlined,
                              label: route,
                            ),
                          ],
                          const SizedBox(height: 7),
                          _RequestMeta(
                            icon: Icons.person_outline,
                            label: driverRating == null
                                ? 'Driver: $driverName'
                                : 'Driver: $driverName · ${driverRating.toStringAsFixed(1)} / 5',
                          ),
                          if (request.createdAt != null) ...[
                            const SizedBox(height: 5),
                            _RequestMeta(
                              icon: Icons.calendar_today_outlined,
                              label:
                                  'Requested: ${formatDateTime(context, request.createdAt)}',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void reload() {
    setState(() {
      _requests = _fetchRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Requests'),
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
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppErrorMessage(
                      formatAppError(
                        code: AppErrorCodes.requestLoad,
                        message: 'Unable to load your rental requests.',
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

          return _buildRequests(snapshot.data ?? const <RentRequestDetails>[]);
        },
      ),
    );
  }
}

String _routeLabel(String? from, String? to) {
  final start = from?.trim() ?? '';
  final end = to?.trim() ?? '';
  if (start.isEmpty) return end;
  if (end.isEmpty) return start;
  return '$start to $end';
}

class _RequestStatusChip extends StatelessWidget {
  final String status;

  const _RequestStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RequestMeta extends StatelessWidget {
  final IconData icon;
  final String label;

  const _RequestMeta({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
