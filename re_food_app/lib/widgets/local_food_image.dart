import 'dart:convert';
import 'package:flutter/material.dart';

class LocalFoodImage extends StatelessWidget {
  final String source;
  const LocalFoodImage(this.source, {super.key});

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        const Center(child: Icon(Icons.image_not_supported_outlined, size: 40));
    try {
      final encoded = source.startsWith('base64:')
          ? source.substring(7)
          : source.startsWith('data:image/') && source.contains(',')
              ? source.split(',').last
              : !source.startsWith('assets/')
                  ? source
                  : null;
      return encoded != null
          ? Image.memory(base64Decode(encoded),
              width: double.infinity, fit: BoxFit.cover, errorBuilder: fallback)
          : Image.asset(source,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: fallback);
    } catch (_) {
      return const Center(
          child: Icon(Icons.image_not_supported_outlined, size: 40));
    }
  }
}
