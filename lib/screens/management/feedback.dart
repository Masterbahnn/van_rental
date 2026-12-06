import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../database/driver_rating.dart';
import '../../database/experience_rating.dart';
import '../../services/app_errors.dart';

class FeedbackManagement extends StatefulWidget {
  final Account account;
  final Future<List<ExperienceFeedback>> Function()? loadExperienceFeedback;
  final Future<List<DriverFeedbackDetails>> Function()? loadDriverFeedback;

  const FeedbackManagement({
    super.key,
    required this.account,
    this.loadExperienceFeedback,
    this.loadDriverFeedback,
  });

  @override
  State<FeedbackManagement> createState() => FeedbackManagementState();
}

class FeedbackManagementState extends State<FeedbackManagement> {
  static const _allExperienceTypes = 'All types';

  late Future<List<ExperienceFeedback>> _experienceFeedback;
  late Future<List<DriverFeedbackDetails>> _driverFeedback;
  final _driverSearchController = TextEditingController();
  bool _showDriverFeedback = false;
  String _experienceTypeFilter = _allExperienceTypes;
  int? _experienceRatingFilter;
  int? _driverRatingFilter;

  @override
  void initState() {
    super.initState();
    _loadFeedback();
  }

  @override
  void dispose() {
    _driverSearchController.dispose();
    super.dispose();
  }

  void _loadFeedback() {
    _experienceFeedback =
        widget.loadExperienceFeedback?.call() ?? ExperienceRating.fetchAll();
    _driverFeedback =
        widget.loadDriverFeedback?.call() ?? DriverRating.fetchAll();
  }

  void reload() {
    setState(_loadFeedback);
  }

  Future<void> _refresh() async {
    _loadFeedback();
    setState(() {});
    await Future.wait([_experienceFeedback, _driverFeedback]);
  }

  Future<void> _createFeedback() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => FeedbackForm(
          account: widget.account,
          driverFeedback: _showDriverFeedback,
        ),
      ),
    );
    if (created == true && mounted) reload();
  }

  Widget _rating(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (index) => Icon(
          index < rating ? Icons.star : Icons.star_border,
          size: 18,
          color: Colors.amber.shade800,
        ),
      ),
    );
  }

  String _raterLabel(String name, String email, int accountId) {
    if (name.isNotEmpty) return name;
    if (email.isNotEmpty) return email;
    return 'Account #$accountId';
  }

  List<ExperienceFeedback> _filterExperienceFeedback(
    List<ExperienceFeedback> feedback,
  ) {
    return feedback.where((item) {
      final matchesType =
          _experienceTypeFilter == _allExperienceTypes ||
          item.experienceType == _experienceTypeFilter;
      final matchesRating =
          _experienceRatingFilter == null ||
          item.rating == _experienceRatingFilter;
      return matchesType && matchesRating;
    }).toList();
  }

  List<DriverFeedbackDetails> _filterDriverFeedback(
    List<DriverFeedbackDetails> feedback,
  ) {
    final query = _driverSearchController.text.trim().toLowerCase();
    return feedback.where((item) {
      final driverName = item.driverName.isEmpty
          ? 'Driver #${item.driverAccountId}'
          : item.driverName;
      final matchesName =
          query.isEmpty || driverName.toLowerCase().contains(query);
      final matchesRating =
          _driverRatingFilter == null || item.rating == _driverRatingFilter;
      return matchesName && matchesRating;
    }).toList();
  }

  Widget _ratingFilter({
    required int? selectedRating,
    required ValueChanged<int?> onSelected,
  }) {
    return AuthRatingFilter(
      selectedRating: selectedRating,
      onSelected: onSelected,
    );
  }

  Widget _filterControls() {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: AuthFormCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? colorScheme.surfaceContainerHighest
                      : colorScheme.surfaceContainerLowest,
                ),
                foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
                side: WidgetStatePropertyAll(
                  BorderSide(color: colorScheme.outline),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
              segments: const [
                ButtonSegment(value: false, label: Text('Experience')),
                ButtonSegment(value: true, label: Text('Drivers')),
              ],
              selected: {_showDriverFeedback},
              onSelectionChanged: (selection) {
                setState(() => _showDriverFeedback = selection.first);
              },
            ),
            const SizedBox(height: 8),
            if (_showDriverFeedback) ...[
              const AuthFieldLabel(label: 'Search drivers'),
              TextField(
                key: const ValueKey('driver-feedback-search'),
                controller: _driverSearchController,
                onChanged: (_) => setState(() {}),
                decoration: authInputDecoration(
                  context,
                  hintText: 'Search drivers',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _driverSearchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _driverSearchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.clear),
                        ),
                ),
              ),
            ] else ...[
              const AuthFieldLabel(label: 'Experience type'),
              DropdownButtonFormField<String>(
                initialValue: _experienceTypeFilter,
                isExpanded: true,
                decoration: authInputDecoration(context),
                items: [
                  const DropdownMenuItem(
                    value: _allExperienceTypes,
                    child: Text(_allExperienceTypes),
                  ),
                  ...ExperienceRating.experienceTypes.map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  ),
                ],
                onChanged: (type) {
                  if (type != null) {
                    setState(() => _experienceTypeFilter = type);
                  }
                },
              ),
            ],
            const SizedBox(height: 8),
            _ratingFilter(
              selectedRating: _showDriverFeedback
                  ? _driverRatingFilter
                  : _experienceRatingFilter,
              onSelected: (rating) {
                setState(() {
                  if (_showDriverFeedback) {
                    _driverRatingFilter = rating;
                  } else {
                    _experienceRatingFilter = rating;
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _experienceList(List<ExperienceFeedback> feedback) {
    if (feedback.isEmpty) return _emptyList();
    final filteredFeedback = _filterExperienceFeedback(feedback);
    if (filteredFeedback.isEmpty) {
      return _emptyFilteredList(
        'No experience feedback matches these filters.',
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredFeedback.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = filteredFeedback[index];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.experienceType,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  _rating(item.rating),
                  const SizedBox(height: 6),
                  Text(
                    'By ${_raterLabel(item.raterName, item.raterEmail, item.raterAccountId)}',
                  ),
                  if (item.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 6),
                    Text(item.description!),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _driverList(List<DriverFeedbackDetails> feedback) {
    if (feedback.isEmpty) return _emptyList();
    final filteredFeedback = _filterDriverFeedback(feedback);
    if (filteredFeedback.isEmpty) {
      return _emptyFilteredList('No driver feedback matches these filters.');
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredFeedback.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = filteredFeedback[index];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.driverName.isEmpty
                        ? 'Driver #${item.driverAccountId}'
                        : item.driverName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  _rating(item.rating),
                  const SizedBox(height: 6),
                  Text(
                    'By ${_raterLabel(item.raterName, item.raterEmail, item.raterAccountId)}',
                  ),
                  if (item.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 6),
                    Text(item.description!),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _emptyList() {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 180),
          Center(
            child: Text(
              _showDriverFeedback
                  ? 'There is no driver feedback yet.'
                  : 'There is no experience feedback yet.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyFilteredList(String message) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 180),
          Center(child: AppErrorMessage(message)),
        ],
      ),
    );
  }

  Widget _loadError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppErrorMessage(
              formatAppError(
                code: AppErrorCodes.feedbackLoad,
                message: 'Unable to load feedback.',
                error: error,
              ),
            ),
            const SizedBox(height: 12),
            AuthActionButton(onPressed: reload, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Feedback'),
        actions: [
          IconButton(
            tooltip: 'Refresh feedback',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          _filterControls(),
          Expanded(
            child: _showDriverFeedback
                ? FutureBuilder<List<DriverFeedbackDetails>>(
                    future: _driverFeedback,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) return _loadError(snapshot.error!);
                      return _driverList(snapshot.data ?? const []);
                    },
                  )
                : FutureBuilder<List<ExperienceFeedback>>(
                    future: _experienceFeedback,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) return _loadError(snapshot.error!);
                      return _experienceList(snapshot.data ?? const []);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createFeedback,
        icon: const Icon(Icons.rate_review_outlined),
        label: Text(_showDriverFeedback ? 'Rate a driver' : 'Add feedback'),
      ),
    );
  }
}

class FeedbackForm extends StatefulWidget {
  final Account account;
  final bool driverFeedback;
  final int? driverAccountId;
  final String? driverName;

  const FeedbackForm({
    super.key,
    required this.account,
    required this.driverFeedback,
    this.driverAccountId,
    this.driverName,
  }) : assert(driverAccountId == null || driverFeedback);

  @override
  State<FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<FeedbackForm> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  late Future<List<Account>> _drivers;
  String _experienceType = ExperienceRating.experienceTypes.first;
  int _rating = 5;
  int? _driverAccountId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.driverFeedback && widget.driverAccountId == null) {
      _drivers = Account.searchDrivers();
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      if (widget.driverFeedback) {
        final driverId = widget.driverAccountId ?? _driverAccountId;
        if (driverId == null) {
          _showError('Select a driver before submitting feedback.');
          return;
        }
        await DriverRating(
          raterAccountId: widget.account.id,
          driverAccountId: driverId,
          rating: _rating,
          description: _descriptionController.text.trim(),
        ).add();
      } else {
        await ExperienceRating(
          raterAccountId: widget.account.id,
          rating: _rating,
          experienceType: _experienceType,
          description: _descriptionController.text.trim(),
        ).add();
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        _showError(
          formatAppError(
            code: AppErrorCodes.feedbackSubmit,
            message: 'Unable to submit feedback.',
            error: error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _ratingPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your rating', style: Theme.of(context).textTheme.titleMedium),
        Row(
          children: List.generate(
            5,
            (index) => IconButton(
              tooltip: '${index + 1} star${index == 0 ? '' : 's'}',
              onPressed: _saving
                  ? null
                  : () => setState(() => _rating = index + 1),
              icon: Icon(
                index < _rating ? Icons.star : Icons.star_border,
                color: Colors.amber.shade800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _driverSelector() {
    return FutureBuilder<List<Account>>(
      future: _drivers,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return AppErrorMessage(
            formatAppError(
              code: AppErrorCodes.driverLoad,
              message: 'Unable to load drivers.',
              error: snapshot.error,
            ),
          );
        }
        final drivers = snapshot.data ?? const <Account>[];
        if (drivers.isEmpty) return const Text('No driver accounts found.');
        return DropdownButtonFormField<int>(
          initialValue: _driverAccountId,
          decoration: const InputDecoration(labelText: 'Driver'),
          items: drivers
              .map(
                (driver) => DropdownMenuItem(
                  value: driver.id,
                  child: Text(
                    '${driver.firstName} ${driver.lastName}'.trim().isEmpty
                        ? driver.email
                        : '${driver.firstName} ${driver.lastName}'.trim(),
                  ),
                ),
              )
              .toList(),
          validator: (value) => value == null ? 'Select a driver.' : null,
          onChanged: _saving
              ? null
              : (value) => setState(() => _driverAccountId = value),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDriverFeedback = widget.driverFeedback;
    return Scaffold(
      appBar: AppBar(
        title: Text(isDriverFeedback ? 'Rate a driver' : 'Add feedback'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (isDriverFeedback)
              if (widget.driverAccountId == null)
                _driverSelector()
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Feedback for ${widget.driverName?.isNotEmpty == true ? widget.driverName : 'Driver'}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                )
            else
              DropdownButtonFormField<String>(
                initialValue: _experienceType,
                decoration: const InputDecoration(labelText: 'Experience type'),
                items: ExperienceRating.experienceTypes
                    .map(
                      (type) =>
                          DropdownMenuItem(value: type, child: Text(type)),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (type) {
                        if (type != null) {
                          setState(() => _experienceType = type);
                        }
                      },
              ),
            const SizedBox(height: 12),
            _ratingPicker(),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Your feedback',
                alignLabelWithHint: true,
              ),
              maxLines: 5,
              maxLength: isDriverFeedback ? 1000 : 255,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit feedback'),
            ),
          ],
        ),
      ),
    );
  }
}
