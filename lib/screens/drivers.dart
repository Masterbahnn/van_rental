import 'dart:async';

import 'package:flutter/material.dart';

import '../auth_page.dart';
import '../database/account.dart';
import '../database/driver_rating.dart';
import '../services/app_errors.dart';
import 'management/feedback.dart' show FeedbackForm;

typedef DriverSummaryLoader = Future<List<DriverSummary>> Function(
  String query,
);

enum _DriverSort { name, highestRated, lowestRated }

class DriverListScreen extends StatefulWidget {
  final Account currentAccount;
  final DriverSummaryLoader? loadDrivers;

  const DriverListScreen({
    super.key,
    required this.currentAccount,
    this.loadDrivers,
  });

  @override
  State<DriverListScreen> createState() => _DriverListScreenState();
}

class _DriverListScreenState extends State<DriverListScreen> {
  final _searchController = TextEditingController();
  late Future<List<DriverSummary>> _drivers;
  Timer? _searchDebounce;
  int _minimumRating = 0;
  _DriverSort _sort = _DriverSort.name;

  @override
  void initState() {
    super.initState();
    _drivers = _fetchDrivers('');
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    _searchDebounce?.cancel();
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _drivers = _fetchDrivers(query);
      });
    });
  }

  Future<List<DriverSummary>> _fetchDrivers(String query) {
    return widget.loadDrivers?.call(query) ??
        DriverRating.fetchDriverSummaries(query: query);
  }

  void _reload() {
    _searchDebounce?.cancel();
    setState(() {
      _drivers = _fetchDrivers(_searchController.text);
    });
  }

  String _driverName(DriverSummary driver) {
    if (driver.name.isNotEmpty) return driver.name;
    if (driver.email.isNotEmpty) return driver.email;
    return 'Driver #${driver.id}';
  }

  List<DriverSummary> _filterAndSort(List<DriverSummary> drivers) {
    final query = _searchController.text.trim().toLowerCase();
    final results = drivers.where((driver) {
      final matchesSearch =
          query.isEmpty ||
          [
            driver.name,
            driver.email,
            driver.accountCode,
            driver.contactNo,
            driver.address,
          ].any((value) => value.toLowerCase().contains(query));
      final rating = driver.averageRating;
      final matchesRating =
          _minimumRating == 0 || (rating != null && rating >= _minimumRating);
      return matchesSearch && matchesRating;
    }).toList();

    results.sort((first, second) {
      final nameOrder = _driverName(first)
          .toLowerCase()
          .compareTo(_driverName(second).toLowerCase());
      final firstRating = first.averageRating;
      final secondRating = second.averageRating;
      switch (_sort) {
        case _DriverSort.name:
          return nameOrder;
        case _DriverSort.highestRated:
          if (firstRating == null && secondRating == null) return nameOrder;
          if (firstRating == null) return 1;
          if (secondRating == null) return -1;
          final ratingOrder = secondRating.compareTo(firstRating);
          return ratingOrder == 0 ? nameOrder : ratingOrder;
        case _DriverSort.lowestRated:
          if (firstRating == null && secondRating == null) return nameOrder;
          if (firstRating == null) return 1;
          if (secondRating == null) return -1;
          final ratingOrder = firstRating.compareTo(secondRating);
          return ratingOrder == 0 ? nameOrder : ratingOrder;
      }
    });
    return results;
  }

  Future<void> _openDriver(DriverSummary driver) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => DriverInfoScreen(
          driver: Account(
            id: driver.id,
            accountCode: driver.accountCode,
            accountType: driver.accountType,
            email: driver.email,
            firstName: driver.firstName,
            lastName: driver.lastName,
            contactNo: driver.contactNo,
            address: driver.address,
          ),
          currentAccount: widget.currentAccount,
        ),
      ),
    );
  }

  Widget _searchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: AuthFormCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthFieldLabel(label: 'Search drivers'),
            TextField(
              key: const ValueKey('driver-search'),
              controller: _searchController,
              onChanged: _search,
              decoration: authInputDecoration(
                context,
                hintText: 'Name, email or account details',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _search('');
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthFieldLabel(label: 'Minimum rating'),
                      DropdownButtonFormField<int?>(
                        key: const ValueKey('driver-rating-filter'),
                        initialValue: _minimumRating,
                        isExpanded: true,
                        decoration: authInputDecoration(context),
                        items: [
                          const DropdownMenuItem<int>(
                            value: 0,
                            child: Text('Any rating'),
                          ),
                          for (final rating in [5, 4, 3, 2, 1])
                            DropdownMenuItem<int>(
                              value: rating,
                              child: Text('$rating+ stars'),
                            ),
                        ],
                        onChanged: (rating) {
                          if (rating != null) {
                            setState(() => _minimumRating = rating);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthFieldLabel(label: 'Sort by'),
                      DropdownButtonFormField<_DriverSort>(
                        key: const ValueKey('driver-sort-filter'),
                        initialValue: _sort,
                        isExpanded: true,
                        decoration: authInputDecoration(context),
                        items: const [
                          DropdownMenuItem(
                            value: _DriverSort.name,
                            child: Text('Name A-Z'),
                          ),
                          DropdownMenuItem(
                            value: _DriverSort.highestRated,
                            child: Text('Highest rated'),
                          ),
                          DropdownMenuItem(
                            value: _DriverSort.lowestRated,
                            child: Text('Lowest rated'),
                          ),
                        ],
                        onChanged: (sort) {
                          if (sort != null) setState(() => _sort = sort);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Drivers'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Refresh drivers',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          _searchAndFilters(),
          Expanded(
            child: FutureBuilder<List<DriverSummary>>(
              future: _drivers,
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
                              code: AppErrorCodes.driverLoad,
                              message: 'Unable to load drivers.',
                              error: snapshot.error,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AuthActionButton(
                            onPressed: _reload,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final drivers = _filterAndSort(
                  snapshot.data ?? const <DriverSummary>[],
                );
                if (drivers.isEmpty) {
                  return Center(
                    child: Text(
                      _searchController.text.trim().isEmpty &&
                              _minimumRating == 0
                          ? 'No drivers are listed yet.'
                          : 'No drivers match your search and filters.',
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: drivers.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final driver = drivers[index];
                    final name = _driverName(driver);
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_outline),
                        ),
                        title: Text(name.isEmpty ? 'Driver' : name),
                        isThreeLine: true,
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(driver.email),
                            const SizedBox(height: 3),
                            _DriverRatingStars(driver: driver),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openDriver(driver),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverRatingStars extends StatelessWidget {
  final DriverSummary driver;

  const _DriverRatingStars({required this.driver});

  @override
  Widget build(BuildContext context) {
    final rating = driver.averageRating;
    final ratingLabel = driver.ratingCount == 0 || rating == null
        ? 'No ratings'
        : '${rating.toStringAsFixed(1)} (${driver.ratingCount})';
    return Semantics(
      label: rating == null
          ? 'No ratings'
          : '${rating.toStringAsFixed(1)} out of 5, '
                '${driver.ratingCount} ratings',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < 5; index++)
            Icon(
              rating == null
                  ? Icons.star_border
                  : rating >= index + 1
                  ? Icons.star
                  : rating >= index + 0.5
                  ? Icons.star_half
                  : Icons.star_border,
              color: rating == null
                  ? Theme.of(context).colorScheme.outline
                  : Colors.amber.shade800,
              size: 15,
            ),
          const SizedBox(width: 4),
          Text(ratingLabel, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class DriverInfoScreen extends StatefulWidget {
  final Account driver;
  final Account currentAccount;

  const DriverInfoScreen({
    super.key,
    required this.driver,
    required this.currentAccount,
  });

  @override
  State<DriverInfoScreen> createState() => _DriverInfoScreenState();
}

class _DriverInfoScreenState extends State<DriverInfoScreen> {
  late Future<List<DriverFeedbackDetails>> _feedback;

  @override
  void initState() {
    super.initState();
    _feedback = DriverRating.fetchForDriver(widget.driver.id);
  }

  void _reloadFeedback() {
    setState(() {
      _feedback = DriverRating.fetchForDriver(widget.driver.id);
    });
  }

  Future<void> _createFeedback() async {
    final name = '${widget.driver.firstName} ${widget.driver.lastName}'.trim();
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => FeedbackForm(
          account: widget.currentAccount,
          driverFeedback: true,
          driverAccountId: widget.driver.id,
          driverName: name,
        ),
      ),
    );
    if (created == true && mounted) _reloadFeedback();
  }

  Widget _feedbackSection() {
    return FutureBuilder<List<DriverFeedbackDetails>>(
      future: _feedback,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppErrorMessage(
                formatAppError(
                  code: AppErrorCodes.feedbackLoad,
                  message: 'Unable to load driver feedback.',
                  error: snapshot.error,
                ),
              ),
              TextButton.icon(
                onPressed: _reloadFeedback,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          );
        }

        final feedback = snapshot.data ?? const <DriverFeedbackDetails>[];
        if (feedback.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No feedback yet. Be the first to rate this driver.'),
          );
        }

        final average =
            feedback.fold<int>(0, (total, item) => total + item.rating) /
            feedback.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${average.toStringAsFixed(1)} / 5 · ${feedback.length} '
              '${feedback.length == 1 ? 'rating' : 'ratings'}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final item in feedback)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text('${item.rating} / 5'),
                          const Spacer(),
                          Expanded(
                            child: Text(
                              item.raterName.isNotEmpty
                                  ? item.raterName
                                  : item.raterEmail.isNotEmpty
                                  ? item.raterEmail
                                  : 'Account #${item.raterAccountId}',
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                      if (item.description?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(item.description!),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final driver = widget.driver;
    final name = '${driver.firstName} ${driver.lastName}'.trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Driver information')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AuthFormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: Icon(
                      Icons.person_outline,
                      size: 36,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name.isEmpty ? 'Driver' : name,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                _DriverInfoRow(
                  label: 'Account code',
                  value: driver.accountCode,
                ),
                _DriverInfoRow(label: 'Role', value: driver.accountType),
                _DriverInfoRow(label: 'Email', value: driver.email),
                _DriverInfoRow(
                  label: 'Contact number',
                  value: driver.contactNo.isEmpty
                      ? 'Not provided'
                      : driver.contactNo,
                ),
                _DriverInfoRow(
                  label: 'Address',
                  value: driver.address.isEmpty
                      ? 'Not provided'
                      : driver.address,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Driver feedback',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              AuthActionButton(
                onPressed: _createFeedback,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.rate_review_outlined, size: 18),
                    SizedBox(width: 6),
                    Text('Rate'),
                  ],
                ),
              ),
            ],
          ),
          _feedbackSection(),
        ],
      ),
    );
  }
}

class _DriverInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _DriverInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: Theme.of(context).textTheme.titleSmall),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
