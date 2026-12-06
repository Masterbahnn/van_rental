import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            color: colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.airport_shuttle_rounded,
                    size: 52,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Van Rental Transportation System',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'A van transport rental system is a web-based system with' 
                    'dedicated application for mobile designed to streamline the' 
                    'process of renting rented vans. It provides a centralized platform '
                    'where customers can browse available units, check rental rates, '
                    'make reservations, and manage bookings with ease. The best use '
                    'case in this system is for rental business, tourist companies, '
                    'and transport groups that bring passengers and handle destinations. '
                    'The features include posted unit rents with descriptions and rates, '
                    'manages occupied, available and unavailable units, process transactions '
                    'and handle proper documents (soon to be implemented) to authorize transactions to avoid legal '
                    'issues arises.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _AboutSection(
            icon: Icons.person_outline,
            title: 'For renters',
            description:
                'Browse available units and destinations, submit rental '
                'requests, and share feedback about your experience.',
          ),
          const _AboutSection(
            icon: Icons.local_shipping_outlined,
            title: 'For drivers',
            description:
                'View assigned rentals and update their status when a unit '
                'is occupied, returned, or needs attention.',
          ),
          const _AboutSection(
            icon: Icons.admin_panel_settings_outlined,
            title: 'For managers and administrators',
            description:
                'Review rental requests and manage units, destinations, '
                'accounts, and feedback.',
          ),
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _AboutSection({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.surfaceContainerHighest,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: colorScheme.onSurface),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(description),
        ),
      ),
    );
  }
}
