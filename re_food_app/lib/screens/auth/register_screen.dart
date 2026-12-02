import 'package:flutter/material.dart';
import '../../database/database_helper.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  final Widget Function(Map<String, dynamic> user) onLoginSuccess;

  const RegisterScreen({
    super.key,
    required this.onLoginSuccess,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();

  bool isLoading = false;
  bool isPasswordVisible = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    super.dispose();
  }

  void showMsg(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _register() async {
    if ([name.text, email.text, phone.text, password.text]
        .any((v) => v.trim().isEmpty)) {
      showMsg(context, 'Lengkapi semua data terlebih dahulu.');
      return;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim())) {
      showMsg(context, 'Masukkan alamat email yang valid.');
      return;
    }

    if (password.text.length < 8) {
      showMsg(context, 'Kata sandi minimal 8 karakter.');
      return;
    }

    setState(() => isLoading = true);

    try {
      await DatabaseHelper.instance.registerUser(
        name: name.text,
        email: email.text,
        phone: phone.text,
        password: password.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registrasi berhasil. Silakan masuk.'),
        ),
      );

      // Kembali ke halaman login dengan callback yang sama.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            onLoginSuccess: widget.onLoginSuccess,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      final error = e.toString().toLowerCase();

      if (error.contains('unique') || error.contains('constraint')) {
        showMsg(context, 'Email sudah terdaftar. Gunakan email lain.');
      } else {
        showMsg(context, 'Registrasi gagal: $e');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        title: 'Buat akun Re-Food',
        subtitle: 'Mulai berbagi makanan dan mengurangi limbah pangan.',
        fields: [
          const FieldLabel('Nama lengkap'),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              hintText: 'Nama kamu',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Email'),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              hintText: 'nama@email.com',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Nomor telepon'),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              hintText: '+62',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Kata sandi'),
          TextField(
            controller: password,
            obscureText: !isPasswordVisible,
            decoration: InputDecoration(
              hintText: 'Minimal 8 karakter',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    isPasswordVisible = !isPasswordVisible;
                  });
                },
                icon: Icon(
                  isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                ),
                tooltip: isPasswordVisible
                    ? 'Sembunyikan kata sandi'
                    : 'Lihat kata sandi',
              ),
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: isLoading ? 'Menyimpan...' : 'Buat akun',
            enabled: !isLoading,
            onPressed: () {
              if (!isLoading) {
                _register();
              }
            },
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => LoginScreen(
                    onLoginSuccess: widget.onLoginSuccess,
                  ),
                ),
              ),
              child: const Text(
                'Sudah memiliki akun? Masuk',
                style: TextStyle(color: darkGreen),
              ),
            ),
          ),
        ],
      );
}
