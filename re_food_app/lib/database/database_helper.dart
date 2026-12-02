import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;
  static Future<Database>? _openingDatabase;

  /// Override before opening, then close before changing paths.
  static String? databasePathOverride;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database?.isOpen == true) return _database!;
    final opening = _openingDatabase ??= _initDatabase();
    try {
      _database = await opening;
      return _database!;
    } finally {
      if (identical(_openingDatabase, opening)) _openingDatabase = null;
    }
  }

  Future<Database> _initDatabase() async {
    final path =
        databasePathOverride ?? join(await getDatabasesPath(), 'refood.db');

    final db = await openDatabase(
      path,
      version: 4,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );

    try {
      await _ensureAdminAccount(db);
      return db;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  // Membuat seluruh tabel database.
  Future<void> _createDatabase(
    Database db,
    int version,
  ) async {
    await db.execute('''
  CREATE TABLE users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    phone TEXT,
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'user',
    created_at TEXT NOT NULL
  )
''');

    await db.execute('''
      CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        category TEXT,
        price REAL NOT NULL DEFAULT 0,
        image TEXT,
        seller TEXT,
        distance TEXT,
        location TEXT,
        expiry_date TEXT,
        stock INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'available',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE donations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users(id),
        FOREIGN KEY (food_id) REFERENCES foods(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        total_price REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users(id),
        FOREIGN KEY (food_id) REFERENCES foods(id)
      )
    ''');

    await _createV4Schema(db);
    await _seedFoods(db);
  }

  // Migrasi database versi sebelumnya.
  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE users ADD COLUMN password_hash TEXT NOT NULL DEFAULT ''",
      );

      await db.execute(
        "ALTER TABLE foods ADD COLUMN seller TEXT",
      );

      await db.execute(
        "ALTER TABLE foods ADD COLUMN distance TEXT",
      );

      await db.execute(
        "ALTER TABLE foods ADD COLUMN location TEXT",
      );

      await db.execute(
        "ALTER TABLE foods ADD COLUMN expiry_date TEXT",
      );

      await _seedFoods(db);
    }

    if (oldVersion < 3) {
      await db.execute('''
      ALTER TABLE users
      ADD COLUMN role TEXT NOT NULL DEFAULT 'user'
    ''');
    }
    if (oldVersion < 4) {
      await _createV4Schema(db);
      await db.execute('''
        UPDATE transactions SET
          food_name_snapshot = (SELECT name FROM foods WHERE id = food_id),
          food_image_snapshot = COALESCE((SELECT image FROM foods WHERE id = food_id), ''),
          food_seller_snapshot = COALESCE((SELECT seller FROM foods WHERE id = food_id), ''),
          food_location_snapshot = COALESCE((SELECT location FROM foods WHERE id = food_id), '')
      ''');
    }
  }

  Future<void> _createV4Schema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE addresses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id),
        label TEXT NOT NULL,
        address TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1))
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX addresses_one_default
      ON addresses(user_id) WHERE is_default = 1
    ''');
    await db.execute('''
      CREATE TABLE user_settings (
        user_id INTEGER PRIMARY KEY REFERENCES users(id),
        remember_login INTEGER NOT NULL DEFAULT 1 CHECK (remember_login IN (0, 1)),
        text_scale REAL NOT NULL DEFAULT 1 CHECK (text_scale > 0)
      )
    ''');
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
    for (final column in [
      'food_name_snapshot',
      'food_image_snapshot',
      'food_seller_snapshot',
      'food_location_snapshot',
    ]) {
      await db.execute('ALTER TABLE transactions ADD COLUMN $column TEXT');
    }
  }

  // Data makanan awal untuk pengujian aplikasi.
  Future<void> _seedFoods(DatabaseExecutor db) async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM foods',
    );

    final total = Sqflite.firstIntValue(result) ?? 0;

    if (total > 0) return;

    final now = DateTime.now().toIso8601String();

    final initialFoods = [
      {
        'name': 'Makan Siap Saji',
        'seller': 'Dapur Berbagi',
        'description': 'Menu makan siang rumahan yang disiapkan hari ini.',
        'category': 'Siap saji',
        'price': 15000.0,
        'image': 'assets/images/meal.png',
        'distance': '1,2 km',
        'location': 'Jakarta Selatan',
        'stock': 5,
        'status': 'available',
        'created_at': now,
      },
      {
        'name': 'Sayuran Segar',
        'seller': 'Kebun Lokal',
        'description': 'Sayuran segar pilihan yang masih dalam kondisi baik.',
        'category': 'Sayur',
        'price': 10000.0,
        'image': 'assets/images/vegetables.png',
        'distance': '2 km',
        'location': 'Jakarta Selatan',
        'stock': 10,
        'status': 'available',
        'created_at': now,
      },
      {
        'name': 'Roti Gandum',
        'seller': 'Roti Pagi',
        'description': 'Roti gandum yang masih layak dikonsumsi.',
        'category': 'Roti',
        'price': 8000.0,
        'image': 'assets/images/bread.png',
        'distance': '800 m',
        'location': 'Jakarta Selatan',
        'stock': 8,
        'status': 'available',
        'created_at': now,
      },
      {
        'name': 'Buah Potong',
        'seller': 'Fresh Corner',
        'description': 'Aneka buah segar yang sudah dipotong dan dikemas.',
        'category': 'Buah',
        'price': 10000.0,
        'image': 'assets/images/fruit.png',
        'distance': '1,5 km',
        'location': 'Jakarta Selatan',
        'stock': 6,
        'status': 'available',
        'created_at': now,
      },
    ];

    for (final food in initialFoods) {
      await db.insert('foods', food);
    }
  }

  // Hash kata sandi menggunakan PBKDF2-HMAC-SHA256.
  String _hashPassword(String password, String salt) {
    final passwordBytes = utf8.encode(password);
    final saltBytes = base64Decode(salt);

    const iterations = 120000;
    const blockLength = 32;

    final hmac = Hmac(sha256, passwordBytes);

    final firstBlock = <int>[
      ...saltBytes,
      0,
      0,
      0,
      1,
    ];

    var u = hmac.convert(firstBlock).bytes;
    final output = List<int>.from(u);

    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;

      for (var j = 0; j < blockLength; j++) {
        output[j] ^= u[j];
      }
    }

    return base64Encode(output);
  }

  // Membuat akun admin default untuk prototipe lokal.
  Future<void> _ensureAdminAccount(Database db) async {
    const adminEmail = 'admin45@gmail.com';
    const adminPassword = 'admin456';

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [adminEmail],
      limit: 1,
    );

    // Jika akun admin sudah tersedia, pastikan role-nya admin.
    if (result.isNotEmpty) {
      await db.update(
        'users',
        {'role': 'admin'},
        where: 'email = ?',
        whereArgs: [adminEmail],
      );

      return;
    }

    // Membuat salt dan hash password.
    final saltBytes = List<int>.generate(
      16,
      (_) => Random.secure().nextInt(256),
    );

    final salt = base64Encode(saltBytes);
    final hash = _hashPassword(adminPassword, salt);

    await db.insert('users', {
      'name': 'Administrator',
      'email': adminEmail,
      'phone': '',
      'password_hash': '$salt:$hash',
      'role': 'admin',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // Registrasi pengguna.
  Future<int> registerUser({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final db = await database;

    final normalizedEmail = email.trim().toLowerCase();

    final saltBytes = List<int>.generate(
      16,
      (_) => Random.secure().nextInt(256),
    );

    final salt = base64Encode(saltBytes);
    final hash = _hashPassword(password, salt);

    return db.insert(
      'users',
      {
        'name': name.trim(),
        'email': normalizedEmail,
        'phone': phone.trim(),
        'password_hash': '$salt:$hash',
        'role': 'user',
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // Login pengguna.
  Future<Map<String, dynamic>?> loginUser({
    required String email,
    required String password,
  }) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    if (result.isEmpty) return null;

    final user = result.first;
    final storedHash = user['password_hash'] as String;

    final parts = storedHash.split(':');

    if (parts.length != 2) return null;

    final calculatedHash = _hashPassword(
      password,
      parts[0],
    );

    if (calculatedHash != parts[1]) return null;

    final safeUser = Map<String, dynamic>.from(user);
    safeUser.remove('password_hash');

    return safeUser;
  }

  // Mengambil seluruh akun pengguna tanpa password hash.
  Future<List<Map<String, dynamic>>> getUsers() async {
    final db = await database;

    return db.query(
      'users',
      columns: [
        'id',
        'name',
        'email',
        'phone',
        'role',
        'created_at',
      ],
      where: "role = ?",
      whereArgs: ['user'],
      orderBy: 'id DESC',
    );
  }

  Future<Map<String, dynamic>?> getUser(int userId) async {
    final db = await database;
    return _getUser(db, userId);
  }

  Future<Map<String, dynamic>?> _getUser(
    DatabaseExecutor db,
    int userId,
  ) async {
    final rows = await db.query(
      'users',
      columns: ['id', 'name', 'email', 'phone', 'role', 'created_at'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>> updateProfile({
    required int userId,
    required String name,
    required String email,
    required String phone,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (name.trim().isEmpty || normalizedEmail.isEmpty) {
      throw ArgumentError('Nama dan email wajib diisi.');
    }
    final db = await database;
    return db.transaction((txn) async {
      final duplicates = await txn.query(
        'users',
        columns: ['id'],
        where: 'LOWER(TRIM(email)) = ? AND id != ?',
        whereArgs: [normalizedEmail, userId],
        limit: 1,
      );
      if (duplicates.isNotEmpty) {
        throw StateError('Email sudah digunakan.');
      }
      final count = await txn.update(
        'users',
        {'name': name.trim(), 'email': normalizedEmail, 'phone': phone.trim()},
        where: 'id = ?',
        whereArgs: [userId],
      );
      if (count != 1) throw StateError('Pengguna tidak ditemukan.');
      return (await _getUser(txn, userId))!;
    });
  }

  Future<List<Map<String, dynamic>>> getAddresses(int userId) async {
    final db = await database;
    return db.query('addresses',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'is_default DESC, id ASC');
  }

  Future<int> saveAddress({
    required int userId,
    int? id,
    required String label,
    required String address,
    bool isDefault = false,
  }) async {
    if (label.trim().isEmpty || address.trim().isEmpty) {
      throw ArgumentError('Label dan alamat wajib diisi.');
    }
    final db = await database;
    return db.transaction((txn) async {
      if (id != null) await _ownedRecord(txn, 'addresses', id, userId);
      if (isDefault) {
        await txn.update('addresses', {'is_default': 0},
            where: 'user_id = ?', whereArgs: [userId]);
      }
      final values = {
        'user_id': userId,
        'label': label.trim(),
        'address': address.trim(),
        'is_default': isDefault ? 1 : 0,
      };
      final int savedId;
      if (id == null) {
        savedId = await txn.insert('addresses', values);
      } else {
        await txn.update('addresses', values,
            where: 'id = ? AND user_id = ?', whereArgs: [id, userId]);
        savedId = id;
      }
      await _ensureDefaultAddress(txn, userId);
      return savedId;
    });
  }

  Future<void> _ensureDefaultAddress(DatabaseExecutor db, int userId) async {
    final rows = await db.query('addresses',
        columns: ['id', 'is_default'],
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'is_default DESC, id ASC',
        limit: 1);
    if (rows.isNotEmpty && rows.first['is_default'] != 1) {
      await db.update('addresses', {'is_default': 1},
          where: 'id = ?', whereArgs: [rows.first['id']]);
    }
  }

  Future<void> deleteAddress({required int userId, required int id}) async {
    final db = await database;
    await db.transaction((txn) async {
      await _ownedRecord(txn, 'addresses', id, userId);
      await txn.delete('addresses',
          where: 'id = ? AND user_id = ?', whereArgs: [id, userId]);
      await _ensureDefaultAddress(txn, userId);
    });
  }

  Future<void> setDefaultAddress({required int userId, required int id}) async {
    final db = await database;
    await db.transaction((txn) async {
      await _ownedRecord(txn, 'addresses', id, userId);
      await txn.update('addresses', {'is_default': 0},
          where: 'user_id = ?', whereArgs: [userId]);
      await txn.update('addresses', {'is_default': 1},
          where: 'id = ? AND user_id = ?', whereArgs: [id, userId]);
    });
  }

  Future<Map<String, dynamic>> getUserSettings(int userId) async {
    final db = await database;
    if (await _getUser(db, userId) == null) {
      throw StateError('Pengguna tidak ditemukan.');
    }
    final rows = await db.query('user_settings',
        where: 'user_id = ?', whereArgs: [userId], limit: 1);
    return rows.isEmpty
        ? {'user_id': userId, 'remember_login': 1, 'text_scale': 1.0}
        : Map<String, dynamic>.from(rows.first);
  }

  Future<void> updateUserSettings({
    required int userId,
    required bool rememberLogin,
    required double textScale,
  }) async {
    if (!textScale.isFinite || textScale <= 0) {
      throw ArgumentError('Ukuran teks tidak valid.');
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.rawInsert('''
        INSERT INTO user_settings(user_id, remember_login, text_scale)
        VALUES (?, ?, ?)
        ON CONFLICT(user_id) DO UPDATE SET
          remember_login = excluded.remember_login, text_scale = excluded.text_scale
      ''', [userId, rememberLogin ? 1 : 0, textScale]);
      if (!rememberLogin) {
        await txn.delete('app_settings',
            where: 'key = ? AND value = ?',
            whereArgs: ['session_user_id', userId.toString()]);
      }
    });
  }

  Future<void> saveSession(int userId) async {
    final db = await database;
    await db.transaction((txn) async {
      if (await _getUser(txn, userId) == null) {
        throw StateError('Pengguna tidak ditemukan.');
      }
      final settings = await txn.query('user_settings',
          where: 'user_id = ?', whereArgs: [userId], limit: 1);
      if (settings.isNotEmpty && settings.first['remember_login'] == 0) {
        await txn.delete('app_settings',
            where: 'key = ?', whereArgs: ['session_user_id']);
        return;
      }
      await txn.insert('app_settings',
          {'key': 'session_user_id', 'value': userId.toString()},
          conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<Map<String, dynamic>?> getSessionUser() async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT app_settings.value FROM app_settings
        INNER JOIN users ON users.id = CAST(app_settings.value AS INTEGER)
        LEFT JOIN user_settings ON user_settings.user_id = users.id
        WHERE app_settings.key = 'session_user_id'
          AND COALESCE(user_settings.remember_login, 1) = 1
      ''');
      if (rows.isEmpty) return null;
      final userId = int.tryParse(rows.first['value'].toString());
      return userId == null ? null : _getUser(txn, userId);
    });
  }

  Future<void> clearSession() async {
    final db = await database;
    await db.delete('app_settings',
        where: 'key = ?', whereArgs: ['session_user_id']);
  }

  Future<Map<String, dynamic>> _ownedRecord(
    DatabaseExecutor db,
    String table,
    int id,
    int userId,
  ) async {
    final rows = await db.query(table,
        where: 'id = ? AND user_id = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) {
      throw StateError('Data tidak ditemukan atau bukan milik pengguna.');
    }
    return rows.first;
  }

  // Mengambil seluruh makanan untuk Admin.
  Future<List<Map<String, dynamic>>> getAdminFoods() async {
    return getAllFoods();
  }

  // Mengambil seluruh transaksi untuk Admin.
  Future<List<Map<String, dynamic>>> getAdminTransactions() async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      transactions.*,
      users.name AS user_name,
      users.email AS user_email,
      COALESCE(transactions.food_name_snapshot, foods.name) AS food_name,
      COALESCE(transactions.food_image_snapshot, foods.image) AS food_image,
      COALESCE(transactions.food_seller_snapshot, foods.seller) AS food_seller,
      COALESCE(transactions.food_location_snapshot, foods.location) AS food_location
    FROM transactions
    INNER JOIN users ON users.id = transactions.user_id
    LEFT JOIN foods ON foods.id = transactions.food_id
    ORDER BY transactions.id DESC
  ''');
  }

  // Mengambil seluruh donasi untuk Admin.
  Future<List<Map<String, dynamic>>> getAdminDonations() async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      donations.*,
      users.name AS user_name,
      users.email AS user_email,
      foods.name AS food_name,
      foods.image AS food_image,
      foods.location AS food_location
    FROM donations
    LEFT JOIN users ON users.id = donations.user_id
    LEFT JOIN foods ON foods.id = donations.food_id
    ORDER BY donations.id DESC
  ''');
  }

// Menyetujui atau menolak donasi oleh Admin.
  Future<void> updateDonationStatus({
    required int donationId,
    required String status,
  }) async {
    if (!['approved', 'rejected'].contains(status)) {
      throw ArgumentError('Status donasi tidak valid.');
    }

    final db = await database;

    await db.transaction((txn) async {
      final donations = await txn.query(
        'donations',
        where: 'id = ?',
        whereArgs: [donationId],
        limit: 1,
      );

      if (donations.isEmpty) {
        throw Exception('Data donasi tidak ditemukan.');
      }

      final donation = donations.first;

      if (donation['status'] != 'pending') {
        throw Exception('Donasi sudah diproses sebelumnya.');
      }

      final foodId = donation['food_id'] as int;

      if (status == 'approved') {
        final foods = await txn.query('foods',
            where: 'id = ?', whereArgs: [foodId], limit: 1);
        if (foods.isEmpty ||
            foods.first['status'] == 'archived' ||
            foods.first['stock'] is! int ||
            (foods.first['stock'] as int) <= 0 ||
            !_isUnexpired(foods.first['expiry_date'], required: true)) {
          throw StateError('Makanan sudah kedaluwarsa atau tidak tersedia.');
        }
      }

      // Memperbarui status donasi.
      await txn.update(
        'donations',
        {'status': status},
        where: 'id = ?',
        whereArgs: [donationId],
      );

      // Memperbarui status makanan.
      await txn.rawUpdate('''
        UPDATE foods SET status = CASE WHEN status = 'archived' THEN status
          ELSE ? END WHERE id = ?
      ''', [status == 'approved' ? 'available' : 'unavailable', foodId]);
    });
  }

// Mengambil statistik untuk Dashboard Admin.
  Future<Map<String, int>> getAdminStatistics() async {
    final db = await database;

    final users = await db.rawQuery(
      "SELECT COUNT(*) AS total FROM users WHERE role = 'user'",
    );

    final foods = await db.rawQuery(
      "SELECT COUNT(*) AS total FROM foods",
    );

    final transactions = await db.rawQuery(
      "SELECT COUNT(*) AS total FROM transactions",
    );

    final donations = await db.rawQuery(
      "SELECT COUNT(*) AS total FROM donations",
    );

    return {
      'users': Sqflite.firstIntValue(users) ?? 0,
      'foods': Sqflite.firstIntValue(foods) ?? 0,
      'transactions': Sqflite.firstIntValue(transactions) ?? 0,
      'donations': Sqflite.firstIntValue(donations) ?? 0,
    };
  }

  // Mengambil seluruh makanan.
  Future<List<Map<String, dynamic>>> getFoods() async {
    final db = await database;

    final foods = await db.query(
      'foods',
      where: "status = 'available' AND stock > 0",
      orderBy: 'id DESC',
    );
    return foods.where((food) => _isUnexpired(food['expiry_date'])).toList();
  }

  bool _isUnexpired(Object? expiry, {bool required = false}) {
    final value = expiry?.toString().trim() ?? '';
    if (value.isEmpty) return !required;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return false;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}(?:$|T| )').hasMatch(value)) {
      final dateValue = value.substring(0, 10);
      final dateParts = dateValue.split('-').map(int.parse).toList();
      final date = DateTime(dateParts[0], dateParts[1], dateParts[2]);
      final canonical = '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      if (canonical != dateValue) return false;
      return DateTime.now()
          .isBefore(DateTime(date.year, date.month, date.day + 1));
    }
    return parsed.isAfter(DateTime.now());
  }

  void _validateDonation(Map<String, dynamic> foodData, int quantity) {
    if (quantity <= 0) throw ArgumentError('Jumlah donasi harus positif.');
    if (!_isUnexpired(foodData['expiry_date'], required: true)) {
      throw ArgumentError('Tanggal kedaluwarsa donasi tidak valid.');
    }
  }

  Map<String, dynamic> _donationFood(Map<String, dynamic> data) {
    const fields = [
      'name',
      'description',
      'category',
      'price',
      'image',
      'seller',
      'distance',
      'location',
      'expiry_date'
    ];
    return {
      for (final field in fields)
        if (data.containsKey(field)) field: data[field]
    };
  }

  // Mengambil seluruh makanan untuk halaman Admin,
  // termasuk makanan yang sudah habis atau tidak tersedia.
  Future<List<Map<String, dynamic>>> getAllFoods() async {
    final db = await database;

    return db.rawQuery('''
      SELECT foods.*, donations.id AS donation_id,
        donations.status AS donation_status
      FROM foods
      LEFT JOIN donations ON donations.id = (
        SELECT MAX(id) FROM donations WHERE food_id = foods.id
      )
      ORDER BY foods.id DESC
    ''');
  }

  // Menambahkan makanan.
  Future<int> insertFood(
    Map<String, dynamic> data,
  ) async {
    final db = await database;

    final food = Map<String, dynamic>.from(data);

    food['created_at'] ??= DateTime.now().toIso8601String();

    return db.insert(
      'foods',
      food,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // Memperbarui makanan.
  Future<int> updateFood(
    int id,
    Map<String, dynamic> data,
  ) async {
    final db = await database;
    final values = Map<String, dynamic>.from(data);

    return db.transaction((txn) async {
      final foods =
          await txn.query('foods', where: 'id = ?', whereArgs: [id], limit: 1);
      if (foods.isEmpty) return 0;
      final food = foods.first;
      final stock =
          values.containsKey('stock') ? values['stock'] : food['stock'];
      final status =
          values.containsKey('status') ? values['status'] : food['status'];
      if (stock is! int || stock < 0) {
        throw ArgumentError('Stok makanan harus bilangan bulat nonnegatif.');
      }
      if (!['available', 'unavailable', 'sold_out', 'pending', 'archived']
          .contains(status)) {
        throw ArgumentError('Status makanan tidak valid.');
      }
      if (food['status'] == 'archived' && status != 'archived') {
        throw StateError('Makanan sudah diarsipkan.');
      }
      final donations =
          await txn.query('donations', where: 'food_id = ?', whereArgs: [id]);
      final pending = donations.where((row) => row['status'] == 'pending');
      if (status == 'pending' &&
          pending.isEmpty &&
          (donations.isNotEmpty || food['status'] != 'pending')) {
        throw StateError(
            'Status pending hanya untuk donasi yang belum diproses.');
      }
      for (final donation in donations) {
        final donationStatus = donation['status'];
        if ((donationStatus == 'pending' &&
                !['pending', 'archived'].contains(status)) ||
            (donationStatus != 'pending' &&
                donationStatus != 'approved' &&
                !['unavailable', 'archived'].contains(status))) {
          throw StateError(
              'Setujui donasi melalui halaman Donasi sebelum menampilkan makanan.');
        }
      }
      if (pending.isNotEmpty && stock == 0) {
        throw ArgumentError('Jumlah donasi harus positif.');
      }
      if (status == 'sold_out' && stock > 0) {
        throw ArgumentError('Status habis hanya untuk stok nol.');
      }
      if (status == 'available' && stock == 0) {
        values['status'] = 'sold_out';
      }
      final changed =
          await txn.update('foods', values, where: 'id = ?', whereArgs: [id]);
      if (values.containsKey('stock') && pending.isNotEmpty) {
        await txn.update('donations', {'quantity': stock},
            where: 'food_id = ? AND status = ?', whereArgs: [id, 'pending']);
      }
      return changed;
    });
  }

  // Menghapus makanan.
  Future<int> deleteFood(int id) async {
    final db = await database;

    return db.transaction((txn) async {
      final references = await txn.rawQuery('''
        SELECT id FROM transactions WHERE food_id = ?
        UNION ALL SELECT id FROM donations WHERE food_id = ? LIMIT 1
      ''', [id, id]);
      if (references.isNotEmpty) {
        return txn.update('foods', {'status': 'archived'},
            where: 'id = ?', whereArgs: [id]);
      }
      return txn.delete('foods', where: 'id = ?', whereArgs: [id]);
    });
  }

// Menyimpan makanan sekaligus mencatat donasi.
  Future<int> createDonation({
    required int userId,
    required Map<String, dynamic> foodData,
    required int quantity,
  }) async {
    _validateDonation(foodData, quantity);
    final db = await database;
    final food = _donationFood(foodData);

    return db.transaction((txn) async {
      food['stock'] = quantity;
      food['created_at'] = DateTime.now().toIso8601String();

      // Makanan menunggu persetujuan admin.
      food['status'] = 'pending';

      final foodId = await txn.insert('foods', food);

      return txn.insert('donations', {
        'user_id': userId,
        'food_id': foodId,
        'quantity': quantity,
        'status': 'pending',
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> updatePendingDonation({
    required int donationId,
    required int userId,
    required Map<String, dynamic> foodData,
    required int quantity,
  }) async {
    _validateDonation(foodData, quantity);
    final db = await database;
    final food = _donationFood(foodData);
    await db.transaction((txn) async {
      final donation = await _ownedRecord(txn, 'donations', donationId, userId);
      if (donation['status'] != 'pending') {
        throw StateError('Hanya donasi pending yang dapat diubah.');
      }
      final foods = await txn.query('foods',
          where: 'id = ?', whereArgs: [donation['food_id']], limit: 1);
      if (foods.isEmpty || foods.first['status'] == 'archived') {
        throw StateError('Makanan tidak tersedia.');
      }
      await txn.update(
          'foods', {...food, 'stock': quantity, 'status': 'pending'},
          where: 'id = ?', whereArgs: [donation['food_id']]);
      await txn.update('donations', {'quantity': quantity},
          where: 'id = ? AND status = ?', whereArgs: [donationId, 'pending']);
    });
  }

  Future<void> cancelDonation(
      {required int donationId, required int userId}) async {
    final db = await database;
    await db.transaction((txn) async {
      final donation = await _ownedRecord(txn, 'donations', donationId, userId);
      if (donation['status'] != 'pending') {
        throw StateError('Hanya donasi pending yang dapat dibatalkan.');
      }
      await txn.update('donations', {'status': 'cancelled'},
          where: 'id = ? AND status = ?', whereArgs: [donationId, 'pending']);
      await txn.rawUpdate('''
        UPDATE foods SET status = CASE WHEN status = 'archived' THEN status
          ELSE 'unavailable' END WHERE id = ?
      ''', [donation['food_id']]);
    });
  }

  // Mengambil riwayat donasi pengguna.
  Future<List<Map<String, dynamic>>> getDonations(
    int userId,
  ) async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      donations.*,
      foods.name AS food_name,
      foods.image AS food_image,
      foods.seller AS food_seller,
      foods.location AS food_location,
      foods.expiry_date AS food_expiry_date,
      foods.category AS category,
      foods.description AS description,
      foods.expiry_date AS expiry_date,
      foods.location AS location,
      foods.category AS food_category,
      foods.description AS food_description
    FROM donations
    INNER JOIN foods ON foods.id = donations.food_id
    WHERE donations.user_id = ?
    ORDER BY donations.id DESC
  ''', [userId]);
  }

  // Membuat transaksi pemesanan.
  Future<int> createTransaction({
    required int userId,
    required int foodId,
    required int quantity,
  }) async {
    final db = await database;

    return db.transaction((txn) async {
      final foods = await txn.query(
        'foods',
        where: 'id = ? AND status = ?',
        whereArgs: [foodId, 'available'],
        limit: 1,
      );

      if (foods.isEmpty) {
        throw Exception('Makanan tidak tersedia.');
      }

      final food = foods.first;
      final stock = food['stock'] as int;
      final price = (food['price'] as num).toDouble();

      if (!_isUnexpired(food['expiry_date'])) {
        throw StateError('Makanan sudah kedaluwarsa.');
      }

      if (quantity <= 0 || quantity > stock) {
        throw Exception('Jumlah makanan melebihi stok.');
      }

      final totalPrice = price * quantity;

      final transactionId = await txn.insert('transactions', {
        'user_id': userId,
        'food_id': foodId,
        'quantity': quantity,
        'total_price': totalPrice,
        'status': 'pending',
        'created_at': DateTime.now().toIso8601String(),
        'food_name_snapshot': food['name'],
        'food_image_snapshot': food['image'] ?? '',
        'food_seller_snapshot': food['seller'] ?? '',
        'food_location_snapshot': food['location'] ?? '',
      });

      final remainingStock = stock - quantity;

      await txn.update(
        'foods',
        {
          'stock': remainingStock,
          'status': remainingStock == 0 ? 'sold_out' : 'available',
        },
        where: 'id = ?',
        whereArgs: [foodId],
      );

      return transactionId;
    });
  }

  Future<void> updateTransactionStatus({
    required int transactionId,
    required String status,
    int? userId,
  }) async {
    if (!['completed', 'cancelled'].contains(status)) {
      throw ArgumentError('Status transaksi tidak valid.');
    }
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('transactions',
          where: 'id = ?', whereArgs: [transactionId], limit: 1);
      if (rows.isEmpty) throw StateError('Transaksi tidak ditemukan.');
      final record = rows.first;
      if (userId != null && record['user_id'] != userId) {
        throw StateError('Transaksi bukan milik pengguna.');
      }
      if (record['status'] != 'pending') {
        if (record['status'] == status) return;
        throw StateError('Transaksi sudah diproses sebelumnya.');
      }
      final changed = await txn.update('transactions', {'status': status},
          where: 'id = ? AND status = ?',
          whereArgs: [transactionId, 'pending']);
      if (status == 'cancelled' && changed == 1) {
        await txn.rawUpdate('''
          UPDATE foods SET stock = stock + ?,
            status = CASE WHEN status = 'sold_out' THEN 'available' ELSE status END
          WHERE id = ?
        ''', [record['quantity'], record['food_id']]);
      }
    });
  }

  // Mengambil riwayat transaksi pengguna.
  Future<List<Map<String, dynamic>>> getTransactions(
    int userId,
  ) async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      transactions.*,
      COALESCE(transactions.food_name_snapshot, foods.name) AS food_name,
      COALESCE(transactions.food_image_snapshot, foods.image) AS food_image,
      COALESCE(transactions.food_seller_snapshot, foods.seller) AS food_seller,
      COALESCE(transactions.food_location_snapshot, foods.location) AS food_location
    FROM transactions
    LEFT JOIN foods ON foods.id = transactions.food_id
    WHERE transactions.user_id = ?
    ORDER BY transactions.id DESC
  ''', [userId]);
  }

  // Memeriksa seluruh tabel database.
  Future<bool> checkDatabase() async {
    try {
      final db = await database;

      final result = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );

      final tables = result.map((row) => row['name'].toString()).toSet();

      return [
        'users',
        'foods',
        'donations',
        'transactions',
        'addresses',
        'user_settings',
        'app_settings',
      ].every(tables.contains);
    } catch (e) {
      debugPrint('Pemeriksaan database gagal: $e');
      return false;
    }
  }

  // Menutup database.
  Future<void> closeDatabase() async {
    final opening = _openingDatabase;
    if (opening != null) await opening;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
