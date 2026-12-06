import 'package:flutter/material.dart';

import '../auth_page.dart';
import '../database/account.dart';
import '../database/experience_rating.dart';
import '../services/app_errors.dart';
import 'management/feedback.dart' show FeedbackForm;

class FeedbackExperienceScreen extends StatefulWidget {
  final Account currentAccount;
  final Future<List<ExperienceFeedback>> Function()? loadFeedback;

  const FeedbackExperienceScreen({
    super.key,
    required this.currentAccount,
    this.loadFeedback,
  });

  @override
  State<FeedbackExperienceScreen> createState() =>
      _FeedbackExperienceScreenState();
}

class _FeedbackExperienceScreenState extends State<FeedbackExperienceScreen> {
  static const _allExperienceTypes = 'All types';

  final _searchController = TextEditingController();
  late Future<List<ExperienceFeedback>> _feedback;
  String _experienceTypeFilter = _allExperienceTypes;
  int? _ratingFilter;

  @override
  void initState() {
    super.initState();
    _feedback = _fetchFeedback();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<ExperienceFeedback>> _fetchFeedback() {
    return widget.loadFeedback?.call() ?? ExperienceRating.fetchAll();
  }

  void _reload() {
    setState(() {
      _feedback = _fetchFeedback();
    });
  }

  Future<void> _refresh() async {
    final feedback = _fetchFeedback();
    setState(() => _feedback = feedback);
    await feedback;
  }

  Future<void> _addFeedback() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            FeedbackForm(account: widget.currentAccount, driverFeedback: false),
      ),
    );
    if (created == true && mounted) _reload();
  }

  Widget _ratingStars(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (index) => Icon(
          index < rating ? Icons.star : Icons.star_border,
          color: Colors.amber.shade800,
          size: 20,
        ),
      ),
    );
  }

  List<ExperienceFeedback> _filterFeedback(List<ExperienceFeedback> feedback) {
    final query = _searchController.text.trim().toLowerCase();
    return feedback.where((item) {
      final matchesType =
          _experienceTypeFilter == _allExperienceTypes ||
          item.experienceType == _experienceTypeFilter;
      final matchesRating =
          _ratingFilter == null || item.rating == _ratingFilter;
      final searchableText = [
        item.experienceType,
        item.raterName,
        item.raterEmail,
        item.description ?? '',
      ].join(' ').toLowerCase();
      return matchesType &&
          matchesRating &&
          (query.isEmpty || searchableText.contains(query));
    }).toList();
  }

  Widget _filterControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: AuthFormCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthFieldLabel(label: 'Search feedback'),
            TextField(
              key: const ValueKey('experience-feedback-search'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: authInputDecoration(
                context,
                hintText: 'Search type, name, email or comments',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            const AuthFieldLabel(label: 'Experience type'),
            DropdownButtonFormField<String>(
              key: const ValueKey('experience-type-filter'),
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
            const SizedBox(height: 8),
            const AuthFieldLabel(label: 'Rating'),
            AuthRatingFilter(
              selectedRating: _ratingFilter,
              onSelected: (rating) => setState(() => _ratingFilter = rating),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyFeedback(String message) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(child: AppErrorMessage(message)),
        ],
      ),
    );
  }

  Widget _feedbackList(List<ExperienceFeedback> feedback) {
    if (feedback.isEmpty) {
      return _emptyFeedback('None available yet.');
    }

    final filteredFeedback = _filterFeedback(feedback);
    if (filteredFeedback.isEmpty) {
      return _emptyFeedback('No feedback matches your search and filters.');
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
          final author = item.raterName.isNotEmpty
              ? item.raterName
              : item.raterEmail.isNotEmpty
              ? item.raterEmail
              : 'Account #${item.raterAccountId}';
          return Card(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.experienceType,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      _ratingStars(item.rating),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('By $author'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Experience Feedback'),
        actions: [
          IconButton(
            tooltip: 'Refresh feedback',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<ExperienceFeedback>>(
        future: _feedback,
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
                        code: AppErrorCodes.feedbackLoad,
                        message: 'Unable to load feedback.',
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
          return Column(
            children: [
              _filterControls(),
              Expanded(child: _feedbackList(snapshot.data ?? const [])),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFeedback,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Add feedback'),
      ),
    );
  }
}
