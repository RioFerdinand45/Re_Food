import 'package:flutter/material.dart';
import '../../database/database_helper.dart';
import 'auth_widgets.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final Widget Function(Map<String, dynamic> user)? onLoginSuccess;

  const LoginScreen({
    super.key,
    this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();

  bool isLoading = false;
  bool isPasswordVisible = false;

  String? loginError;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      setState(() {
        loginError = 'Email dan kata sandi wajib diisi.';
      });
      return;
    }

    setState(() {
      isLoading = true;
      loginError = null;
    });

    try {
      final user = await DatabaseHelper.instance.loginUser(
        email: email.text.trim(),
        password: password.text,
      );

      if (!mounted) return;

      if (user == null) {
        setState(() {
          loginError = 'Email atau kata sandi tidak sesuai.';
        });
        return;
      }

      final userId = (user['id'] as num).toInt();
      final settings = await DatabaseHelper.instance.getUserSettings(userId);
      final rememberLogin = settings['remember_login'] == 1;
      final textScale = (settings['text_scale'] as num?)?.toDouble() ?? 1.0;
      if (rememberLogin) {
        await DatabaseHelper.instance.saveSession(userId);
      } else {
        await DatabaseHelper.instance.clearSession();
      }
      if (!mounted) return;

      AppPreferences.rememberLogin.value = rememberLogin;
      AppPreferences.textScale.value = textScale;

      if (widget.onLoginSuccess != null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => widget.onLoginSuccess!(user)),
          (route) => false,
        );
      } else {
        showMsg(context, 'Navigasi login belum dikonfigurasi.');
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loginError = 'Terjadi kesalahan saat login.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        title: 'Selamat datang kembali',
        subtitle: 'Masuk untuk melanjutkan kebaikan hari ini.',
        fields: [
          const FieldLabel('Email'),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) {
              if (loginError != null) {
                setState(() => loginError = null);
              }
            },
            decoration: const InputDecoration(
              hintText: 'nama@email.com',
              prefixIcon: Icon(Icons.mail_outline),
            ),
          ),

          const SizedBox(height: 18),

          const FieldLabel('Kata sandi'),
          TextField(
            controller: password,
            obscureText: !isPasswordVisible,
            onChanged: (_) {
              if (loginError != null) {
                setState(() => loginError = null);
              }
            },
            decoration: InputDecoration(
              hintText: 'Masukkan kata sandi',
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

          // Pesan kesalahan ditampilkan tepat di bawah password.
          if (loginError != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.red,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      loginError!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          PrimaryButton(
            label: isLoading ? 'Memproses...' : 'Masuk',
            enabled: !isLoading,
            onPressed: () {
              if (!isLoading) {
                _login();
              }
            },
          ),

          const SizedBox(height: 14),

          Center(
            child: TextButton(
              onPressed: () {
                if (widget.onLoginSuccess != null) {
                  go(
                    context,
                    RegisterScreen(
                      onLoginSuccess: widget.onLoginSuccess!,
                    ),
                  );
                } else {
                  showMsg(
                    context,
                    'Navigasi registrasi belum dikonfigurasi.',
                  );
                }
              },
              child: const Text(
                'Belum punya akun? Daftar',
                style: TextStyle(color: darkGreen),
              ),
            ),
          ),
        ],
      );
}
