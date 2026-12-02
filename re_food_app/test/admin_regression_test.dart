import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:re_food/database/database_helper.dart';
import 'package:re_food/main.dart';
import 'package:re_food/screens/admin/admin_shell.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _db = DatabaseHelper.instance;

Future<T> _read<T>(WidgetTester tester, Future<T> Function() action) async =>
    (await tester.runAsync(action)) as T;

Future<void> _settle(WidgetTester tester) async {
  var idle = 0;
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty &&
        find.byType(LinearProgressIndicator).evaluate().isEmpty) {
      if (++idle == 5) {
        await tester.pumpAndSettle();
        return;
      }
    } else {
      idle = 0;
    }
  }
  fail('Admin UI still loading after waiting for local SQLite.');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _tab(WidgetTester tester, String label) async {
  await _tap(tester, find.widgetWithText(NavigationDestination, label));
  expect(tester.takeException(), isNull, reason: 'Opening admin $label tab');
}

Finder _field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label);

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = _field(label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Finder _foodCard(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byType(Card),
    );

Future<void> _foodAction(
    WidgetTester tester, String name, String tooltip) async {
  final title = find.text(name);
  if (title.evaluate().isEmpty) {
    await tester.scrollUntilVisible(title, 300,
        scrollable: find.byType(Scrollable).first);
  }
  await _tap(tester,
      find.descendant(of: _foodCard(name), matching: find.byTooltip(tooltip)));
}

void _expectSaved(WidgetTester tester) {
  final messages = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? '')
      .where((text) => text.contains('Gagal') || text.contains('kategori'))
      .join('\n');
  expect(tester.takeException(), isNull,
      reason: 'Saving admin food must not throw a framework exception.');
  expect(find.byType(FoodFormDialog), findsNothing,
      reason: 'Valid food save should close editor. Visible errors: $messages');
  expect(find.textContaining('Gagal menyimpan makanan:'), findsNothing);
}

String _futureDay() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + 7)
      .toIso8601String()
      .substring(0, 10);
}

Map<String, dynamic> _food(String name, {String category = 'Roti'}) => {
      'name': name,
      'description': 'Admin regression fixture',
      'category': category,
      'price': 12000.0,
      'seller': 'Regression bakery',
      'location': 'Jalan Regression 42',
      'expiry_date': _futureDay(),
      'stock': 3,
      'status': 'available',
      'image': '',
    };

Future<Map<String, dynamic>> _row(
    WidgetTester tester, String table, int id) async {
  return _read(tester, () async {
    final database = await _db.database;
    return (await database.query(table, where: 'id = ?', whereArgs: [id]))
        .single;
  });
}

void main() {
  late Directory directory;
  late Map<String, dynamic> admin;
  late int donorId;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final font = File(p.normalize(p.join(p.dirname(Platform.resolvedExecutable),
        '..', '..', 'material_fonts', 'roboto-regular.ttf')));
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
    await loader.load();
  });

  setUp(() async {
    await _db.closeDatabase();
    directory =
        await Directory.systemTemp.createTemp('refood_admin_regression_');
    DatabaseHelper.databasePathOverride = p.join(directory.path, 'admin.db');
    AppPreferences.textScale.value = 1;
    AppPreferences.rememberLogin.value = true;
    final database = await _db.database;
    final adminId =
        (await database.query('users', where: 'role = ?', whereArgs: ['admin']))
            .single['id'] as int;
    admin = (await _db.getUser(adminId))!;
    donorId = await database.insert('users', {
      'name': 'Regression Donor',
      'email': 'admin-regression-donor@example.test',
      'password_hash': 'fixture-only',
      'role': 'user',
      'created_at': DateTime.now().toIso8601String(),
    });
  });

  tearDown(() async {
    await _db.closeDatabase();
    DatabaseHelper.databasePathOverride = null;
    AppPreferences.textScale.value = 1;
    AppPreferences.rememberLogin.value = true;
    await directory.delete(recursive: true);
  });

  Future<void> openAdmin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReFoodApp(initialUser: admin));
    await _settle(tester);
    expect(find.byType(AdminShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  Future<int> donate(WidgetTester tester, String name,
          {String category = 'Roti'}) =>
      _read(
          tester,
          () => _db.createDonation(
              userId: donorId,
              foodData: _food(name, category: category),
              quantity: 3));

  testWidgets('Admin Makanan add, edit and delete persist across tab switches',
      (tester) async {
    await openAdmin(tester);
    await _tab(tester, 'Makanan');
    await _tap(tester, find.text('Tambah'));
    await _enter(tester, 'Nama Makanan', 'Admin added bread');
    await _tap(tester, find.byType(DropdownButtonFormField<String>).first);
    await _tap(tester, find.text('Roti').last);
    await _enter(tester, 'Harga', '15000');
    await _enter(tester, 'Stok', '4');
    await _tap(tester, find.text('Simpan'));
    _expectSaved(tester);
    var rows = await _read(tester, _db.getAllFoods);
    final added = rows.singleWhere((row) => row['name'] == 'Admin added bread');
    final foodId = added['id'] as int;
    expect(added, containsPair('category', 'Roti'));
    expect(added, containsPair('stock', 4));
    expect(added, containsPair('price', 15000.0));

    await _tab(tester, 'Donasi');
    await _tab(tester, 'Makanan');
    expect(find.text('Admin added bread'), findsOneWidget);
    await _foodAction(tester, 'Admin added bread', 'Edit makanan');
    await _enter(tester, 'Nama Makanan', 'Admin edited bread');
    await _enter(tester, 'Stok', '2');
    await _tap(tester, find.text('Simpan'));
    _expectSaved(tester);
    expect(
        await _row(tester, 'foods', foodId),
        allOf(containsPair('name', 'Admin edited bread'),
            containsPair('stock', 2)));

    await _tab(tester, 'Donasi');
    await _tab(tester, 'Makanan');
    expect(find.text('Admin added bread'), findsNothing);
    await _foodAction(tester, 'Admin edited bread', 'Hapus makanan');
    await _tap(tester, find.widgetWithText(TextButton, 'Hapus'));
    rows = await _read(tester, _db.getAllFoods);
    expect(rows.where((row) => row['id'] == foodId), isEmpty);
    await _tab(tester, 'Donasi');
    await _tab(tester, 'Makanan');
    expect(find.text('Admin edited bread'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final approve in [true, false]) {
    testWidgets(
        'Admin Donasi ${approve ? 'approval' : 'rejection'} refreshes Makanan and persists',
        (tester) async {
      final name = approve ? 'Donation to approve' : 'Donation to reject';
      final donationId = await donate(tester, name);
      final foodId =
          (await _row(tester, 'donations', donationId))['food_id'] as int;
      await openAdmin(tester);
      await _tab(tester, 'Makanan');
      expect(find.text('Status: pending'), findsOneWidget);
      await _tab(tester, 'Donasi');
      expect(find.text(name), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      await _tap(tester, find.text(approve ? 'ACC' : 'Tolak'));
      await _tap(tester, find.text(approve ? 'Ya, ACC' : 'Ya, Tolak'));
      expect(find.textContaining('Gagal memproses donasi:'), findsNothing);
      final donationStatus = approve ? 'approved' : 'rejected';
      final foodStatus = approve ? 'available' : 'unavailable';
      expect(await _row(tester, 'donations', donationId),
          containsPair('status', donationStatus));
      expect(await _row(tester, 'foods', foodId),
          containsPair('status', foodStatus));
      expect(find.text(donationStatus.toUpperCase()), findsOneWidget);
      expect(find.text('ACC'), findsNothing);
      expect(find.text('Tolak'), findsNothing);

      await _tab(tester, 'Makanan');
      expect(
          find.descendant(
              of: _foodCard(name), matching: find.text('Status: $foodStatus')),
          findsOneWidget);
      await _tab(tester, 'Donasi');
      expect(find.text(donationStatus.toUpperCase()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'Admin unchanged pending save preserves nullable food data and moderation',
      (tester) async {
    final donationId = await donate(tester, 'Pending unchanged bread');
    final beforeDonation = await _row(tester, 'donations', donationId);
    final foodId = beforeDonation['food_id'] as int;
    final beforeFood = await _row(tester, 'foods', foodId);
    await openAdmin(tester);
    await _tab(tester, 'Makanan');
    await _foodAction(tester, 'Pending unchanged bread', 'Edit makanan');
    await _tap(tester, find.text('Simpan'));
    _expectSaved(tester);
    final afterFood = await _row(tester, 'foods', foodId);
    expect(afterFood, containsPair('status', 'pending'));
    expect(await _row(tester, 'donations', donationId), beforeDonation);
    await _tab(tester, 'Donasi');
    expect(find.text('PENDING'), findsOneWidget);
    await _tab(tester, 'Makanan');
    expect(find.text('Status: pending'), findsOneWidget);
    expect(afterFood, beforeFood,
        reason: 'Saving unchanged pending food must preserve nullable fields.');
  });

  testWidgets(
      'Admin can edit legacy Donasi category without silent save failure',
      (tester) async {
    final donationId =
        await donate(tester, 'Legacy donation bread', category: 'Donasi');
    final beforeDonation = await _row(tester, 'donations', donationId);
    final foodId = beforeDonation['food_id'] as int;
    await openAdmin(tester);
    await _tab(tester, 'Donasi');
    expect(find.text('Legacy donation bread'), findsOneWidget);
    await _tab(tester, 'Makanan');
    await _foodAction(tester, 'Legacy donation bread', 'Edit makanan');
    await _enter(tester, 'Nama Makanan', 'Legacy donation corrected');
    await _tap(tester, find.text('Simpan'));
    _expectSaved(tester);
    expect(await _row(tester, 'foods', foodId),
        containsPair('name', 'Legacy donation corrected'));
    expect(await _row(tester, 'donations', donationId), beforeDonation);
    await _tab(tester, 'Donasi');
    expect(find.text('Legacy donation corrected'), findsOneWidget);
    await _tab(tester, 'Makanan');
    expect(find.text('Legacy donation corrected'), findsOneWidget);
  });
}
