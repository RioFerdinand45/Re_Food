import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:re_food/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final helper = DatabaseHelper.instance;
  late Directory directory;
  late int userId;
  late int otherId;
  late int adminId;

  String day(int offset) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + offset)
        .toIso8601String()
        .substring(0, 10);
  }

  Map<String, dynamic> food({String? expiry, int stock = 4}) => {
        'name': 'Rice',
        'description': 'Fresh rice',
        'category': 'Meal',
        'price': 12.5,
        'image': 'rice.png',
        'seller': 'Kitchen',
        'location': 'Jakarta',
        'expiry_date': expiry ?? day(1),
        'stock': stock,
        'status': 'available',
      };

  Future<Map<String, dynamic>> foodRow(int id) async {
    final db = await helper.database;
    return (await db.query('foods', where: 'id = ?', whereArgs: [id])).single;
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await helper.closeDatabase();
    directory = await Directory.systemTemp.createTemp('refood_database_test_');
    DatabaseHelper.databasePathOverride = p.join(directory.path, 'test.db');
    final db = await helper.database;
    adminId =
        (await db.query('users', where: "role = 'admin'")).single['id'] as int;
    userId = await db.insert('users', {
      'name': 'Alice',
      'email': 'alice@example.com',
      'phone': '111',
      'password_hash': 'test-only',
      'created_at': '2026-01-01',
    });
    otherId = await db.insert('users', {
      'name': 'Bob',
      'email': 'bob@example.com',
      'phone': '222',
      'password_hash': 'test-only',
      'created_at': '2026-01-01',
    });
  });

  tearDown(() async {
    await helper.closeDatabase();
    DatabaseHelper.databasePathOverride = null;
    await directory.delete(recursive: true);
  });

  test('fresh v5, concurrent opens, safe profile and existing auth APIs',
      () async {
    await helper.closeDatabase();
    final handles = await Future.wait([helper.database, helper.database]);
    expect(identical(handles[0], handles[1]), isTrue);
    expect(await handles.first.getVersion(), 5);
    expect(await helper.checkDatabase(), isTrue);
    expect(await helper.getUser(-1), isNull);
    expect(
        (await helper.getUser(userId))!.containsKey('password_hash'), isFalse);
    final profile = await helper.updateProfile(
        userId: userId,
        name: ' Alice Updated ',
        email: ' NEW@EXAMPLE.COM ',
        phone: ' 333 ');
    expect(profile, containsPair('email', 'new@example.com'));
    expect(profile, containsPair('name', 'Alice Updated'));
    expect(profile, containsPair('phone', '333'));
    expect(profile.containsKey('password_hash'), isFalse);
    await expectLater(
        helper.updateProfile(
            userId: userId, name: 'Alice', email: 'BOB@example.com', phone: ''),
        throwsStateError);
    await expectLater(
        helper.updateProfile(
            userId: -1, name: 'Nobody', email: 'nobody@example.com', phone: ''),
        throwsStateError);
    final registered = await helper.registerUser(
        name: ' Test ',
        email: ' TEST@EXAMPLE.COM ',
        phone: '',
        password: 'secret');
    expect(
        (await helper.loginUser(
            email: 'test@example.com', password: 'secret'))!['id'],
        registered);
    expect(await helper.loginUser(email: 'test@example.com', password: 'wrong'),
        isNull);
  });

  test('settings and session persist, remember opt-out clears session',
      () async {
    expect(await helper.getUserSettings(userId),
        containsPair('remember_login', 1));
    expect(
        await helper.getUserSettings(userId), containsPair('text_scale', 1.0));
    await helper.updateUserSettings(
        userId: userId, rememberLogin: true, textScale: 1.3);
    await helper.saveSession(userId);
    await helper.closeDatabase();
    expect((await helper.getSessionUser())!['id'], userId);
    expect(
        (await helper.getSessionUser())!.containsKey('password_hash'), isFalse);
    expect(
        await helper.getUserSettings(userId), containsPair('text_scale', 1.3));
    expect(
        await helper.getUserSettings(otherId), containsPair('text_scale', 1.0));
    await helper.updateUserSettings(
        userId: userId, rememberLogin: false, textScale: 1.1);
    expect(await helper.getSessionUser(), isNull);
    await helper.saveSession(userId);
    expect(await helper.getSessionUser(), isNull);
    await helper.saveSession(otherId);
    expect((await helper.getSessionUser())!['id'], otherId);
    await helper.clearSession();
    expect(await helper.getSessionUser(), isNull);
    await expectLater(helper.saveSession(-1), throwsStateError);
    for (final scale in [0.0, -1.0, double.nan, double.infinity]) {
      await expectLater(
          helper.updateUserSettings(
              userId: userId, rememberLogin: true, textScale: scale),
          throwsArgumentError);
    }
  });

  test('separate database paths isolate sessions and profiles', () async {
    final original = DatabaseHelper.databasePathOverride;
    await helper.saveSession(userId);
    await helper.closeDatabase();
    DatabaseHelper.databasePathOverride = p.join(directory.path, 'isolated.db');
    expect(await helper.getSessionUser(), isNull);
    expect(await helper.getUser(userId), isNull);
    expect(await helper.getAddresses(userId), isEmpty);
    await helper.closeDatabase();
    DatabaseHelper.databasePathOverride = original;
    expect((await helper.getSessionUser())!['id'], userId);
  });

  test('address defaults stay unique, owner scoped and persistent', () async {
    final first =
        await helper.saveAddress(userId: userId, label: 'Home', address: 'One');
    final second = await helper.saveAddress(
        userId: userId, label: 'Work', address: 'Two', isDefault: true);
    final other = await helper.saveAddress(
        userId: otherId, label: 'Other', address: 'Three');
    expect((await helper.getAddresses(userId)).first['id'], second);
    await helper.setDefaultAddress(userId: userId, id: first);
    await helper.saveAddress(
        userId: userId,
        id: first,
        label: 'Updated',
        address: 'Four',
        isDefault: true);
    await expectLater(
        helper.setDefaultAddress(userId: userId, id: other), throwsStateError);
    await expectLater(
        helper.saveAddress(
            userId: userId,
            id: other,
            label: 'Stolen',
            address: 'X',
            isDefault: true),
        throwsStateError);
    await expectLater(
        helper.deleteAddress(userId: userId, id: other), throwsStateError);
    expect((await helper.getAddresses(userId)).first['id'], first);
    await helper.deleteAddress(userId: userId, id: first);
    await helper.closeDatabase();
    final rows = await helper.getAddresses(userId);
    expect(rows.single['id'], second);
    expect(rows.single['is_default'], 1);
    expect((await helper.getAddresses(otherId)).single['is_default'], 1);
    final db = await helper.database;
    await expectLater(
        db.insert('addresses', {
          'user_id': userId,
          'label': 'Bad',
          'address': 'X',
          'is_default': 1
        }),
        throwsA(isA<DatabaseException>()));
    await helper.deleteAddress(userId: userId, id: second);
    expect(await helper.getAddresses(userId), isEmpty);
  });

  test('transactions snapshot details, totals and archive history', () async {
    final id = await helper.insertFood(food(stock: 2));
    final transactionId =
        await helper.createTransaction(userId: userId, foodId: id, quantity: 2);
    expect(await foodRow(id), containsPair('stock', 0));
    expect(await foodRow(id), containsPair('status', 'sold_out'));
    await helper.updateFood(id, {
      'name': 'Changed',
      'image': 'new.png',
      'seller': 'New seller',
      'location': 'New location',
      'price': 99
    });
    await helper.deleteFood(id);
    expect(await foodRow(id), containsPair('status', 'archived'));
    await helper.closeDatabase();
    final transaction = (await helper.getTransactions(userId)).single;
    expect(transaction['id'], transactionId);
    expect(transaction['food_name'], 'Rice');
    expect(transaction['food_image'], 'rice.png');
    expect(transaction['food_seller'], 'Kitchen');
    expect(transaction['food_location'], 'Jakarta');
    expect(transaction['total_price'], 25.0);
    expect((await helper.getAdminTransactions()).single['food_name'], 'Rice');
    expect(await helper.getTransactions(otherId), isEmpty);
    await helper.requestOrderCancellation(
        orderId: transactionId, userId: userId, reason: 'Lokasi terlalu jauh.');
    final request = (await helper.getTransactions(userId)).single;
    await helper.decideOrderCancellation(
        orderId: transactionId,
        requestId: request['cancellation_id'] as int,
        adminId: adminId,
        approve: true);
    expect(await foodRow(id), containsPair('stock', 2));
    expect(await foodRow(id), containsPair('status', 'archived'));
    expect((await helper.getFoods()).any((row) => row['id'] == id), isFalse);
    final unused = await helper.insertFood(food());
    expect(await helper.deleteFood(unused), 1);
    expect((await helper.getAllFoods()).any((row) => row['id'] == unused),
        isFalse);
  });

  test('null optional snapshot fields cannot inherit later edits', () async {
    final data = food()
      ..remove('image')
      ..remove('seller')
      ..remove('location');
    final id = await helper.insertFood(data);
    await helper.createTransaction(userId: userId, foodId: id, quantity: 1);
    await helper
        .updateFood(id, {'image': 'new', 'seller': 'new', 'location': 'new'});
    final row = (await helper.getTransactions(userId)).single;
    expect(row['food_image'], '');
    expect(row['food_seller'], '');
    expect(row['food_location'], '');
  });

  test('group cancellation keeps stock reserved until approved, once',
      () async {
    final rice = await helper.insertFood(food(stock: 3));
    final bread = await helper.insertFood({...food(stock: 4), 'name': 'Bread'});
    await helper.addToCart(userId: userId, foodId: rice, quantity: 3);
    await helper.addToCart(userId: userId, foodId: bread, quantity: 2);
    final order = await helper.checkoutCart(userId);
    expect(await helper.getAdminStatistics(), containsPair('transactions', 1));

    Future<void> request(int owner, String reason) =>
        helper.requestOrderCancellation(
            orderId: order, userId: owner, reason: reason);
    Future<int> latestRequest() async =>
        (await helper.getTransactions(userId)).first['cancellation_id'] as int;

    await expectLater(
        request(otherId, 'Alamat pengambilan terlalu jauh.'), throwsStateError);
    await expectLater(request(userId, '  -  '), throwsStateError);
    await request(userId, '  Alamat pengambilan terlalu jauh.  ');
    final firstRequest = await latestRequest();
    final rows = await helper.getTransactions(userId);
    expect(rows.map((row) => row['checkout_id'] ?? row['id']),
        everyElement(order));
    expect(rows.map((row) => row['status']), everyElement('pending'));
    expect(rows.map((row) => row['cancellation_reason']),
        everyElement('Alamat pengambilan terlalu jauh.'));
    expect(await foodRow(rice), containsPair('stock', 0));
    expect(await foodRow(bread), containsPair('stock', 2));
    await expectLater(helper.completeOrder(orderId: order, adminId: adminId),
        throwsStateError);
    await expectLater(
        helper.decideOrderCancellation(
            orderId: order,
            requestId: firstRequest,
            adminId: userId,
            approve: true),
        throwsStateError);
    await expectLater(
        request(userId, 'Pesanan tidak bisa diambil.'), throwsStateError);

    await helper.decideOrderCancellation(
        orderId: order,
        requestId: firstRequest,
        adminId: adminId,
        approve: false,
        note: 'Pesanan sudah disiapkan.');
    final rejected = (await helper.getTransactions(userId)).first;
    expect(rejected, containsPair('cancellation_status', 'rejected'));
    expect(rejected,
        containsPair('cancellation_admin_note', 'Pesanan sudah disiapkan.'));
    expect(await foodRow(rice), containsPair('stock', 0));
    await request(userId, 'Saya harus pulang karena keadaan darurat.');
    final secondRequest = await latestRequest();
    expect(secondRequest, isNot(firstRequest));
    await expectLater(
        helper.decideOrderCancellation(
            orderId: order,
            requestId: firstRequest,
            adminId: adminId,
            approve: true),
        throwsStateError);
    Future<void> approve() => helper.decideOrderCancellation(
        orderId: order,
        requestId: secondRequest,
        adminId: adminId,
        approve: true);
    await Future.wait([approve(), approve()]);
    await helper.closeDatabase();
    await approve();
    expect(await foodRow(rice),
        allOf(containsPair('stock', 3), containsPair('status', 'available')));
    expect(await foodRow(bread), containsPair('stock', 4));
    final cancelled = await helper.getTransactions(userId);
    expect(cancelled.map((row) => row['status']), everyElement('cancelled'));
    expect(cancelled.map((row) => row['cancellation_status']),
        everyElement('approved'));
    await expectLater(request(userId, 'Saya tidak bisa mengambil pesanan.'),
        throwsStateError);
    await expectLater(helper.completeOrder(orderId: order, adminId: adminId),
        throwsStateError);
  });

  test('cart checkout is account-scoped and atomic against stale cart or stock',
      () async {
    final rice = await helper.insertFood(food(stock: 4));
    final bread = await helper.insertFood({...food(stock: 2), 'name': 'Bread'});
    await helper.addToCart(userId: userId, foodId: rice, quantity: 1);
    await helper.addToCart(userId: userId, foodId: rice, quantity: 1);
    await helper.addToCart(userId: userId, foodId: bread, quantity: 2);
    await helper.addToCart(userId: otherId, foodId: rice, quantity: 1);
    await helper.closeDatabase();
    expect(
        (await helper.getCart(userId)).map((row) => row['quantity']), [2, 2]);
    await expectLater(
        helper.checkoutCart(userId, expectedQuantities: {rice: 1, bread: 2}),
        throwsStateError);
    await expectLater(
        helper.checkoutCart(userId, expectedTotal: 100), throwsStateError);
    await helper.createTransaction(userId: otherId, foodId: bread, quantity: 1);
    await expectLater(helper.checkoutCart(userId), throwsException);
    expect(await helper.getTransactions(userId), isEmpty);
    expect(await foodRow(rice), containsPair('stock', 4));
    expect(await helper.getCart(userId), hasLength(2));

    await helper.setCartQuantity(userId: userId, foodId: bread, quantity: 1);
    final confirmed = await helper.checkoutCart(userId,
        expectedQuantities: {rice: 2, bread: 1}, expectedTotal: 37.5);
    final rows = await helper.getTransactions(userId);
    expect(rows.map((row) => row['checkout_id'] ?? row['id']),
        [confirmed, confirmed]);
    expect(rows.map((row) => row['total_price']), [12.5, 25.0]);
    expect(await helper.getCart(userId), isEmpty);
    expect((await helper.getCart(otherId)).single['quantity'], 1);
    expect(await foodRow(rice), containsPair('stock', 2));
    expect(await foodRow(bread), containsPair('stock', 0));
    await expectLater(helper.checkoutCart(userId), throwsStateError);
  });

  test('only verified buyers can leave and edit one review per food', () async {
    final id = await helper.insertFood(food());
    final order =
        await helper.createTransaction(userId: userId, foodId: id, quantity: 1);
    Future<void> review(int owner, int rating, String text) =>
        helper.saveFoodReview(
            transactionId: order, userId: owner, rating: rating, comment: text);
    await expectLater(review(userId, 4, 'Terima kasih.'), throwsStateError);
    await expectLater(helper.completeOrder(orderId: order, adminId: otherId),
        throwsStateError);
    await helper.completeOrder(orderId: order, adminId: adminId);
    await helper.completeOrder(orderId: order, adminId: adminId);
    await expectLater(review(otherId, 5, 'Bukan pembeli.'), throwsStateError);
    await expectLater(review(userId, 6, 'Di luar batas.'), throwsStateError);
    await review(userId, 4, 'Terima kasih.');
    await review(userId, 5, '  Makanannya segar. ');
    await helper.closeDatabase();

    final public = (await helper.getFoodReviews(id)).single;
    expect(public, containsPair('reviewer_name', 'Alice'));
    expect(public, containsPair('rating', 5));
    expect(public, containsPair('comment', 'Makanannya segar.'));
    expect(public.containsKey('email'), isFalse);
    final history = (await helper.getTransactions(userId)).single;
    expect(history, containsPair('review_rating', 5));
    expect(history, containsPair('review_comment', 'Makanannya segar.'));
    await expectLater(
        helper.requestOrderCancellation(
            orderId: order,
            userId: userId,
            reason: 'Saya tidak bisa mengambil pesanan.'),
        throwsStateError);
    expect(await foodRow(id), containsPair('stock', 3));
  });

  test('expiry is end-of-day, listing hides invalid or depleted foods',
      () async {
    final today =
        await helper.insertFood(food(expiry: '${day(0)}T00:00:00.000'));
    final expired = await helper.insertFood(food(expiry: day(-1)));
    final empty = await helper.insertFood(food(stock: 0));
    final invalid = await helper.insertFood(food(expiry: 'invalid'));
    final impossible = await helper.insertFood(food(expiry: '2099-02-31'));
    final pending = await helper.insertFood({...food(), 'status': 'pending'});
    final visible = (await helper.getFoods()).map((row) => row['id']);
    expect(visible, contains(today));
    for (final id in [expired, empty, invalid, impossible, pending]) {
      expect(visible, isNot(contains(id)));
      await expectLater(
          helper.createTransaction(userId: userId, foodId: id, quantity: 1),
          throwsA(anyOf(isA<Exception>(), isA<StateError>())));
    }
    for (final quantity in [0, -1, 5]) {
      await expectLater(
          helper.createTransaction(
              userId: userId, foodId: today, quantity: quantity),
          throwsA(isA<Exception>()));
    }
    await expectLater(
        helper.createTransaction(userId: -1, foodId: today, quantity: 1),
        throwsA(isA<DatabaseException>()));
    expect(await foodRow(today), containsPair('stock', 4));
    await helper.createTransaction(userId: userId, foodId: today, quantity: 1);
    expect(await foodRow(today), containsPair('stock', 3));
  });

  test('concurrent orders cannot oversell', () async {
    final id = await helper.insertFood(food(stock: 1));
    Future<bool> order() async {
      try {
        await helper.createTransaction(userId: userId, foodId: id, quantity: 1);
        return true;
      } catch (_) {
        return false;
      }
    }

    expect((await Future.wait([order(), order()])).where((ok) => ok).length, 1);
    expect(await foodRow(id), containsPair('stock', 0));
    expect((await helper.getTransactions(userId)).length, 1);
  });

  test('pending donations edit owner fields, cancel without deleting records',
      () async {
    final id = await helper.createDonation(
        userId: userId, foodData: food(), quantity: 2);
    var row = (await helper.getDonations(userId)).single;
    expect(row['status'], 'pending');
    expect(row['category'], 'Meal');
    expect(row['description'], 'Fresh rice');
    expect(row['expiry_date'], day(1));
    expect(row['location'], 'Jakarta');
    final foodId = row['food_id'] as int;
    expect(await foodRow(foodId), containsPair('status', 'pending'));
    await expectLater(
        helper.updatePendingDonation(
            donationId: id, userId: otherId, foodData: food(), quantity: 9),
        throwsStateError);
    await expectLater(helper.cancelDonation(donationId: id, userId: otherId),
        throwsStateError);
    await helper.updatePendingDonation(
        donationId: id,
        userId: userId,
        foodData: {
          ...food(expiry: day(0)),
          'name': 'Bread',
          'category': 'Bakery',
          'description': 'Loaf',
          'location': 'Bandung'
        },
        quantity: 5);
    row = (await helper.getDonations(userId)).single;
    expect(row['food_name'], 'Bread');
    expect(row['quantity'], 5);
    expect(row['category'], 'Bakery');
    expect(await foodRow(foodId), containsPair('stock', 5));
    await helper.cancelDonation(donationId: id, userId: userId);
    await helper.closeDatabase();
    expect((await helper.getDonations(userId)).single['status'], 'cancelled');
    expect(await foodRow(foodId), containsPair('status', 'unavailable'));
    await expectLater(helper.cancelDonation(donationId: id, userId: userId),
        throwsStateError);
    await expectLater(
        helper.updatePendingDonation(
            donationId: id, userId: userId, foodData: food(), quantity: 1),
        throwsStateError);
    await expectLater(
        helper.updateDonationStatus(donationId: id, status: 'approved'),
        throwsA(isA<Exception>()));
    await helper.deleteFood(foodId);
    expect((await helper.getDonations(userId)).single['status'], 'cancelled');
    expect(await helper.getDonations(otherId), isEmpty);
  });

  test('donation validation, approval, rejection and expiry rollback',
      () async {
    final before = (await helper.getAllFoods()).length;
    for (final data in [
      food(expiry: day(-1)),
      food(expiry: 'bad'),
      food(expiry: '2099-02-31'),
      {...food(), 'expiry_date': null}
    ]) {
      await expectLater(
          helper.createDonation(userId: userId, foodData: data, quantity: 1),
          throwsArgumentError);
    }
    for (final quantity in [0, -1]) {
      await expectLater(
          helper.createDonation(
              userId: userId, foodData: food(), quantity: quantity),
          throwsArgumentError);
    }
    expect((await helper.getAllFoods()).length, before);
    final approved = await helper.createDonation(
        userId: userId,
        foodData: food(expiry: '${day(0)}T00:00:00.000'),
        quantity: 2);
    await helper.updateDonationStatus(donationId: approved, status: 'approved');
    final approvedRow = (await helper.getDonations(userId)).single;
    expect(await foodRow(approvedRow['food_id'] as int),
        containsPair('status', 'available'));
    await expectLater(
        helper.cancelDonation(donationId: approved, userId: userId),
        throwsStateError);
    await expectLater(
        helper.updatePendingDonation(
            donationId: approved,
            userId: userId,
            foodData: food(),
            quantity: 1),
        throwsStateError);
    await expectLater(
        helper.updateDonationStatus(donationId: approved, status: 'rejected'),
        throwsA(isA<Exception>()));
    final expired = await helper.createDonation(
        userId: userId, foodData: food(), quantity: 1);
    final expiredRow = (await helper.getDonations(userId)).first;
    await helper
        .updateFood(expiredRow['food_id'] as int, {'expiry_date': day(-1)});
    await expectLater(
        helper.updateDonationStatus(donationId: expired, status: 'approved'),
        throwsStateError);
    expect((await helper.getDonations(userId)).first['status'], 'pending');
    expect(await foodRow(expiredRow['food_id'] as int),
        containsPair('status', 'pending'));
    await helper.updateDonationStatus(donationId: expired, status: 'rejected');
    expect((await helper.getDonations(userId)).first['status'], 'rejected');
    await expectLater(
        helper.cancelDonation(donationId: expired, userId: userId),
        throwsStateError);
    expect(await foodRow(expiredRow['food_id'] as int),
        containsPair('status', 'unavailable'));
  });

  test('archived donations stay archived when rejected or cancelled', () async {
    for (final cancel in [false, true]) {
      final id = await helper.createDonation(
          userId: userId, foodData: food(), quantity: 2);
      final foodId =
          (await helper.getDonations(userId)).first['food_id'] as int;
      await helper.deleteFood(foodId);
      await expectLater(
          helper.updateDonationStatus(donationId: id, status: 'approved'),
          throwsStateError);
      await expectLater(
          helper.updatePendingDonation(
              donationId: id, userId: userId, foodData: food(), quantity: 3),
          throwsStateError);
      if (cancel) {
        await helper.cancelDonation(donationId: id, userId: userId);
      } else {
        await helper.updateDonationStatus(donationId: id, status: 'rejected');
      }
      expect(await foodRow(foodId), containsPair('status', 'archived'));
      expect((await helper.getDonations(userId)).first['status'],
          cancel ? 'cancelled' : 'rejected');
    }
  });

  test('admin pending stock edits sync quantity and expose donation metadata',
      () async {
    final donationId = await helper.createDonation(
        userId: userId, foodData: food(), quantity: 2);
    final foodId = (await helper.getDonations(userId)).single['food_id'] as int;
    final changes = {'stock': 6, 'status': 'pending', 'name': 'Bread'};
    expect(await helper.updateFood(foodId, changes), 1);
    expect(changes, {'stock': 6, 'status': 'pending', 'name': 'Bread'});
    expect((await helper.getDonations(userId)).single['quantity'], 6);
    final stored = await foodRow(foodId);
    for (final rows in [
      await helper.getAdminFoods(),
      await helper.getAllFoods()
    ]) {
      final row = rows.singleWhere((row) => row['id'] == foodId);
      expect(row, containsPair('donation_id', donationId));
      expect(row, containsPair('donation_status', 'pending'));
      for (final entry in stored.entries) {
        expect(row, containsPair(entry.key, entry.value));
      }
    }
    await helper.updateFood(foodId, {'stock': 3});
    expect((await helper.getDonations(userId)).single['quantity'], 3);
    await helper.updateDonationStatus(
        donationId: donationId, status: 'approved');
    await helper.updateFood(foodId, {'stock': 1});
    expect((await helper.getDonations(userId)).single['quantity'], 3);
    expect(await foodRow(foodId), containsPair('stock', 1));
  });

  test('admin food edits cannot bypass donation lifecycle and roll back',
      () async {
    for (final status in ['pending', 'approved', 'rejected', 'cancelled']) {
      final donationId = await helper.createDonation(
          userId: userId, foodData: food(), quantity: 2);
      final foodId =
          (await helper.getDonations(userId)).first['food_id'] as int;
      if (status == 'cancelled') {
        await helper.cancelDonation(donationId: donationId, userId: userId);
      } else if (status != 'pending') {
        await helper.updateDonationStatus(
            donationId: donationId, status: status);
      }
      final before = await foodRow(foodId);
      final forbidden = status == 'pending'
          ? ['available', 'unavailable', 'sold_out']
          : status == 'approved'
              ? ['pending']
              : ['pending', 'available', 'sold_out'];
      for (final next in forbidden) {
        await expectLater(
            helper.updateFood(foodId, {'status': next, 'stock': 5}),
            throwsStateError);
        expect(await foodRow(foodId), before);
        expect((await helper.getDonations(userId)).first['status'], status);
        expect((await helper.getDonations(userId)).first['quantity'], 2);
      }
      expect(await helper.updateFood(foodId, {'status': before['status']}), 1);
      expect(await foodRow(foodId), before);
    }
  });

  test('admin edits validate stock and status, normalize available zero stock',
      () async {
    final id = await helper.insertFood(food());
    final before = await foodRow(id);
    for (final stock in [-1, 1.5, '2', null]) {
      await expectLater(
          helper.updateFood(id, {'stock': stock}), throwsArgumentError);
      expect(await foodRow(id), before);
    }
    for (final status in ['approved', 'unknown', '', null]) {
      await expectLater(
          helper.updateFood(id, {'status': status}), throwsArgumentError);
      expect(await foodRow(id), before);
    }
    await expectLater(
        helper.updateFood(id, {'status': 'pending'}), throwsStateError);
    await expectLater(
        helper.updateFood(id, {'status': 'sold_out'}), throwsArgumentError);
    await helper.updateFood(id, {'stock': 0});
    expect(await foodRow(id), containsPair('status', 'sold_out'));
    await helper.updateFood(id, {'status': 'available'});
    expect(await foodRow(id), containsPair('status', 'sold_out'));
    await helper.updateFood(id, {'stock': 2, 'status': 'available'});
    expect(await foodRow(id), containsPair('status', 'available'));

    final donationId = await helper.createDonation(
        userId: userId, foodData: food(), quantity: 2);
    final foodId = (await helper.getDonations(userId)).single['food_id'] as int;
    await expectLater(
        helper.updateFood(foodId, {'stock': 0}), throwsArgumentError);
    expect((await helper.getDonations(userId)).single['quantity'], 2);
    expect(await foodRow(foodId), containsPair('stock', 2));
    await helper.deleteFood(foodId);
    await expectLater(
        helper.updateFood(foodId, {'status': 'pending'}), throwsStateError);
    await expectLater(
        helper.updateDonationStatus(donationId: donationId, status: 'approved'),
        throwsStateError);
    expect(await foodRow(foodId), containsPair('status', 'archived'));
  });

  test('approval rejects legacy zero stock and missing or invalid expiry',
      () async {
    final db = await helper.database;
    for (final changes in [
      {'stock': 0},
      {'stock': -1},
      {'expiry_date': null},
      {'expiry_date': ''},
      {'expiry_date': 'invalid'},
      {'expiry_date': '2099-02-31'},
      {'expiry_date': day(-1)},
    ]) {
      final donationId = await helper.createDonation(
          userId: userId, foodData: food(), quantity: 2);
      final foodId =
          (await helper.getDonations(userId)).first['food_id'] as int;
      await db.update('foods', changes, where: 'id = ?', whereArgs: [foodId]);
      final before = await foodRow(foodId);
      await expectLater(
          helper.updateDonationStatus(
              donationId: donationId, status: 'approved'),
          throwsStateError);
      expect(await foodRow(foodId), before);
      expect((await helper.getDonations(userId)).first['status'], 'pending');
    }
  });

  test(
      'safe admin save preserves legacy category, nullable fields and metadata',
      () async {
    final id = await helper.insertFood({
      ...food(),
      'category': 'Donasi',
      'image': null,
      'location': null,
      'expiry_date': null,
    });
    final before = await foodRow(id);
    expect(
        await helper.updateFood(id, {
          'name': before['name'],
          'category': before['category'],
          'stock': before['stock'],
          'status': before['status'],
        }),
        1);
    expect(await foodRow(id), before);
    for (final rows in [
      await helper.getAdminFoods(),
      await helper.getAllFoods()
    ]) {
      final row = rows.singleWhere((row) => row['id'] == id);
      expect(row, containsPair('donation_id', null));
      expect(row, containsPair('donation_status', null));
    }
  });

  test('admin donation history retains orphan legacy users and foods',
      () async {
    final db = await helper.database;
    final foodId = await helper.insertFood(food());
    await db.execute('PRAGMA foreign_keys = OFF');
    final ids = <int>[];
    try {
      for (final references in [
        {'user_id': -1, 'food_id': foodId},
        {'user_id': userId, 'food_id': -1},
        {'user_id': -1, 'food_id': -1},
      ]) {
        ids.add(await db.insert('donations', {
          ...references,
          'quantity': 2,
          'status': 'pending',
          'created_at': '2025-01-01',
        }));
      }
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }
    final rows = await helper.getAdminDonations();
    expect(rows.map((row) => row['id']), ids.reversed);
    expect(rows.last['user_name'], isNull);
    expect(rows.last['food_name'], 'Rice');
    expect(rows[1]['user_name'], 'Alice');
    expect(rows[1]['food_name'], isNull);
    expect(rows.first['user_name'], isNull);
    expect(rows.first['food_name'], isNull);
    await expectLater(
        helper.updateDonationStatus(donationId: ids[1], status: 'approved'),
        throwsStateError);
    expect((await helper.getAdminDonations())[1]['status'], 'pending');
  });

  test('v3 migration preserves data, backfills snapshots, and reopens',
      () async {
    await helper.closeDatabase();
    DatabaseHelper.databasePathOverride = p.join(directory.path, 'legacy.db');
    final legacy = await openDatabase(DatabaseHelper.databasePathOverride!,
        version: 3, onCreate: (db, version) async {
      await db.execute('''CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE, phone TEXT, password_hash TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'user', created_at TEXT NOT NULL)''');
      await db.execute('''CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        description TEXT, category TEXT, price REAL NOT NULL DEFAULT 0,
        image TEXT, seller TEXT, distance TEXT, location TEXT, expiry_date TEXT,
        stock INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'available',
        created_at TEXT NOT NULL)''');
      await db.execute('''CREATE TABLE donations (
        id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL, quantity INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL,
        FOREIGN KEY(user_id) REFERENCES users(id), FOREIGN KEY(food_id) REFERENCES foods(id))''');
      await db.execute('''CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL, quantity INTEGER NOT NULL,
        total_price REAL NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL, FOREIGN KEY(user_id) REFERENCES users(id),
        FOREIGN KEY(food_id) REFERENCES foods(id))''');
    });
    await legacy.insert('users', {
      'id': 41,
      'name': 'Legacy',
      'email': 'legacy@example.com',
      'password_hash': 'unchanged',
      'created_at': '2025-01-01'
    });
    await legacy.insert(
        'foods', {...food(stock: 7), 'id': 51, 'created_at': '2025-01-02'});
    await legacy.insert('donations', {
      'id': 61,
      'user_id': 41,
      'food_id': 51,
      'quantity': 2,
      'status': 'approved',
      'created_at': '2025-01-03'
    });
    await legacy.insert('transactions', {
      'id': 71,
      'user_id': 41,
      'food_id': 51,
      'quantity': 1,
      'total_price': 12.5,
      'status': 'completed',
      'created_at': '2025-01-04'
    });
    final oldUsers = await legacy.query('users');
    final oldFoods = await legacy.query('foods');
    final oldDonations = await legacy.query('donations');
    final oldTransactions = await legacy.query('transactions');
    await legacy.close();
    final migrated = await helper.database;
    expect(await migrated.getVersion(), 5);
    expect(await helper.checkDatabase(), isTrue);
    expect(await migrated.query('users', where: 'id = 41'), oldUsers);
    expect(await migrated.query('foods'), oldFoods);
    expect(await migrated.query('donations'), oldDonations);
    final transaction = (await migrated.query('transactions')).single;
    for (final entry in oldTransactions.single.entries) {
      expect(transaction[entry.key], entry.value);
    }
    expect(transaction['food_name_snapshot'], 'Rice');
    expect(transaction['food_image_snapshot'], 'rice.png');
    expect(transaction['food_seller_snapshot'], 'Kitchen');
    expect(transaction['food_location_snapshot'], 'Jakarta');
    expect(transaction['checkout_id'], isNull);
    expect(await helper.getCart(41), isEmpty);
    expect(await migrated.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    expect(await helper.getUserSettings(41), containsPair('remember_login', 1));
    await helper.saveAddress(
        userId: 41, label: 'Home', address: 'Legacy address');
    await helper.saveSession(41);
    await helper.updateFood(51, {'name': 'Changed'});
    await helper.deleteFood(51);
    await helper.closeDatabase();
    expect((await helper.getSessionUser())!['name'], 'Legacy');
    expect((await helper.getAddresses(41)).single['address'], 'Legacy address');
    expect((await helper.getTransactions(41)).single['food_name'], 'Rice');
    expect((await helper.getDonations(41)).single['status'], 'approved');
  });
}
