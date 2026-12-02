import 'package:flutter/material.dart';

const green = Color(0xFF476B5F);
const darkGreen = Color(0xFF304E43);
const paleGreen = Color(0xFFE8ECE5);
const ink = Color(0xFF263C33);
const muted = Color(0xFF626E65);
const canvas = Color(0xFFF9F6EF);

class AppPreferences {
  static final textScale = ValueNotifier<double>(1);
  static final rememberLogin = ValueNotifier<bool>(true);
}

ThemeData buildAppTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        secondary: darkGreen,
        surface: canvas,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        centerTitle: false,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: canvas,
        selectedItemColor: green,
        unselectedItemColor: muted,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: canvas,
        indicatorColor: paleGreen,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: paleGreen),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: green, width: 1.5),
        ),
      ),
    );
