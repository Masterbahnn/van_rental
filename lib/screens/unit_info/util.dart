import 'dart:async';

import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../database/destination.dart';
import '../../database/driver_rating.dart';
import '../../database/rent_request.dart';
import '../../database/unit.dart';
import '../../services/app_errors.dart';
import '../../services/rent_request_email.dart';
import '../../services/rent_request_notification.dart';

typedef RentRequestNotificationSender = Future<void> Function({
  required List<String> recipients,
  required String requesterEmail,
  required String subject,
  required String body,
});

class RentRequestScreen extends StatefulWidget {
  final Unit unit;
  final Account account;
  final Future<List<Destination>> Function()? loadDestinations;
  final Future<List<DriverSummary>> Function()? loadDrivers;
  final RentRequestNotificationSender? sendNotification;

  const RentRequestScreen({
    super.key,
    required this.unit,
    required this.account,
    this.loadDestinations,
    this.loadDrivers,
    this.sendNotification,
  });

  @override
  State<RentRequestScreen> createState() => _RentRequestScreenState();
}

class _RentRequestScreenState extends State<RentRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _destinationFieldKey = GlobalKey<FormFieldState<int>>();
  final _driverFieldKey = GlobalKey<FormFieldState<int>>();
  final _passengerCountController = TextEditingController(text: '1');
  final _daysController = TextEditingController(text: '1');
  late Future<List<Destination>> _destinations;
  late Future<List<DriverSummary>> _drivers;
  int? _destinationId;
  DriverSummary? _selectedDriver;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _destinations = widget.loadDestinations?.call() ?? Destination.fetchAll();
    _drivers =
        widget.loadDrivers?.call() ?? DriverRating.fetchDriverSummaries();
  }

  @override
  void dispose() {
    _passengerCountController.dispose();
    _daysController.dispose();
    super.dispose();
  }

  String? _validatePassengerCount(String? value) {
    final passengerCount = int.tryParse(value?.trim() ?? '');
    if (passengerCount == null || passengerCount < 1) {
      return 'Enter at least one passenger.';
    }
    if (passengerCount > widget.unit.passengerMax) {
      return 'This unit can carry up to ${widget.unit.passengerMax} passengers.';
    }
    return null;
  }

  String? _validateDays(String? value) {
    final days = int.tryParse(value?.trim() ?? '');
    if (days == null || days < 1) {
      return 'Enter at least one day.';
    }
    return null;
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  void _showNotificationMessage(
    ScaffoldMessengerState messenger,
    String message, {
    bool isError = false,
  }) {
    debugPrint(message);
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError
            ? Theme.of(messenger.context).colorScheme.error
            : null,
      ),
    );
  }

  Future<void> _notifyManagement({
    required RentRequest request,
    required Destination destination,
    required DriverSummary driver,
    required ScaffoldMessengerState messenger,
  }) async {
    final requesterEmail = widget.account.email.trim();
    if (requesterEmail.isEmpty) {
      _showNotificationMessage(
        messenger,
        formatAppError(
          code: AppErrorCodes.notification,
          message: 'Your account does not have a reply-to email address.',
        ),
        isError: true,
      );
      return;
    }

    try {
      final managementEmails = (await Account.fetchManagementEmails()).where((
        email,
      ) {
        final normalized = email.toLowerCase();
        return normalized != requesterEmail.toLowerCase() &&
            normalized != Account.systemNotificationEmail.toLowerCase();
      }).toList();
      if (managementEmails.isEmpty) {
        _showNotificationMessage(
          messenger,
          formatAppError(
            code: AppErrorCodes.notificationRecipients,
            message: 'No manager or admin email addresses were found.',
          ),
          isError: true,
        );
        return;
      }

      final sendNotification =
          widget.sendNotification ?? sendRentRequestNotification;
      await sendNotification(
        recipients: managementEmails,
        requesterEmail: requesterEmail,
        subject: 'Rental request ${request.code}',
        body: buildRentRequestEmailBody(
          requester: widget.account,
          request: request,
          unit: widget.unit,
          destination: destination,
          driverName: driver.displayName,
        ),
      );
      _showNotificationMessage(
        messenger,
        'Management notification started for rental request ${request.code}.',
      );
    } catch (error) {
      _showNotificationMessage(
        messenger,
        formatAppError(
          code: AppErrorCodes.notification,
          message:
              'The request was saved, but its notification could not be sent.',
          error: error,
        ),
        isError: true,
      );
    }
  }

  Future<void> _submit(List<Destination> destinations) async {
    if (widget.account.id <= 0) {
      _showMessage(
        'Sign in before submitting a rental request.',
        isError: true,
      );
      return;
    }
    if (widget.unit.status != 'active') {
      _showMessage('This unit is not currently available.', isError: true);
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final selectedDriver = _selectedDriver;
    if (selectedDriver == null) {
      _showMessage('Choose a driver.', isError: true);
      return;
    }

    Destination? selectedDestination;
    for (final destination in destinations) {
      if (destination.id == _destinationId) {
        selectedDestination = destination;
        break;
      }
    }

    if (selectedDestination == null) {
      _showMessage('Choose a destination.', isError: true);
      return;
    }

    setState(() => _submitting = true);
    final request = RentRequest(
      accountId: widget.account.id,
      unitId: widget.unit.id,
      destinationId: selectedDestination.id,
      driverAccountId: selectedDriver.id,
      passengerCount: int.parse(_passengerCountController.text.trim()),
      days: int.parse(_daysController.text.trim()),
      rate: widget.unit.price,
    );
    try {
      await request.add();
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        _showMessage(
          formatAppError(
            code: AppErrorCodes.requestSubmit,
            message: 'Unable to submit your rental request.',
            error: error,
          ),
          isError: true,
        );
      }
      return;
    }

    if (!mounted) return;

    setState(() => _submitting = false);
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    unawaited(
      _notifyManagement(
        request: request,
        destination: selectedDestination,
        driver: selectedDriver,
        messenger: messenger,
      ),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Request submitted'),
        content: Text(
          'Your request code is ${request.code}.\n'
          'Management will be notified in the background.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (!mounted) return;

    if (mounted) Navigator.pop(context, true);
  }

  void _reloadDestinations() {
    final destinations =
        widget.loadDestinations?.call() ?? Destination.fetchAll();
    _destinationFieldKey.currentState?.didChange(null);
    setState(() {
      _destinations = destinations;
      _destinationId = null;
    });
  }

  void _reloadDrivers() {
    final drivers =
        widget.loadDrivers?.call() ?? DriverRating.fetchDriverSummaries();
    _driverFieldKey.currentState?.didChange(null);
    setState(() {
      _drivers = drivers;
      _selectedDriver = null;
    });
  }

  Future<DriverSummary?> _chooseDriver(List<DriverSummary> drivers) {
    return showModalBottomSheet<DriverSummary>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _DriverPickerSheet(drivers: drivers),
    );
  }

  Future<Destination?> _chooseDestination(List<Destination> destinations) {
    return showModalBottomSheet<Destination>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _DestinationPickerSheet(destinations: destinations),
    );
  }

  Widget _destinationSelector(List<Destination> destinations) {
    Destination? selectedDestination;
    for (final destination in destinations) {
      if (destination.id == _destinationId) {
        selectedDestination = destination;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthFieldLabel(label: 'Destination'),
        FormField<int>(
          key: _destinationFieldKey,
          validator: (value) => value == null ? 'Choose a destination.' : null,
          builder: (field) => InkWell(
            key: const ValueKey('request-destination-field'),
            borderRadius: BorderRadius.circular(10),
            onTap: _submitting
                ? null
                : () async {
                    final destination = await _chooseDestination(destinations);
                    if (destination == null || !mounted) return;
                    setState(() => _destinationId = destination.id);
                    field.didChange(destination.id);
                  },
            child: InputDecorator(
              isEmpty: selectedDestination == null,
              decoration: authInputDecoration(
                context,
                prefixIcon: const Icon(Icons.route_outlined),
                suffixIcon: const Icon(Icons.arrow_drop_down),
                errorText: field.errorText,
              ),
              child: selectedDestination == null
                  ? const Text('Choose a destination')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${selectedDestination.from} to ${selectedDestination.to}',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          '${selectedDestination.kilometers} km',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _driverRating(DriverSummary driver) {
    return _DriverRatingView(driver: driver);
  }

  Widget _driverSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthFieldLabel(label: 'Driver'),
        FutureBuilder<List<DriverSummary>>(
          future: _drivers,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return FormField<int>(
                key: _driverFieldKey,
                validator: (value) => value == null ? 'Choose a driver.' : null,
                builder: (field) => InputDecorator(
                  decoration: authInputDecoration(
                    context,
                    prefixIcon: const Icon(Icons.person_search_outlined),
                    errorText: field.errorText,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Loading drivers...'),
                    ],
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return FormField<int>(
                key: _driverFieldKey,
                validator: (value) => value == null ? 'Choose a driver.' : null,
                builder: (field) => InputDecorator(
                  decoration: authInputDecoration(
                    context,
                    prefixIcon: const Icon(Icons.person_search_outlined),
                    errorText: field.errorText,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppErrorMessage(
                          formatAppError(
                            code: AppErrorCodes.driverLoad,
                            message: 'Unable to load drivers.',
                            error: snapshot.error,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Retry loading drivers',
                        onPressed: _reloadDrivers,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ),
              );
            }

            final drivers = snapshot.data ?? const <DriverSummary>[];
            return FormField<int>(
              key: _driverFieldKey,
              validator: (value) => value == null ? 'Choose a driver.' : null,
              builder: (field) => InkWell(
                key: const ValueKey('request-driver-field'),
                borderRadius: BorderRadius.circular(10),
                onTap: _submitting || drivers.isEmpty
                    ? null
                    : () async {
                        final driver = await _chooseDriver(drivers);
                        if (driver == null || !mounted) return;
                        setState(() => _selectedDriver = driver);
                        field.didChange(driver.id);
                      },
                child: InputDecorator(
                  isEmpty: _selectedDriver == null,
                  decoration: authInputDecoration(
                    context,
                    prefixIcon: const Icon(Icons.person_search_outlined),
                    suffixIcon: drivers.isEmpty
                        ? IconButton(
                            tooltip: 'Refresh drivers',
                            onPressed: _reloadDrivers,
                            icon: const Icon(Icons.refresh),
                          )
                        : const Icon(Icons.arrow_drop_down),
                    errorText: field.errorText,
                  ),
                  child: _selectedDriver == null
                      ? Text(
                          drivers.isEmpty
                              ? 'No drivers available'
                              : 'Choose a driver',
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedDriver!.displayName.isEmpty
                                  ? 'Driver #${_selectedDriver!.id}'
                                  : _selectedDriver!.displayName,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            _driverRating(_selectedDriver!),
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildForm(List<Destination> destinations) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: AuthFormCard(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                widget.unit.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text('Rate per day: ${widget.unit.price.toStringAsFixed(2)}'),
              const SizedBox(height: 12),
              _destinationSelector(destinations),
              const SizedBox(height: 10),
              _driverSelector(),
              const SizedBox(height: 10),
              AuthTextField(
                controller: _passengerCountController,
                label: 'Passengers',
                helperText: 'Maximum ${widget.unit.passengerMax}',
                keyboardType: TextInputType.number,
                validator: _validatePassengerCount,
              ),
              const SizedBox(height: 8),
              AuthTextField(
                controller: _daysController,
                label: 'Rental days',
                helperText: 'Minimum 1 day',
                keyboardType: TextInputType.number,
                validator: _validateDays,
              ),
              const SizedBox(height: 16),
              AuthActionButton(
                onPressed: _submitting ? null : () => _submit(destinations),
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Submit rental request'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request rent')),
      body: FutureBuilder<List<Destination>>(
        future: _destinations,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppErrorMessage(
                    formatAppError(
                      code: AppErrorCodes.destinationLoad,
                      message: 'Unable to load destinations.',
                      error: snapshot.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AuthActionButton(
                    onPressed: _reloadDestinations,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final destinations = snapshot.data ?? const <Destination>[];
          if (destinations.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Add a destination before requesting a rental.'),
                  const SizedBox(height: 12),
                  AuthActionButton(
                    onPressed: _reloadDestinations,
                    child: const Text('Refresh'),
                  ),
                ],
              ),
            );
          }
          return _buildForm(destinations);
        },
      ),
    );
  }
}

class _DestinationPickerSheet extends StatefulWidget {
  final List<Destination> destinations;

  const _DestinationPickerSheet({required this.destinations});

  @override
  State<_DestinationPickerSheet> createState() =>
      _DestinationPickerSheetState();
}

class _DestinationPickerSheetState extends State<_DestinationPickerSheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final destinations = widget.destinations.where((destination) {
      final searchableText =
          '${destination.from} ${destination.to} ${destination.code} '
                  '${destination.kilometers}'
              .toLowerCase();
      return searchableText.contains(query);
    }).toList();
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;

    return SizedBox(
      height: availableHeight * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Choose a destination',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const ValueKey('request-destination-search'),
              controller: _searchController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: authInputDecoration(
                context,
                hintText: 'Search destinations',
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: destinations.isEmpty
                ? const Center(
                    child: Text('No destinations match your search.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: destinations.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final destination = destinations[index];
                      return Card(
                        child: ListTile(
                          key: ValueKey(
                            'request-destination-${destination.id}',
                          ),
                          title: Text(
                            '${destination.from} to ${destination.to}',
                          ),
                          subtitle: Text(
                            '${destination.kilometers} km · ${destination.code}',
                          ),
                          onTap: () => Navigator.pop(context, destination),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DriverPickerSheet extends StatefulWidget {
  final List<DriverSummary> drivers;

  const _DriverPickerSheet({required this.drivers});

  @override
  State<_DriverPickerSheet> createState() => _DriverPickerSheetState();
}

class _DriverPickerSheetState extends State<_DriverPickerSheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final drivers = widget.drivers.where((driver) {
      final searchableText =
          '${driver.displayName} ${driver.email} ${driver.accountCode}'
              .toLowerCase();
      return searchableText.contains(query);
    }).toList();
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;

    return SizedBox(
      height: availableHeight * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Choose a driver',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const ValueKey('request-driver-search'),
              controller: _searchController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: authInputDecoration(
                context,
                hintText: 'Search drivers',
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: drivers.isEmpty
                ? const Center(child: Text('No drivers match your search.'))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: drivers.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final driver = drivers[index];
                      return Card(
                        child: ListTile(
                          key: ValueKey('request-driver-${driver.id}'),
                          title: Text(
                            driver.displayName.isEmpty
                                ? 'Driver #${driver.id}'
                                : driver.displayName,
                          ),
                          subtitle: driver.email.isEmpty
                              ? null
                              : Text(driver.email),
                          trailing: _DriverRatingView(driver: driver),
                          onTap: () => Navigator.pop(context, driver),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DriverRatingView extends StatelessWidget {
  final DriverSummary driver;

  const _DriverRatingView({required this.driver});

  @override
  Widget build(BuildContext context) {
    final rating = driver.averageRating;
    return Row(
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
        Text(
          driver.ratingCount == 0 || rating == null
              ? 'No ratings'
              : '${rating.toStringAsFixed(1)} (${driver.ratingCount})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
