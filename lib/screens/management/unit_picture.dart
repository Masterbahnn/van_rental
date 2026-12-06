import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class UnitPicture extends StatelessWidget {
  final String pictureRef;
  final double width;
  final double height;

  const UnitPicture({
    super.key,
    required this.pictureRef,
    this.width = 112,
    this.height = 88,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.directions_car_outlined, size: 36),
    );
    if (pictureRef.isEmpty) return fallback;
    if (pictureRef.startsWith('http://') || pictureRef.startsWith('https://')) {
      return Image.network(
        pictureRef,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    if (kIsWeb) return fallback;
    return Image.file(
      File(pictureRef),
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
