import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'refood.db');

    final db = await openDatabase(
      path,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );

// Pastikan akun admin tersedia.
    await _ensureAdminAccount(db);

    return db;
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

  // Mengambil seluruh makanan untuk Admin.
  Future<List<Map<String, dynamic>>> getAdminFoods() async {
    final db = await database;

    return db.query(
      'foods',
      orderBy: 'id DESC',
    );
  }

  // Mengambil seluruh transaksi untuk Admin.
  Future<List<Map<String, dynamic>>> getAdminTransactions() async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      transactions.*,
      users.name AS user_name,
      users.email AS user_email,
      foods.name AS food_name,
      foods.image AS food_image
    FROM transactions
    INNER JOIN users ON users.id = transactions.user_id
    INNER JOIN foods ON foods.id = transactions.food_id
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
    INNER JOIN users ON users.id = donations.user_id
    INNER JOIN foods ON foods.id = donations.food_id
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

      // Memperbarui status donasi.
      await txn.update(
        'donations',
        {'status': status},
        where: 'id = ?',
        whereArgs: [donationId],
      );

      // Memperbarui status makanan.
      await txn.update(
        'foods',
        {
          'status': status == 'approved' ? 'available' : 'unavailable',
        },
        where: 'id = ?',
        whereArgs: [foodId],
      );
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

    return db.query(
      'foods',
      where: "status = 'available'",
      orderBy: 'id DESC',
    );
  }

  // Mengambil seluruh makanan untuk halaman Admin,
  // termasuk makanan yang sudah habis atau tidak tersedia.
  Future<List<Map<String, dynamic>>> getAllFoods() async {
    final db = await database;

    return db.query(
      'foods',
      orderBy: 'id DESC',
    );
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

    return db.update(
      'foods',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Menghapus makanan.
  Future<int> deleteFood(int id) async {
    final db = await database;

    return db.delete(
      'foods',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

// Menyimpan makanan sekaligus mencatat donasi.
  Future<int> createDonation({
    required int userId,
    required Map<String, dynamic> foodData,
    required int quantity,
  }) async {
    final db = await database;

    return db.transaction((txn) async {
      final food = Map<String, dynamic>.from(foodData);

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
      foods.expiry_date AS food_expiry_date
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

  // Mengambil riwayat transaksi pengguna.
  Future<List<Map<String, dynamic>>> getTransactions(
    int userId,
  ) async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      transactions.*,
      foods.name AS food_name,
      foods.image AS food_image,
      foods.seller AS food_seller
    FROM transactions
    INNER JOIN foods ON foods.id = transactions.food_id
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
      ].every(tables.contains);
    } catch (e) {
      debugPrint('Pemeriksaan database gagal: $e');
      return false;
    }
  }

  // Menutup database.
  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
