import 'dart:async';

import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/destination.dart';
import '../../services/app_errors.dart';
import 'destination_form.dart';

class Destinations extends StatefulWidget {
  const Destinations({super.key});

  @override
  State<Destinations> createState() => _DestinationsState();
}

class _DestinationsState extends State<Destinations> {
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

  Future<void> _openForm([Destination? destination]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => DestinationForm(destination: destination),
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Destination destination) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete destination?'),
        content: Text('${destination.from} to ${destination.to}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final deleted = await destination.delete();
      if (!mounted) return;
      if (deleted) {
        _showMessage('Destination deleted.');
        _reload();
      } else {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.destinationDelete,
            message: 'Destination was not found or could not be deleted.',
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.destinationDelete,
            message: 'Unable to delete the destination.',
            error: error,
          ),
          isError: true,
        );
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Widget _buildList(List<Destination> destinations) {
    if (destinations.isEmpty) {
      return Center(
        child: Text(
          _searchController.text.trim().isEmpty
              ? 'No destinations have been added.'
              : 'No destinations match your search.',
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: destinations.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final destination = destinations[index];
          return Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.route_outlined)),
              title: Text('${destination.from} to ${destination.to}'),
              subtitle: Text(
                '${destination.kilometers} km · ${destination.code}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'edit') _openForm(destination);
                  if (action == 'delete') _delete(destination);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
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
      appBar: AppBar(title: const Text('Destinations')),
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
                  );
                }
                return _buildList(snapshot.data ?? const []);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'destination-add',
        onPressed: () => _openForm(),
        tooltip: 'Add destination',
        child: const Icon(Icons.add),
      ),
    );
  }
}
