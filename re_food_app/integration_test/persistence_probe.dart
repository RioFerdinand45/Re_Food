import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_food/database/database_helper.dart';
import 'package:re_food/main.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseHelper.instance;
  final database = await db.database;
  const key = 'tests.process_restart.v1';
  final markers =
      await database.query('app_settings', where: 'key = ?', whereArgs: [key]);
  if (markers.isEmpty) {
    final nonce = DateTime.now().microsecondsSinceEpoch;
    final userId = await db.registerUser(
        name: 'Restart test',
        email: 'restart.$nonce@example.test',
        phone: '08123456789',
        password: 'RestartTest123');
    await db.saveAddress(
        userId: userId,
        label: 'Rumah uji',
        address: 'Alamat uji tersimpan',
        isDefault: true);
    await db.updateUserSettings(
        userId: userId, rememberLogin: false, textScale: 1.15);
    final image = await rootBundle.load('assets/images/bread.png');
    final imageData =
        'base64:${base64Encode(image.buffer.asUint8List(image.offsetInBytes, image.lengthInBytes))}';
    final donationId =
        await db.createDonation(userId: userId, quantity: 3, foodData: {
      'name': 'Roti uji restart',
      'category': 'Roti',
      'description': 'Uji persistensi',
      'price': 0.0,
      'image': imageData,
      'seller': 'Restart test',
      'location': 'Alamat uji tersimpan',
      'expiry_date':
          DateTime.now().add(const Duration(days: 7)).toIso8601String(),
    });
    await db.updateDonationStatus(donationId: donationId, status: 'approved');
    final foodId = (await db.getDonations(userId)).single['food_id'] as int;
    final transactionId =
        await db.createTransaction(userId: userId, foodId: foodId, quantity: 1);
    await database.insert('app_settings', {
      'key': key,
      'value': jsonEncode({
        'user': userId,
        'donation': donationId,
        'transaction': transactionId,
        'image': imageData
      })
    });
    debugPrint('PERSISTENCE_CREATED user=$userId');
  } else {
    final marker =
        jsonDecode(markers.single['value'] as String) as Map<String, dynamic>;
    final userId = marker['user'] as int;
    final user = await db.getUser(userId);
    final addresses = await db.getAddresses(userId);
    final orders = await db.getTransactions(userId);
    final donations = await db.getDonations(userId);
    final settings = await db.getUserSettings(userId);
    final passed = user?['name'] == 'Restart test' &&
        addresses.single['address'] == 'Alamat uji tersimpan' &&
        orders.single['id'] == marker['transaction'] &&
        donations.single['status'] == 'approved' &&
        donations.single['food_image'] == marker['image'] &&
        settings['text_scale'] == 1.15;
    debugPrint(
        passed ? 'PERSISTENCE_RESTART_PASS' : 'PERSISTENCE_RESTART_FAIL');
    if (!passed) throw StateError('Data berbeda setelah restart');
  }
  runApp(const ReFoodApp());
}
