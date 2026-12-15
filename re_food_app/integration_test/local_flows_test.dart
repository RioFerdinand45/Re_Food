import 'dart:convert';
import 'dart:io';
import 'dart:ui' show instantiateImageCodec;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:re_food/database/database_helper.dart';
import 'package:re_food/main.dart';
import 'package:re_food/screens/profile/profile_pages.dart';
import 'package:sqflite/sqflite.dart';

const _persistenceCheck = bool.fromEnvironment('PERSISTENCE_CHECK');
const _markerKey = 'tests.local_flows.persistence.v1';
final _db = DatabaseHelper.instance;

Future<Map<String, Object?>> _food(int id) async {
  final database = await _db.database;
  return (await database.query('foods', where: 'id = ?', whereArgs: [id]))
      .single;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 250,
        scrollable: find.byType(Scrollable).last, maxScrolls: 40);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _smoke(WidgetTester tester, Map<String, dynamic> user) async {
  await tester.pumpWidget(ReFoodApp(initialUser: user));
  await tester.pumpAndSettle();
  expect(find.text('Halo, ${user['name']}!'), findsOneWidget);
  await _tap(tester, find.widgetWithText(CategoryTile, 'Roti'));
  expect(
      tester.widget<ExploreScreen>(find.byType(ExploreScreen)).initialCategory,
      'Roti');
  expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Roti'))
          .selected,
      isTrue);
  await tester.pageBack();
  await tester.pumpAndSettle();
  await _tap(tester, find.byIcon(Icons.person_outline));
  expect(find.byType(ProfileHub), findsOneWidget);
  expect(find.text(user['name'] as String), findsOneWidget);
  for (final route in <(String, Type)>[
    ('Riwayat pesanan', OrderHistoryPage),
    ('Riwayat donasi', DonationHistoryPage),
    ('Alamat tersimpan', AddressesPage),
    ('Pengaturan', SettingsPage),
    ('Bantuan', HelpPage),
  ]) {
    await _tap(tester, find.text(route.$1));
    expect(find.byType(route.$2), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
  }
}

Future<void> _verifyMarker(Map<String, dynamic> marker) async {
  final userId = marker['user_id'] as int;
  final user = (await _db.getUser(userId))!;
  expect(user['email'], marker['email']);
  expect(user['name'], marker['name']);
  expect(user['phone'], '+628123456789');
  expect(user.containsKey('password_hash'), isFalse);
  final addresses = await _db.getAddresses(userId);
  expect(addresses, hasLength(1));
  expect(addresses.single, containsPair('label', 'Integration home'));
  expect(addresses.single, containsPair('address', marker['address']));
  expect(addresses.single, containsPair('is_default', 1));
  final settings = await _db.getUserSettings(userId);
  expect(settings, containsPair('remember_login', 0));
  expect(settings, containsPair('text_scale', 1.15));
  final donations = await _db.getDonations(userId);
  expect(donations, hasLength(2));
  expect(donations.singleWhere((row) => row['id'] == marker['donation_id']),
      containsPair('status', 'approved'));
  expect(
      donations
          .singleWhere((row) => row['id'] == marker['cancelled_donation_id']),
      allOf(containsPair('status', 'cancelled'), containsPair('quantity', 4)));
  final food = await _food(marker['food_id'] as int);
  expect(food, containsPair('stock', 3));
  expect(food, containsPair('status', 'available'));
  expect(food, containsPair('name', marker['renamed_food']));
  expect(food, containsPair('image', marker['image']));
  final history = await _db.getTransactions(userId);
  expect(history, hasLength(2));
  final cancelled =
      history.singleWhere((row) => row['id'] == marker['cancelled_order_id']);
  expect(cancelled, containsPair('status', 'cancelled'));
  expect(cancelled, containsPair('quantity', 5));
  expect(cancelled, containsPair('total_price', 12500.0));
  expect(cancelled, containsPair('food_name', marker['food_name']));
  expect(cancelled, containsPair('food_name_snapshot', marker['food_name']));
  expect(cancelled, containsPair('food_image_snapshot', marker['image']));
  expect(
      cancelled, containsPair('food_seller_snapshot', 'Integration kitchen'));
  expect(cancelled, containsPair('food_location_snapshot', marker['address']));
  final completed =
      history.singleWhere((row) => row['id'] == marker['completed_order_id']);
  expect(completed, containsPair('status', 'completed'));
  expect(completed, containsPair('quantity', 2));
  expect(completed, containsPair('total_price', 5000.0));
  expect(completed, containsPair('review_rating', 5));
  expect(cancelled, containsPair('cancellation_status', 'approved'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      _persistenceCheck
          ? 'Android persisted local flows survive process restart'
          : 'Android sqflite local flows and profile routes', (tester) async {
    expect(Platform.isAndroid, isTrue,
        reason:
            'Run on Android with native sqflite; desktop FFI belongs in test/.');
    expect(DatabaseHelper.databasePathOverride, isNull,
        reason: 'Integration must exercise existing device database.');
    final database = await _db.database;
    expect(await _db.checkDatabase(), isTrue);
    final originalSession = await database.query('app_settings',
        where: 'key = ?', whereArgs: ['session_user_id']);
    final originalScale = AppPreferences.textScale.value;
    final originalRemember = AppPreferences.rememberLogin.value;
    addTearDown(() async {
      // Restore the exact operator row, including absence or a null value.
      final current = await _db.database;
      await current.transaction((txn) async {
        await txn.delete('app_settings',
            where: 'key = ?', whereArgs: ['session_user_id']);
        for (final row in originalSession) {
          await txn.insert('app_settings', row);
        }
      });
      expect(
          await current.query('app_settings',
              where: 'key = ?', whereArgs: ['session_user_id']),
          originalSession);
      AppPreferences.textScale.value = originalScale;
      AppPreferences.rememberLogin.value = originalRemember;
      await _db.closeDatabase();
    });

    if (_persistenceCheck) {
      final rows = await database
          .query('app_settings', where: 'key = ?', whereArgs: [_markerKey]);
      expect(rows, hasLength(1),
          reason: 'Run create mode before PERSISTENCE_CHECK.');
      final marker =
          jsonDecode(rows.single['value'] as String) as Map<String, dynamic>;
      await _verifyMarker(marker);
      final bytes = base64Decode(marker['image'] as String);
      final codec = await tester.runAsync(() => instantiateImageCodec(bytes));
      final frame = await codec!.getNextFrame();
      expect(frame.image.width, greaterThan(0));
      frame.image.dispose();
      codec.dispose();
      await _smoke(tester, (await _db.getUser(marker['user_id'] as int))!);
      return;
    }

    final nonce = DateTime.now().microsecondsSinceEpoch.toString();
    final email = 'local.flows.$nonce@example.test';
    const password = 'Local-Flows-123!';
    final userId = await _db.registerUser(
        name: 'Integration $nonce',
        email: email,
        phone: '08123456789',
        password: password);
    final loggedIn =
        await _db.loginUser(email: email.toUpperCase(), password: password);
    expect(loggedIn!['id'], userId);
    expect(loggedIn.containsKey('password_hash'), isFalse);
    expect(
        await _db.loginUser(email: email, password: 'wrong-password'), isNull);
    final user = await _db.updateProfile(
        userId: userId,
        name: 'Local $nonce',
        email: email,
        phone: '+628123456789');

    final address = 'Integration street $nonce';
    final homeId = await _db.saveAddress(
        userId: userId, label: 'Integration home', address: address);
    final officeId = await _db.saveAddress(
        userId: userId,
        label: 'Integration office',
        address: 'Office $nonce',
        isDefault: true);
    expect((await _db.getAddresses(userId)).first['id'], officeId);
    await _db.saveAddress(
        userId: userId,
        id: officeId,
        label: 'Integration office edited',
        address: 'Updated office $nonce',
        isDefault: true);
    expect((await _db.getAddresses(userId)).first['address'],
        'Updated office $nonce');
    await _db.setDefaultAddress(userId: userId, id: homeId);
    await _db.deleteAddress(userId: userId, id: homeId);
    expect((await _db.getAddresses(userId)).single['is_default'], 1);
    await _db.saveAddress(
        userId: userId,
        id: officeId,
        label: 'Integration home',
        address: address,
        isDefault: true);

    await _db.updateUserSettings(
        userId: userId, rememberLogin: true, textScale: 1.15);
    await _db.saveSession(userId);
    expect((await _db.getSessionUser())!['id'], userId);
    await _db.updateUserSettings(
        userId: userId, rememberLogin: false, textScale: 1.15);
    expect(await _db.getSessionUser(), isNull);

    final asset = await rootBundle.load('assets/images/bread.png');
    final image = base64Encode(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes));
    final expiry = DateTime.now()
        .add(const Duration(days: 30))
        .toIso8601String()
        .substring(0, 10);
    final foodName = 'Integration bread $nonce';
    final foodData = <String, dynamic>{
      'name': foodName,
      'category': 'Roti',
      'description': 'Fresh bread $nonce',
      'price': 2500.0,
      'image': image,
      'seller': 'Integration kitchen',
      'location': address,
      'expiry_date': expiry,
    };
    final donationId = await _db.createDonation(
        userId: userId, foodData: foodData, quantity: 5);
    final pending = (await _db.getDonations(userId)).single;
    final foodId = pending['food_id'] as int;
    expect(pending['status'], 'pending');
    expect((await _db.getFoods()).where((row) => row['id'] == foodId), isEmpty);
    await _db.updateDonationStatus(donationId: donationId, status: 'approved');
    expect(
        (await _db.getFoods())
            .singleWhere((row) => row['id'] == foodId)['stock'],
        5);
    await expectLater(
        _db.cancelDonation(donationId: donationId, userId: userId),
        throwsStateError);

    final cancelledDonationId = await _db.createDonation(
        userId: userId,
        foodData: {...foodData, 'name': 'Pending $nonce'},
        quantity: 2);
    await _db.updatePendingDonation(
        donationId: cancelledDonationId,
        userId: userId,
        foodData: {...foodData, 'name': 'Edited pending $nonce'},
        quantity: 4);
    await _db.cancelDonation(donationId: cancelledDonationId, userId: userId);
    final cancelledDonation = (await _db.getDonations(userId))
        .singleWhere((row) => row['id'] == cancelledDonationId);
    expect((await _food(cancelledDonation['food_id'] as int))['status'],
        'unavailable');

    final cancelledOrderId = await _db.createTransaction(
        userId: userId, foodId: foodId, quantity: 5);
    expect(await _food(foodId),
        allOf(containsPair('stock', 0), containsPair('status', 'sold_out')));
    final renamedFood = 'Renamed bread $nonce';
    await _db.updateFood(foodId, {
      'name': renamedFood,
      'seller': 'Changed seller',
      'location': 'Changed location',
      'image': 'assets/images/meal.png'
    });
    final adminId = (await database.query('users', where: "role = 'admin'"))
        .single['id'] as int;
    await _db.requestOrderCancellation(
        orderId: cancelledOrderId,
        userId: userId,
        reason: 'Saya tidak bisa mengambil pesanan.');
    expect(await _food(foodId),
        allOf(containsPair('stock', 0), containsPair('status', 'sold_out')));
    final request = (await _db.getTransactions(userId)).single;
    Future<void> approve() => _db.decideOrderCancellation(
        orderId: cancelledOrderId,
        requestId: request['cancellation_id'] as int,
        adminId: adminId,
        approve: true);
    await approve();
    await approve();
    expect(await _food(foodId),
        allOf(containsPair('stock', 5), containsPair('status', 'available')));
    await expectLater(
        _db.completeOrder(orderId: cancelledOrderId, adminId: adminId),
        throwsStateError);
    await _db.updateFood(foodId, {'image': image});
    await _db.addToCart(userId: userId, foodId: foodId, quantity: 2);
    final completedOrderId = await _db.checkoutCart(userId);
    expect(await _db.getCart(userId), isEmpty);
    await _db.completeOrder(orderId: completedOrderId, adminId: adminId);
    await _db.saveFoodReview(
        transactionId: completedOrderId,
        userId: userId,
        rating: 5,
        comment: 'Roti masih segar.');
    await expectLater(
        _db.requestOrderCancellation(
            orderId: completedOrderId,
            userId: userId,
            reason: 'Saya tidak bisa mengambil pesanan.'),
        throwsStateError);

    final marker = <String, dynamic>{
      'user_id': userId,
      'email': email,
      'name': user['name'],
      'address': address,
      'food_id': foodId,
      'food_name': foodName,
      'renamed_food': renamedFood,
      'donation_id': donationId,
      'cancelled_donation_id': cancelledDonationId,
      'cancelled_order_id': cancelledOrderId,
      'completed_order_id': completedOrderId,
      'image': image,
      'created_at': DateTime.now().toIso8601String(),
    };
    await database.insert(
        'app_settings', {'key': _markerKey, 'value': jsonEncode(marker)},
        conflictAlgorithm: ConflictAlgorithm.replace);
    await _db.closeDatabase();
    await _verifyMarker(marker);
    await _smoke(tester, (await _db.getUser(userId))!);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
