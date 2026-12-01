import 'package:flutter/material.dart';

// Warna utama Re-Food.
const Color green = Color(0xFF20B879);
const Color darkGreen = Color(0xFF087A50);
const Color paleGreen = Color(0xFFEAF8F0);
const Color ink = Color(0xFF17352A);
const Color muted = Color(0xFF7C8B83);
const Color canvas = Color(0xFFF8FAF8);

// Tombol utama aplikasi.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool enabled;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.grey.shade400,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          onPressed: enabled ? onPressed : null,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
}

// Kerangka halaman login dan register.
class AuthScaffold extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> fields;

  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.fields,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/images/refood_logo.png',
                      width: 48,
                      height: 48,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.favorite, color: green, size: 42),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Re-Food',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 35),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(subtitle, style: const TextStyle(color: muted)),
                const SizedBox(height: 32),
                ...fields,
              ],
            ),
          ),
        ),
      );
}

// Label untuk kolom input.
class FieldLabel extends StatelessWidget {
  final String text;

  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
      );
}

// Menampilkan pesan singkat.
void showMsg(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg)),
  );
}

// Navigasi antarhalaman.
void go(BuildContext context, Widget page) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => page),
  );
}
