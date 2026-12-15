import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:re_food/database/database_helper.dart';
import 'package:re_food/main.dart';
import 'package:re_food/screens/auth/login_screen.dart';
import 'package:re_food/screens/auth/register_screen.dart';
import 'package:re_food/screens/profile/local_activity_page.dart';
import 'package:re_food/screens/profile/profile_pages.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _db = DatabaseHelper.instance;

Future<int> _adminId() async {
  final database = await _db.database;
  return (await database.query('users', where: "role = 'admin'")).single['id']
      as int;
}

Future<void> _settle(WidgetTester tester) async {
  // FFI runs outside the widget test's fake clock.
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
  fail('UI still loading after waiting for local SQLite.');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 250,
        scrollable: find.byType(Scrollable).last, maxScrolls: 30);
  }
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

Finder _field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label);

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = _field(label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

void _phoneSize(WidgetTester tester, Size physicalSize, double ratio) {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<T> _read<T>(WidgetTester tester, Future<T> Function() action) async =>
    (await tester.runAsync(action)) as T;

Finder _hint(String hint) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == hint);

Finder _quantityButton(String tooltip) => find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == tooltip);

Future<void> _publish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Publikasikan donasi'));
}

Future<void> _enterHint(WidgetTester tester, String hint, String value) async {
  await tester.ensureVisible(_hint(hint));
  await tester.enterText(_hint(hint), value);
  await tester.pump();
}

Future<int> _food(WidgetTester tester, String name,
        {int stock = 3,
        String category = 'Roti',
        String seller = 'Fixture bakery',
        String location = 'Jalan Fixture 42'}) =>
    _read(
        tester,
        () => _db.insertFood({
              'name': name,
              'price': 12000.0,
              'stock': stock,
              'status': 'available',
              'category': category,
              'seller': seller,
              'location': location,
              'description': 'Fresh fixture food',
              'image': 'assets/images/bread.png',
            }));

void _mockPhoto(
    WidgetTester tester, Future<Object?> Function(MethodCall) handler) {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, handler);
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
}

void main() {
  late Directory directory;
  late Map<String, dynamic> user;
  late int userId;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Ahem makes Indonesian copy wider than actual Android Roboto text.
    final font = File(p.normalize(p.join(p.dirname(Platform.resolvedExecutable),
        '..', '..', 'material_fonts', 'roboto-regular.ttf')));
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
    await loader.load();
  });

  setUp(() async {
    await _db.closeDatabase();
    directory = await Directory.systemTemp.createTemp('refood_features_');
    DatabaseHelper.databasePathOverride = p.join(directory.path, 'features.db');
    AppPreferences.textScale.value = 1;
    AppPreferences.rememberLogin.value = true;
    final database = await _db.database;
    userId = await database.insert('users', {
      'name': 'Feature Tester',
      'email': 'features@example.test',
      'phone': '081234567890',
      'password_hash': 'fixture-only',
      'role': 'user',
      'created_at': DateTime.now().toIso8601String(),
    });
    user = (await _db.getUser(userId))!;
  });

  tearDown(() async {
    await _db.closeDatabase();
    DatabaseHelper.databasePathOverride = null;
    AppPreferences.textScale.value = 1;
    AppPreferences.rememberLogin.value = true;
    await directory.delete(recursive: true);
  });

  for (final viewport in [
    (size: const Size(1080, 2400), ratio: 2.5),
    (size: const Size(1080, 1920), ratio: 3.0),
  ]) {
    testWidgets(
        'Home categories prefilter Explore at ${viewport.size / viewport.ratio}',
        (tester) async {
      _phoneSize(tester, viewport.size, viewport.ratio);
      await tester.pumpWidget(ReFoodApp(initialUser: user));
      await _settle(tester);

      for (final category in ['Siap saji', 'Sayur', 'Buah', 'Roti']) {
        final tile = find.widgetWithText(CategoryTile, category);
        await _tap(tester, tile);
        expect(
            tester
                .widget<ExploreScreen>(find.byType(ExploreScreen))
                .initialCategory,
            category);
        expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, category))
                .selected,
            isTrue);
        expect(
            tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Semua'))
                .selected,
            isFalse);
        final cards = tester
            .widgetList<FoodCard>(find.descendant(
                of: find.byType(ExploreScreen),
                matching: find.byType(FoodCard)))
            .toList();
        expect(cards, isNotEmpty);
        expect(cards.map((card) => card.food.category), everyElement(category));
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await _settle(tester);
      }
    });
  }

  testWidgets('Profile saves name, normalized email and phone across routes',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    expect(find.byType(ProfileHub), findsOneWidget);
    await _tap(tester, find.text('Ubah profil'));
    await _enter(tester, 'Nama lengkap', 'Feature Updated');
    await _enter(tester, 'Email', ' UPDATED@EXAMPLE.TEST ');
    await _enter(tester, 'Telepon (opsional)', '+628123456789');
    await _tap(tester, find.text('Simpan perubahan'));
    expect(find.text('Feature Updated'), findsOneWidget);
    expect(find.text('updated@example.test'), findsOneWidget);
    expect(find.text('+628123456789'), findsOneWidget);
    final saved = await _read(tester, () => _db.getUser(userId));
    expect(saved, containsPair('name', 'Feature Updated'));
    expect(saved, containsPair('email', 'updated@example.test'));
    expect(saved, containsPair('phone', '+628123456789'));
    await _tap(tester, find.byIcon(Icons.home_outlined));
    expect(find.text('Halo, Feature Updated!'), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Ubah profil'));
    expect(tester.widget<TextField>(_field('Email')).controller!.text,
        'updated@example.test');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Addresses UI creates, edits, switches default and deletes',
      (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Alamat tersimpan'));
    expect(find.textContaining('Belum ada alamat tersimpan.'), findsOneWidget);

    for (final label in ['Rumah', 'Kantor']) {
      await _tap(tester, find.text('Tambah alamat'));
      await _enter(tester, 'Label alamat', label);
      await _enter(tester, 'Alamat lengkap', 'Jalan $label 10');
      await _tap(tester, find.text('Simpan perubahan'));
    }
    var rows = await _read(tester, () => _db.getAddresses(userId));
    expect(rows, hasLength(2));
    expect(rows.first, containsPair('label', 'Rumah'));
    expect(rows.first, containsPair('is_default', 1));
    await _tap(tester, find.text('Jadikan utama'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Jadikan utama'));
    rows = await _read(tester, () => _db.getAddresses(userId));
    expect(rows.first, containsPair('label', 'Kantor'));
    expect(rows.where((row) => row['is_default'] == 1), hasLength(1));

    await _tap(tester, find.text('Ubah').first);
    await _enter(tester, 'Label alamat', 'Kantor baru');
    await _enter(tester, 'Alamat lengkap', 'Jalan Baru 20');
    await _tap(tester, find.text('Simpan perubahan'));
    expect(find.text('Jalan Baru 20'), findsOneWidget);
    await _tap(tester, find.text('Hapus').first);
    await _tap(tester, find.text('Hapus alamat'));
    rows = await _read(tester, () => _db.getAddresses(userId));
    expect(rows, hasLength(1));
    expect(rows.single, containsPair('label', 'Rumah'));
    expect(rows.single, containsPair('is_default', 1));
    await _tap(tester, find.text('Hapus'));
    await _tap(tester, find.text('Hapus alamat'));
    expect(await _read(tester, () => _db.getAddresses(userId)), isEmpty);
    expect(find.textContaining('Belum ada alamat tersimpan.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings applies scale and remembers preferences after reopen',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await _read(tester, () => _db.saveSession(userId));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Pengaturan'));
    await _tap(tester, find.text('130%'));
    expect(AppPreferences.textScale.value, 1.3);
    expect(
        MediaQuery.textScalerOf(tester.element(find.text('Ukuran teks')))
            .scale(10),
        closeTo(13, 0.001));
    await _tap(tester, find.byType(SwitchListTile));
    expect(AppPreferences.rememberLogin.value, isFalse);
    expect(await _read(tester, _db.getSessionUser), isNull);
    var settings = await _read(tester, () => _db.getUserSettings(userId));
    expect(settings, containsPair('text_scale', 1.3));
    expect(settings, containsPair('remember_login', 0));
    await tester.pageBack();
    await _settle(tester);
    await _read(tester, _db.closeDatabase);
    await _tap(tester, find.text('Pengaturan'));
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '130%'))
            .selected,
        isTrue);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
    await _tap(tester, find.byType(SwitchListTile));
    expect((await _read(tester, _db.getSessionUser))!['id'], userId);
    settings = await _read(tester, () => _db.getUserSettings(userId));
    expect(settings, containsPair('remember_login', 1));
    expect(settings, containsPair('text_scale', 1.3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('OrderHistory requires a reason and admin approval to cancel',
      (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    final foodId = await _read(
        tester,
        () => _db.insertFood({
              'name': 'Order fixture',
              'price': 12000.0,
              'stock': 2,
              'status': 'available',
              'image': 'assets/images/meal.png',
            }));
    final transactionId = await _read(
        tester,
        () =>
            _db.createTransaction(userId: userId, foodId: foodId, quantity: 2));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Riwayat pesanan'));
    expect(find.byType(OrderHistoryPage), findsOneWidget);
    expect(find.text('Order fixture'), findsOneWidget);
    await _tap(tester, find.text('Ajukan pembatalan'));
    await _tap(tester, find.text('Kirim pengajuan'));
    expect(
        await _read(
            tester,
            () async =>
                (await _db.getTransactions(userId)).single['cancellation_id']),
        isNull);
    const reason = 'Saya berhalangan mengambil pesanan hari ini.';
    await _enter(tester, 'Alasan pembatalan', reason);
    await _tap(tester, find.text('Kirim pengajuan'));
    final transactions = await _read(tester, () => _db.getTransactions(userId));
    expect(transactions.single, containsPair('id', transactionId));
    expect(transactions.single, containsPair('status', 'pending'));
    expect(transactions.single, containsPair('cancellation_status', 'pending'));
    expect(find.text('Ajukan pembatalan'), findsNothing);
    expect(
        (await _read(tester, _db.getAllFoods))
            .singleWhere((row) => row['id'] == foodId),
        containsPair('stock', 0));

    final adminId = await _read(tester, _adminId);
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: OrderHistoryPage(userId: adminId, admin: true)));
    await _settle(tester);
    expect(find.textContaining(reason), findsWidgets);
    expect(find.text('Selesaikan'), findsNothing);
    await _tap(tester, find.text('Setujui pembatalan'));
    await _tap(
        tester,
        find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Setujui pembatalan')));
    final cancelled =
        (await _read(tester, () => _db.getTransactions(userId))).single;
    expect(cancelled, containsPair('status', 'cancelled'));
    expect(cancelled, containsPair('cancellation_status', 'approved'));
    final foods = await _read(tester, _db.getAllFoods);
    final food = foods.singleWhere((row) => row['id'] == foodId);
    expect(food, containsPair('stock', 2));
    expect(food, containsPair('status', 'available'));
    expect(find.text('Setujui pembatalan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cart checks out two menus as one visible order', (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    final rice = await _food(tester, 'Cart Rice');
    final bread = await _food(tester, 'Cart Bread');
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    for (final name in ['Cart Rice', 'Cart Bread']) {
      await _tap(tester, find.text(name));
      await _tap(tester, find.text('Tambah ke keranjang'));
      await _tap(tester, find.byIcon(Icons.arrow_back));
    }
    expect(await _read(tester, () => _db.getTransactions(userId)), isEmpty);
    if (find.byTooltip('Keranjang').evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.byTooltip('Keranjang'), -200,
          scrollable: find.byType(Scrollable).first);
    }
    await _tap(tester, find.byTooltip('Keranjang'));
    await _tap(tester, find.byTooltip('Tambah Cart Rice'));
    await _tap(tester, find.text('Pesan semua'));
    await _tap(tester, find.text('Buat pesanan'));
    expect(find.byType(LocalActivityPage), findsOneWidget);
    expect(find.text('Cart Rice + 1 menu'), findsOneWidget);
    await _tap(tester, find.text('Lihat detail'));
    expect(find.text('Cart Rice'), findsOneWidget);
    expect(find.text('Cart Bread'), findsOneWidget);
    final items = await _read(tester, () => _db.getTransactions(userId));
    expect(items.map((row) => row['food_id']), [bread, rice]);
    expect(items.map((row) => row['quantity']), [1, 2]);
    expect(items.first['checkout_id'], items.last['id']);
    expect(await _read(tester, () => _db.getCart(userId)), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A completed order can be reviewed and read in the food detail',
      (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    final food = await _food(tester, 'Reviewed Rice');
    final orderId = await _read(tester,
        () => _db.createTransaction(userId: userId, foodId: food, quantity: 1));
    final adminId = await _read(tester, _adminId);
    await _read(
        tester, () => _db.completeOrder(orderId: orderId, adminId: adminId));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Riwayat pesanan'));
    await _tap(tester, find.text('Tulis ulasan'));
    await _tap(tester, find.text('5 bintang'));
    await _enter(tester, 'Komentar', 'Nasi masih hangat.');
    await _tap(tester, find.text('Simpan ulasan'));
    expect(find.text('Edit ulasan'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.home_outlined));
    await _tap(tester, find.text('Reviewed Rice'));
    expect(find.byType(FoodDetailScreen), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Ulasan pembeli'), 140);
    await _settle(tester);
    expect(find.text('Ulasan pembeli'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Nasi masih hangat.'), 100);
    expect(find.text('Nasi masih hangat.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pending donation UI edits fields and quantity then cancels',
      (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    final expiry = DateTime.now()
        .add(const Duration(days: 10))
        .toIso8601String()
        .substring(0, 10);
    final donationId = await _read(
        tester,
        () => _db.createDonation(
              userId: userId,
              quantity: 3,
              foodData: {
                'name': 'Donation fixture',
                'category': 'Roti',
                'location': 'Jakarta',
                'description': 'Fresh bread',
                'expiry_date': expiry,
                'image': 'assets/images/bread.png',
                'price': 0.0,
              },
            ));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Riwayat donasi'));
    await _tap(tester, find.text('Ubah donasi'));
    await _enter(tester, 'Nama makanan', 'Bread updated');
    await _enter(tester, 'Jumlah porsi', '5');
    await _enter(tester, 'Kategori', 'Roti');
    await _enter(tester, 'Lokasi pengambilan', 'Bandung');
    await _enter(tester, 'Deskripsi makanan', 'Five fresh loaves');
    await _enter(tester, 'Tanggal kedaluwarsa', expiry);
    await _tap(tester, find.text('Simpan perubahan'));
    var donations = await _read(tester, () => _db.getDonations(userId));
    expect(donations.single, containsPair('id', donationId));
    expect(donations.single, containsPair('food_name', 'Bread updated'));
    expect(donations.single, containsPair('quantity', 5));
    expect(donations.single, containsPair('food_location', 'Bandung'));
    expect(donations.single,
        containsPair('food_description', 'Five fresh loaves'));
    expect(donations.single, containsPair('food_expiry_date', expiry));
    expect(donations.single, containsPair('status', 'pending'));
    await _tap(tester, find.text('Batalkan'));
    await _tap(tester, find.text('Batalkan donasi'));
    donations = await _read(tester, () => _db.getDonations(userId));
    expect(donations.single, containsPair('status', 'cancelled'));
    final foods = await _read(tester, _db.getAllFoods);
    expect(foods.singleWhere((row) => row['id'] == donations.single['food_id']),
        allOf(containsPair('stock', 5), containsPair('status', 'unavailable')));
    expect(find.text('Ubah donasi'), findsNothing);
    expect(find.text('Batalkan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FoodDetail quantity bounds and confirmation create one order',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final foodId = await _food(tester, 'Quantity fixture');
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.text('Quantity fixture'));
    expect(find.byType(FoodDetailScreen), findsOneWidget);
    expect(
        tester.widget<IconButton>(_quantityButton('Kurangi jumlah')).onPressed,
        isNull);
    await _tap(tester, find.byTooltip('Tambah jumlah'));
    await _tap(tester, find.byTooltip('Tambah jumlah'));
    expect(
        tester.widget<IconButton>(_quantityButton('Tambah jumlah')).onPressed,
        isNull);
    await _tap(tester, find.byTooltip('Kurangi jumlah'));
    expect(find.text('Pesan 2 paket · Rp 24000'), findsOneWidget);
    await _tap(tester, find.byTooltip('Tambah jumlah'));
    await _tap(tester, find.text('Pesan 3 paket · Rp 36000'));
    expect(find.text('Konfirmasi pesanan'), findsOneWidget);
    expect(find.textContaining('3 paket · Rp 36000'), findsWidgets);
    expect(await _read(tester, () => _db.getTransactions(userId)), isEmpty);
    await _tap(tester, find.text('Buat pesanan'));
    expect(find.byType(FoodDetailScreen), findsNothing);
    final orders = await _read(tester, () => _db.getTransactions(userId));
    expect(orders, hasLength(1));
    expect(
        orders.single,
        allOf(
            containsPair('food_id', foodId),
            containsPair('quantity', 3),
            containsPair('total_price', 36000.0),
            containsPair('status', 'pending')));
    final foods = await _read(tester, _db.getAllFoods);
    expect(foods.singleWhere((row) => row['id'] == foodId),
        allOf(containsPair('stock', 0), containsPair('status', 'sold_out')));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'FoodDetail cancelling confirmation leaves orders and stock intact',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final foodId = await _food(tester, 'Cancelled detail fixture');
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.text('Cancelled detail fixture'));
    await _tap(tester, find.byTooltip('Tambah jumlah'));
    await _tap(tester, find.text('Pesan 2 paket · Rp 24000'));
    await _tap(tester, find.text('Batal'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(FoodDetailScreen), findsOneWidget);
    expect(find.text('Pesan 2 paket · Rp 24000'), findsOneWidget);
    expect(await _read(tester, () => _db.getTransactions(userId)), isEmpty);
    final foods = await _read(tester, _db.getAllFoods);
    expect(foods.singleWhere((row) => row['id'] == foodId),
        allOf(containsPair('stock', 3), containsPair('status', 'available')));
    await _tap(tester, find.byIcon(Icons.arrow_back));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Help opens FAQ and expands then collapses answer',
      (tester) async {
    _phoneSize(tester, const Size(1080, 1920), 3);
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.text('LIHAT CARA KERJA'));
    expect(find.byType(HelpPage), findsOneWidget);
    expect(find.text('Panduan Re-Food'), findsOneWidget);
    final question = find.text('Bagaimana cara mengambil pesanan?');
    final answer = find.textContaining('Aplikasi tidak menyediakan pengiriman');
    expect(answer, findsNothing);
    await _tap(tester, question);
    expect(answer, findsOneWidget);
    await _tap(tester, question);
    expect(answer, findsNothing);
    await tester.pageBack();
    await _settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home search filters Explore by name, seller and category',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await _food(tester, 'Unique bread', seller: 'North fixture');
    await _food(tester, 'Unique apple',
        category: 'Buah', seller: 'South fixture');
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.text('Cari makanan di sekitarmu'));
    expect(find.byType(ExploreScreen), findsOneWidget);
    await _enterHint(tester, 'Cari nama makanan atau lokasi', 'UNIQUE BREAD');
    await _settle(tester);
    expect(find.text('Unique bread'), findsOneWidget);
    expect(find.text('Unique apple'), findsNothing);
    await _enterHint(tester, 'Cari nama makanan atau lokasi', 'SOUTH FIXTURE');
    await _settle(tester);
    expect(find.text('Unique apple'), findsOneWidget);
    expect(find.text('Unique bread'), findsNothing);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Roti'));
    expect(find.text('Makanan tidak ditemukan.'), findsOneWidget);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Semua'));
    expect(find.text('Unique apple'), findsOneWidget);
    await _enterHint(
        tester, 'Cari nama makanan atau lokasi', 'no-such-fixture');
    await _settle(tester);
    expect(find.text('Makanan tidak ditemukan.'), findsOneWidget);
    await _enterHint(tester, 'Cari nama makanan atau lokasi', '');
    await _settle(tester);
    expect(find.text('Makanan tidak ditemukan.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Auth local forms omit Google and forgot password actions',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: LoginScreen(onLoginSuccess: getHomeByRole)));
    await _settle(tester);
    final unsupported = find.textContaining(
        RegExp(r'google|lupa|forgot', caseSensitive: false),
        skipOffstage: false);
    expect(unsupported, findsNothing);
    await _tap(tester, find.text('Masuk'));
    expect(find.text('Email dan kata sandi wajib diisi.'), findsOneWidget);
    await _enterHint(tester, 'Masukkan kata sandi', 'local-password');
    expect(tester.widget<TextField>(_hint('Masukkan kata sandi')).obscureText,
        isTrue);
    await _tap(tester, find.byTooltip('Lihat kata sandi'));
    expect(tester.widget<TextField>(_hint('Masukkan kata sandi')).obscureText,
        isFalse);
    await _tap(tester, find.byTooltip('Sembunyikan kata sandi'));
    expect(tester.widget<TextField>(_hint('Masukkan kata sandi')).obscureText,
        isTrue);
    await _tap(tester, find.text('Belum punya akun? Daftar'));
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(unsupported, findsNothing);
    await _tap(tester, find.text('Sudah memiliki akun? Masuk'));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await _read(tester, _db.getSessionUser), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('User logout cancel retains session and confirm clears session',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await _read(tester, () => _db.saveSession(userId));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Keluar dari akun'));
    await _tap(tester, find.text('Kembali'));
    expect((await _read(tester, _db.getSessionUser))!['id'], userId);
    expect(find.byType(ProfileHub), findsOneWidget);
    await _tap(tester, find.text('Keluar dari akun'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Keluar'));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(MainShell), findsNothing);
    expect(await _read(tester, _db.getSessionUser), isNull);
    expect(await _read(tester, () => _db.getUser(userId)), isNotNull);
    expect(AppPreferences.textScale.value, 1);
    expect(AppPreferences.rememberLogin.value, isTrue);
    expect(Navigator.of(tester.element(find.byType(LoginScreen))).canPop(),
        isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MainShell Activity tabs show persisted orders and donations',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final foodId = await _food(tester, 'Activity order fixture');
    await _read(
        tester,
        () =>
            _db.createTransaction(userId: userId, foodId: foodId, quantity: 1));
    await _read(
        tester,
        () => _db.createDonation(userId: userId, quantity: 2, foodData: {
              'name': 'Activity donation fixture',
              'category': 'Roti',
              'price': 0.0,
              'image': 'assets/images/bread.png',
              'location': 'Jalan Activity',
              'expiry_date':
                  DateTime.now().add(const Duration(days: 2)).toIso8601String(),
            }));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.history));
    expect(find.byType(LocalActivityPage), findsOneWidget);
    expect(find.text('Activity order fixture'), findsOneWidget);
    await _tap(tester, find.widgetWithText(Tab, 'Donasi'));
    expect(find.byType(DonationHistoryPage), findsOneWidget);
    expect(find.text('Activity donation fixture'), findsOneWidget);
    expect(find.text('Activity order fixture'), findsNothing);
    await _tap(tester, find.widgetWithText(Tab, 'Pesanan'));
    expect(find.text('Activity order fixture'), findsOneWidget);
    expect(find.text('Activity donation fixture'), findsNothing);
    await _tap(tester, find.byIcon(Icons.home_outlined));
    await _tap(tester, find.byIcon(Icons.history));
    expect(find.text('Activity order fixture'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Admin OrderHistory completes pending order without restoring stock',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final foodId = await _food(tester, 'Admin completion fixture', stock: 2);
    final orderId = await _read(
        tester,
        () =>
            _db.createTransaction(userId: userId, foodId: foodId, quantity: 2));
    final adminId = await _read(tester, () async {
      final database = await _db.database;
      return (await database
              .query('users', where: 'role = ?', whereArgs: ['admin']))
          .single['id'] as int;
    });
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: OrderHistoryPage(userId: adminId, admin: true)));
    await _settle(tester);
    expect(find.text('Admin completion fixture'), findsOneWidget);
    await _tap(tester, find.text('Selesaikan'));
    await _tap(tester, find.text('Kembali'));
    expect((await _read(tester, () => _db.getTransactions(userId))).single,
        containsPair('status', 'pending'));
    await _tap(tester, find.text('Selesaikan'));
    await _tap(tester, find.text('Selesaikan pesanan'));
    final orders = await _read(tester, () => _db.getTransactions(userId));
    expect(
        orders.single,
        allOf(
            containsPair('id', orderId), containsPair('status', 'completed')));
    final foods = await _read(tester, _db.getAllFoods);
    expect(foods.singleWhere((row) => row['id'] == foodId),
        allOf(containsPair('stock', 0), containsPair('status', 'sold_out')));
    expect(find.text('Selesaikan'), findsNothing);
    expect(find.text('Batalkan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Invalid profile fields and duplicate email leave stored user unchanged',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final otherId = await _read(tester, () async {
      final database = await _db.database;
      return database.insert('users', {
        'name': 'Other User',
        'email': 'taken@example.test',
        'phone': '',
        'password_hash': 'fixture-only',
        'role': 'user',
        'created_at': DateTime.now().toIso8601String(),
      });
    });
    final otherBefore = await _read(tester, () => _db.getUser(otherId));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.person_outline));
    await _tap(tester, find.text('Ubah profil'));
    await _enter(tester, 'Nama lengkap', '');
    await _enter(tester, 'Email', 'invalid-email');
    await _enter(tester, 'Telepon (opsional)', 'abc');
    await _tap(tester, find.text('Simpan perubahan'));
    expect(find.text('Kolom ini wajib diisi.'), findsOneWidget);
    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(find.text('Masukkan nomor telepon yang valid.'), findsOneWidget);
    expect(await _read(tester, () => _db.getUser(userId)), user);
    await _enter(tester, 'Nama lengkap', 'Must not save');
    await _enter(tester, 'Email', ' TAKEN@EXAMPLE.TEST ');
    await _enter(tester, 'Telepon (opsional)', '089999999999');
    await _tap(tester, find.text('Simpan perubahan'));
    expect(find.textContaining('Email sudah digunakan.'), findsOneWidget);
    expect(await _read(tester, () => _db.getUser(userId)), user);
    expect(await _read(tester, () => _db.getUser(otherId)), otherBefore);
    await tester.pageBack();
    await _settle(tester);
    expect(find.text('Feature Tester'), findsOneWidget);
    expect(find.text('features@example.test'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Donate saved address shortcut opens address editor when empty',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.volunteer_activism_outlined));
    await _tap(tester, find.text('Gunakan alamat tersimpan'));
    expect(find.byType(AddressesPage), findsOneWidget);
    expect(find.textContaining('Belum ada alamat tersimpan.'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    expect(find.byType(DonateScreen), findsOneWidget);
    expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Donate photo picker cancel, failure, preview and edit',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    final calls = <MethodCall>[];
    _mockPhoto(tester, (call) async {
      calls.add(call);
      if (calls.length == 1) return null;
      if (calls.length == 2) throw PlatformException(code: 'photo-denied');
      return p.absolute('assets', 'images', 'bread.png');
    });
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.volunteer_activism_outlined));
    await _tap(tester, find.text('Unggah foto makanan'));
    expect(find.text('Unggah foto makanan'), findsOneWidget);
    await _tap(tester, find.text('Unggah foto makanan'));
    expect(find.textContaining('Gagal memilih gambar:'), findsOneWidget);
    await _tap(tester, find.text('Unggah foto makanan'));
    expect(find.text('Unggah foto makanan'), findsNothing);
    expect(
        find.byWidgetPredicate(
            (widget) => widget is Image && widget.image is MemoryImage),
        findsOneWidget);
    await _tap(tester, find.byIcon(Icons.edit));
    expect(calls, hasLength(4));
    for (final call in calls) {
      expect(call.method, 'pickImage');
      expect(
          call.arguments,
          allOf(containsPair('source', 1), containsPair('imageQuality', 75),
              containsPair('maxWidth', 1200.0)));
    }
    expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Donate validates required fields and portions then publishes selected category and address',
      (tester) async {
    _phoneSize(tester, const Size(1080, 2400), 2.5);
    await _read(
        tester,
        () => _db.saveAddress(
            userId: userId,
            label: 'Pickup fixture',
            address: 'Jalan Saved 42',
            isDefault: true));
    _mockPhoto(
        tester, (_) async => p.absolute('assets', 'images', 'bread.png'));
    await tester.pumpWidget(ReFoodApp(initialUser: user));
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.volunteer_activism_outlined));
    await _publish(tester);
    expect(find.text('Lengkapi data donasi dan pilih foto makanan.'),
        findsOneWidget);
    expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
    await _tap(tester, find.byType(DropdownButtonFormField<String>));
    await _tap(tester, find.text('Buah').last);
    await _tap(tester, find.text('Gunakan alamat tersimpan'));
    expect(find.text('Pilih alamat'), findsOneWidget);
    await _tap(tester, find.text('Pickup fixture · Jalan Saved 42'));
    expect(tester.widget<TextField>(_hint('Masukkan alamat')).controller!.text,
        'Jalan Saved 42');
    await _tap(tester, find.text('Unggah foto makanan'));
    await _enterHint(tester, 'Contoh: Nasi kotak', ' Donation from UI ');
    await _enterHint(tester, 'Contoh: 10 porsi', '0');
    await _enterHint(tester, 'Informasi tambahan (opsional)', ' Fresh fruit ');
    await _publish(tester);
    expect(find.text('Lengkapi data donasi dan pilih foto makanan.'),
        findsOneWidget);
    expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
    await _tap(tester, find.text('Pilih tanggal'));
    await _tap(tester, find.text('OK'));
    for (final invalid in ['0', '-1', 'abc']) {
      await _enterHint(tester, 'Contoh: 10 porsi', invalid);
      await _publish(tester);
      expect(find.text('Jumlah porsi harus berupa angka lebih dari 0.'),
          findsOneWidget);
      expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
    }
    await _enterHint(tester, 'Contoh: 10 porsi', '4');
    for (final field in [
      (hint: 'Contoh: Nasi kotak', value: ' Donation from UI '),
      (hint: 'Masukkan alamat', value: 'Jalan Saved 42'),
      (hint: 'Contoh: 10 porsi', value: '4'),
    ]) {
      await _enterHint(tester, field.hint, '');
      await _publish(tester);
      expect(find.text('Lengkapi data donasi dan pilih foto makanan.'),
          findsOneWidget);
      expect(await _read(tester, () => _db.getDonations(userId)), isEmpty);
      await _enterHint(tester, field.hint, field.value);
    }
    await _publish(tester);
    final donations = await _read(tester, () => _db.getDonations(userId));
    expect(donations, hasLength(1));
    expect(
        donations.single,
        allOf(
            containsPair('food_name', 'Donation from UI'),
            containsPair('quantity', 4),
            containsPair('status', 'pending'),
            containsPair('food_location', 'Jalan Saved 42'),
            containsPair('food_description', 'Fresh fruit')));
    final foods = await _read(tester, _db.getAllFoods);
    final food =
        foods.singleWhere((row) => row['id'] == donations.single['food_id']);
    expect(
        food,
        allOf(containsPair('category', 'Buah'), containsPair('stock', 4),
            containsPair('status', 'pending'), containsPair('price', 0.0)));
    expect(food['image'], startsWith('base64:'));
    expect(
        DateTime.parse(food['expiry_date'] as String).day, DateTime.now().day);
    await tester.ensureVisible(find.text('Unggah foto makanan'));
    expect(find.text('Unggah foto makanan'), findsOneWidget);
    for (final hint in [
      'Contoh: Nasi kotak',
      'Contoh: 10 porsi',
      'Masukkan alamat',
      'Informasi tambahan (opsional)'
    ]) {
      expect(tester.widget<TextField>(_hint(hint)).controller!.text, isEmpty);
    }
    expect(find.text('Pilih tanggal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
