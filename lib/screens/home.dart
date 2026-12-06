import 'dart:async';

import 'package:flutter/material.dart';

import '../auth_page.dart';
import '../database/account.dart';
import '../database/destination.dart';
import '../services/app_errors.dart';
import 'drivers.dart';
import 'feedback_experience.dart';

class HomeScreen extends StatelessWidget {
  final Account account;
  final ValueChanged<int> onSelectTab;

  const HomeScreen({
    super.key,
    required this.account,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final name = '${account.firstName} ${account.lastName}'.trim();

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          Text(
            'Welcome!',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          if (name.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              name,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ],
          const SizedBox(height: 28),
          Text(
            'Explore',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _ExploreCard(
            icon: Icons.directions_car_outlined,
            title: 'Available Units',
            subtitle: 'Browse units available to rent',
            onTap: () => onSelectTab(1),
          ),
          _ExploreCard(
            icon: Icons.description_outlined,
            title: 'Requested Rents',
            subtitle: 'View your rental requests',
            onTap: () => onSelectTab(2),
          ),
          _ExploreCard(
            icon: Icons.person_outline,
            title: 'See Drivers List',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) => DriverListScreen(currentAccount: account),
              ),
            ),
          ),
          _ExploreCard(
            icon: Icons.near_me_outlined,
            title: 'See Destination List',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) => const _DestinationListScreen(),
              ),
            ),
          ),
          _ExploreCard(
            icon: Icons.feedback,
            title: 'Feedback',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    FeedbackExperienceScreen(currentAccount: account),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _ExploreCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.surfaceContainerHighest,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        minVerticalPadding: subtitle == null ? 10 : 12,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        leading: Icon(icon, size: 28, color: colorScheme.onSurface),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: subtitle == null ? null : Text(subtitle!),
        onTap: onTap,
      ),
    );
  }
}

class _DestinationListScreen extends StatefulWidget {
  const _DestinationListScreen();

  @override
  State<_DestinationListScreen> createState() => _DestinationListScreenState();
}

class _DestinationListScreenState extends State<_DestinationListScreen> {
  final _searchController = TextEditingController();
  late Future<List<Destination>> _destinations;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _destinations = Destination.fetchAll();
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
        _destinations = Destination.fetchAll(query: query);
      });
    });
  }

  void _reload() {
    _searchDebounce?.cancel();
    setState(() {
      _destinations = Destination.fetchAll(query: _searchController.text);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Destinations'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Refresh destinations',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: AuthFormCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthFieldLabel(label: 'Search destinations'),
                  TextField(
                    key: const ValueKey('destination-search'),
                    controller: _searchController,
                    onChanged: _search,
                    decoration: authInputDecoration(
                      context,
                      hintText: 'Search from, to, code or distance',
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
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Destination>>(
              future: _destinations,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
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
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final destinations = snapshot.data ?? const <Destination>[];
                if (destinations.isEmpty) {
                  return Center(
                    child: Text(
                      _searchController.text.trim().isEmpty
                          ? 'No destinations are listed yet.'
                          : 'No destinations match your search.',
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: destinations.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final destination = destinations[index];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.near_me_outlined),
                          ),
                          title: Text(
                            '${destination.from} to ${destination.to}',
                          ),
                          subtitle: Text('${destination.kilometers} km'),
                        ),
                      );
                    },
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
