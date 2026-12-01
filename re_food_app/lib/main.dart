import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWeb;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/auth_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  // Membuka database dan membuat tabel jika belum tersedia.
  await DatabaseHelper.instance.database;

  // Memeriksa status database.
  final isReady = await DatabaseHelper.instance.checkDatabase();

  debugPrint(
    'SQLite Re-Food: ${isReady ? "BERHASIL" : "GAGAL"}',
  );

  runApp(const ReFoodApp());
}

const Color green = Color(0xFF20B879);
const Color darkGreen = Color(0xFF087A50);
const Color paleGreen = Color(0xFFEAF8F0);
const Color ink = Color(0xFF17352A);
const Color muted = Color(0xFF7C8B83);
const Color canvas = Color(0xFFF8FAF8);

Widget getHomeByRole(Map<String, dynamic> user) {
  if (user['role'] == 'admin') {
    return AdminShell(
      user: user,
      onLoginSuccess: getHomeByRole,
    );
  }

  return MainShell(user: user);
}

class ReFoodApp extends StatelessWidget {
  const ReFoodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Re-Food',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          foregroundColor: ink,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5ECE7)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5ECE7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: green, width: 1.5),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

class Food {
  final int id;
  final String name;
  final String seller;
  final double priceValue;
  final String distance;
  final String image;
  final String description;
  final String category;
  final int stock;

  const Food({
    required this.id,
    required this.name,
    required this.seller,
    required this.priceValue,
    required this.distance,
    required this.image,
    required this.description,
    required this.category,
    required this.stock,
  });

  String get price {
    final formatted = priceValue.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '.',
        );

    return 'Rp.$formatted';
  }

  factory Food.fromMap(Map<String, dynamic> map) {
    return Food(
      id: map['id'] as int,
      name: map['name']?.toString() ?? '',
      seller: map['seller']?.toString() ?? '',
      priceValue: (map['price'] as num).toDouble(),
      distance: map['distance']?.toString() ?? '-',
      image: map['image']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      stock: map['stock'] as int? ?? 0,
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const OnboardingScreen(),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF082B4A),
        body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/refood_logo.png',
              width: 150,
              height: 150,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.favorite, color: green, size: 110)),
          const SizedBox(height: 18),
          const Text('Re-Food',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Save food. Share happiness.',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ])),
      );
}

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Padding(
          padding: const EdgeInsets.all(24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Spacer(),
            ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset('assets/images/onboard.png',
                    height: 340, width: double.infinity, fit: BoxFit.cover)),
            const SizedBox(height: 30),
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                    color: paleGreen, borderRadius: BorderRadius.circular(30)),
                child: const Text('GERAKAN PANGAN BERKELANJUTAN',
                    style: TextStyle(
                        color: darkGreen,
                        fontSize: 10,
                        fontWeight: FontWeight.bold))),
            const SizedBox(height: 18),
            const Text('Makanan berlebih, manfaat lebih besar.',
                style: TextStyle(
                    fontSize: 27,
                    height: 1.2,
                    fontWeight: FontWeight.bold,
                    color: ink)),
            const SizedBox(height: 12),
            const Text(
                'Temukan makanan layak konsumsi dan hubungkan dengan orang yang membutuhkannya.',
                style: TextStyle(color: muted, height: 1.5, fontSize: 14)),
            const Spacer(),
            PrimaryButton(
              label: 'Mulai sekarang',
              onPressed: () => go(
                context,
                RegisterScreen(
                  onLoginSuccess: getHomeByRole,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
                child: TextButton(
              onPressed: () => go(
                context,
                LoginScreen(
                  onLoginSuccess: (user) => getHomeByRole(user),
                ),
              ),
              child: const Text(
                'Sudah punya akun? Masuk',
                style: TextStyle(color: darkGreen),
              ),
            )),
          ]),
        )),
      );
}

class MainShell extends StatefulWidget {
  final Map<String, dynamic> user;

  const MainShell({
    super.key,
    required this.user,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  int activityRefreshKey = 0;

  List<Widget> get pages => [
        HomeScreen(user: widget.user),
        ExploreScreen(user: widget.user),
        DonateScreen(user: widget.user),
        ActivityScreen(
          key: ValueKey(activityRefreshKey),
          user: widget.user,
        ),
        ProfileScreen(user: widget.user),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        onTap: (value) {
          setState(() {
            index = value;

            // Muat ulang Activity setiap kali tab dibuka.
            if (value == 3) {
              activityRefreshKey++;
            }
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            label: 'Explore',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.volunteer_activism_outlined),
            label: 'Donate',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Activity',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Food>> foodsFuture;

  @override
  void initState() {
    super.initState();
    foodsFuture = loadFoods();
  }

  Future<List<Food>> loadFoods() async {
    final data = await DatabaseHelper.instance.getFoods();

    final foodList = data.map((item) => Food.fromMap(item)).toList();

    return foodList;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Row(children: [
              Image.asset(
                'assets/images/refood_logo.png',
                width: 42,
                height: 42,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.favorite, color: green, size: 36),
              ),
              const SizedBox(width: 8),
              const Text(
                'Re-Food',
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.bold, color: ink),
              ),
              const Spacer(),
              const Icon(Icons.location_on_outlined, color: green, size: 18),
              const Text(
                'Jakarta Selatan',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ]),
            const SizedBox(height: 30),
            const Text(
              'Halo, Sahabat!',
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.bold, color: ink),
            ),
            const SizedBox(height: 7),
            const Text(
              'Ada makanan baik yang menunggumu hari ini.',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B8055), Color(0xFF35C98A)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Selamatkan makanan.\nBagikan kebaikan.',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20),
                  ),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: () => showMsg(
                      context,
                      'Re-Food menghubungkan makanan berlebih dengan orang yang membutuhkan.',
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: darkGreen,
                    ),
                    child: const Text('LIHAT CARA KERJA'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            const SectionTitle('Temukan makanan'),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => go(
                context,
                ExploreScreen(user: widget.user),
              ),
              child: const SearchBox(hint: 'Cari makanan di sekitarmu'),
            ),
            const SizedBox(height: 24),
            const SectionTitle('Kategori'),
            const SizedBox(height: 12),
            Row(children: const [
              CategoryTile(icon: '🍱', label: 'Siap Saji'),
              CategoryTile(icon: '🥦', label: 'Sayuran'),
              CategoryTile(icon: '🍎', label: 'Buah'),
              CategoryTile(icon: '🥖', label: 'Roti'),
            ]),
            const SizedBox(height: 24),
            const SectionTitle('Pilihan untukmu'),
            const SizedBox(height: 12),

            // Mengambil dan menampilkan makanan dari SQLite
            SizedBox(
              height: 220,
              child: FutureBuilder<List<Food>>(
                future: foodsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: green,
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Gagal memuat makanan.'),
                    );
                  }

                  final foodList = snapshot.data ?? [];

                  if (foodList.isEmpty) {
                    return const Center(
                      child: Text('Belum ada makanan tersedia.'),
                    );
                  }

                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: foodList.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => SizedBox(
                      width: 175,
                      child: FoodCard(
                        food: foodList[i],
                        userId: widget.user['id'] as int,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(
          fontSize: 19, fontWeight: FontWeight.bold, color: ink));
}

class SearchBox extends StatelessWidget {
  final String hint;
  const SearchBox({super.key, required this.hint});
  @override
  Widget build(BuildContext context) => Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5ECE7))),
      child: Row(children: [
        const Icon(Icons.search, color: muted),
        const SizedBox(width: 10),
        Text(hint, style: const TextStyle(color: muted))
      ]));
}

class CategoryTile extends StatelessWidget {
  final String icon, label;
  const CategoryTile({super.key, required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Expanded(
      child: Container(
          margin: const EdgeInsets.only(right: 7),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(icon, style: const TextStyle(fontSize: 23)),
            const SizedBox(height: 5),
            Text(label, style: const TextStyle(fontSize: 10, color: ink))
          ])));
}

class ExploreScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const ExploreScreen({super.key, required this.user});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  String category = 'Semua';
  String query = '';

  final categories = const ['Semua', 'Siap saji', 'Buah', 'Sayur', 'Roti'];

  late Future<List<Food>> foodsFuture;

  @override
  void initState() {
    super.initState();
    foodsFuture = loadFoods();
  }

  Future<List<Food>> loadFoods() async {
    final data = await DatabaseHelper.instance.getFoods();

    final foodList = data.map((item) => Food.fromMap(item)).toList();

    return foodList;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle('Jelajahi makanan'),
          const SizedBox(height: 7),
          const Text(
            'Temukan makanan baik di dekatmu.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 20),

          TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              hintText: 'Cari nama makanan atau lokasi',
              prefixIcon: Icon(Icons.search),
            ),
          ),

          const SizedBox(height: 22),
          const SectionTitle('Kategori'),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (_) => setState(() => category = c),
                        selectedColor: paleGreen,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),

          const SizedBox(height: 24),
          const SectionTitle('Tersedia di sekitarmu'),
          const SizedBox(height: 12),

          // Mengambil data makanan dari SQLite
          FutureBuilder<List<Food>>(
            future: foodsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: green,
                    ),
                  ),
                );
              }

              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                    child: Text('Gagal memuat makanan.'),
                  ),
                );
              }

              final allFoods = snapshot.data ?? [];

              final filtered = allFoods.where((f) {
                final matchCategory = category == 'Semua' ||
                    f.category.toLowerCase() == category.toLowerCase();

                final matchQuery = f.name.toLowerCase().contains(
                          query.toLowerCase(),
                        ) ||
                    f.seller.toLowerCase().contains(
                          query.toLowerCase(),
                        );

                return matchCategory && matchQuery;
              }).toList();

              if (filtered.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                    child: Text(
                      'Makanan tidak ditemukan.',
                      style: TextStyle(color: muted),
                    ),
                  ),
                );
              }

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: .78,
                ),
                itemBuilder: (context, i) => FoodCard(
                  food: filtered[i],
                  userId: widget.user['id'] as int,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class FoodCard extends StatelessWidget {
  final Food food;
  final int userId;

  const FoodCard({
    super.key,
    required this.food,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => go(
          context,
          FoodDetailScreen(
            food: food,
            userId: userId,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFEAF0EC)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(17),
                  ),
                  child: Image.asset(
                    food.image,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(
                          Icons.image_not_supported,
                          size: 40,
                          color: muted,
                        ),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${food.seller} • ${food.distance}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      food.price,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: green,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class FoodDetailScreen extends StatefulWidget {
  final Food food;
  final int userId;

  const FoodDetailScreen({
    super.key,
    required this.food,
    required this.userId,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  bool isLoading = false;

  Future<void> _pesanMakanan() async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      await DatabaseHelper.instance.createTransaction(
        userId: widget.userId,
        foodId: widget.food.id,
        quantity: 1,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pesanan ${widget.food.name} berhasil dibuat! Pantau statusnya di Aktivitas.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pemesanan gagal: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;

    return Scaffold(
      body: Column(
        children: [
          SizedBox(
            height: 310,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  food.image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(
                        Icons.image_not_supported,
                        size: 50,
                        color: muted,
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 45,
                  left: 20,
                  child: CircleIcon(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  food.name,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${food.seller} · ${food.distance} dari lokasimu',
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 16),
                Text(
                  food.price,
                  style: const TextStyle(
                    fontSize: 23,
                    color: darkGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 28),
                const SectionTitle('Deskripsi'),
                const SizedBox(height: 9),
                Text(
                  food.description,
                  style: const TextStyle(
                    color: muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                const SectionTitle('Informasi makanan'),
                const SizedBox(height: 10),
                InfoRow(
                  icon: Icons.inventory_2_outlined,
                  text: 'Stok tersedia: ${food.stock} paket',
                ),
                const SizedBox(height: 20),
                InfoRow(
                  icon: Icons.access_time,
                  text: 'Waktu pengambilan sesuai informasi penjual',
                ),
                const SizedBox(height: 12),
                InfoRow(
                  icon: Icons.restaurant_outlined,
                  text: 'Makanan siap dikonsumsi',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: PrimaryButton(
              label: food.stock <= 0
                  ? 'Stok habis'
                  : isLoading
                      ? 'Memproses pesanan...'
                      : 'Pesan makanan · ${food.price}',
              enabled: !isLoading && food.stock > 0,
              onPressed: _pesanMakanan,
            ),
          ),
        ],
      ),
    );
  }
}

class CircleIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const CircleIcon({super.key, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(onPressed: onTap, icon: Icon(icon, color: ink)));
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoRow({super.key, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Icon(icon, size: 19, color: green),
        const SizedBox(width: 12),
        Text(text, style: const TextStyle(color: muted))
      ]));
}

class DonateScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const DonateScreen({
    super.key,
    required this.user,
  });

  @override
  State<DonateScreen> createState() => _DonateScreenState();
}

class _DonateScreenState extends State<DonateScreen> {
  final name = TextEditingController();
  final portions = TextEditingController();
  final location = TextEditingController();
  final notes = TextEditingController();

  final ImagePicker picker = ImagePicker();

  Uint8List? imageBytes;
  String? imageName;
  DateTime? expiry;
  bool isLoading = false;

  @override
  void dispose() {
    name.dispose();
    portions.dispose();
    location.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    try {
      final XFile? selectedImage = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1200,
      );

      if (selectedImage == null) return;

      final bytes = await selectedImage.readAsBytes();

      setState(() {
        imageBytes = bytes;
        imageName = selectedImage.name;
      });
    } catch (e) {
      if (!mounted) return;
      showMsg(context, 'Gagal memilih gambar: $e');
    }
  }

  Future<void> publishDonation() async {
    if (isLoading) return;

    if (name.text.trim().isEmpty ||
        portions.text.trim().isEmpty ||
        location.text.trim().isEmpty ||
        expiry == null ||
        imageBytes == null) {
      showMsg(
        context,
        'Lengkapi data donasi dan pilih foto makanan.',
      );
      return;
    }

    final quantity = int.tryParse(portions.text.trim());

    if (quantity == null || quantity <= 0) {
      showMsg(context, 'Jumlah porsi harus berupa angka lebih dari 0.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final userId = widget.user['id'] as int;

      final imageData = 'base64:${base64Encode(imageBytes!)}';

      await DatabaseHelper.instance.createDonation(
        userId: userId,
        quantity: quantity,
        foodData: {
          'name': name.text.trim(),
          'description': notes.text.trim(),
          'category': 'Donasi',
          'price': 0.0,
          'image': imageData,
          'seller': widget.user['name']?.toString() ?? 'Pengguna',
          'distance': '-',
          'location': location.text.trim(),
          'expiry_date': expiry!.toIso8601String(),
        },
      );

      if (!mounted) return;

      showMsg(
        context,
        'Donasi ${name.text.trim()} berhasil dipublikasikan!',
      );

      name.clear();
      portions.clear();
      location.clear();
      notes.clear();

      setState(() {
        imageBytes = null;
        imageName = null;
        expiry = null;
      });
    } catch (e) {
      if (!mounted) return;
      showMsg(context, 'Donasi gagal disimpan: $e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle('Donasikan makanan'),
          const SizedBox(height: 7),
          const Text(
            'Bagikan makanan berlebih yang masih layak konsumsi.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 22),

          // Pilih dan tampilkan gambar makanan.
          InkWell(
            onTap: isLoading ? null : pickImage,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 160,
              width: double.infinity,
              decoration: BoxDecoration(
                color: paleGreen,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFBFEBD4),
                ),
              ),
              child: imageBytes == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          color: darkGreen,
                          size: 30,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Unggah foto makanan',
                          style: TextStyle(
                            color: darkGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Ketuk untuk memilih gambar',
                          style: TextStyle(
                            color: muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            imageBytes!,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            right: 10,
                            top: 10,
                            child: CircleAvatar(
                              backgroundColor: Colors.white,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  color: darkGreen,
                                  size: 18,
                                ),
                                onPressed: pickImage,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),
          const FieldLabel('Nama makanan'),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              hintText: 'Contoh: Nasi kotak',
            ),
          ),

          const SizedBox(height: 16),
          const FieldLabel('Jumlah porsi'),
          TextField(
            controller: portions,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              hintText: 'Contoh: 10 porsi',
            ),
          ),

          const SizedBox(height: 16),
          const FieldLabel('Tanggal kedaluwarsa'),
          OutlinedButton.icon(
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(
                  const Duration(days: 365),
                ),
                initialDate: expiry ?? DateTime.now(),
              );

              if (date != null) {
                setState(() => expiry = date);
              }
            },
            icon: const Icon(Icons.calendar_today),
            label: Text(
              expiry == null
                  ? 'Pilih tanggal'
                  : '${expiry!.day}/${expiry!.month}/${expiry!.year}',
            ),
          ),

          const SizedBox(height: 16),
          const FieldLabel('Lokasi pengambilan'),
          TextField(
            controller: location,
            decoration: const InputDecoration(
              hintText: 'Masukkan alamat',
            ),
          ),

          const SizedBox(height: 16),
          const FieldLabel('Catatan tambahan'),
          TextField(
            controller: notes,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Informasi tambahan (opsional)',
            ),
          ),

          const SizedBox(height: 24),
          PrimaryButton(
            label: isLoading ? 'Mempublikasikan...' : 'Publikasikan donasi',
            onPressed: isLoading ? () {} : publishDonation,
          ),
        ],
      ),
    );
  }
}

class ActivityScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const ActivityScreen({
    super.key,
    required this.user,
  });

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int tab = 0;

  late Future<List<Map<String, dynamic>>> transactionsFuture;
  late Future<List<Map<String, dynamic>>> donationsFuture;

  @override
  void initState() {
    super.initState();
    transactionsFuture = loadTransactions();
    donationsFuture = DatabaseHelper.instance.getDonations(
      widget.user['id'] as int,
    );
  }

  Future<List<Map<String, dynamic>>> loadTransactions() {
    final userId = widget.user['id'] as int;

    return DatabaseHelper.instance.getTransactions(userId);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle('Aktivitas'),
          const SizedBox(height: 7),
          const Text(
            'Pantau pesanan dan kontribusimu.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 20),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('PESANAN'),
              ),
              ButtonSegment(
                value: 1,
                label: Text('DONASI'),
              ),
            ],
            selected: {tab},
            onSelectionChanged: (value) {
              setState(() {
                tab = value.first;
              });
            },
          ),
          const SizedBox(height: 18),
          if (tab == 0)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: transactionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Gagal memuat riwayat pesanan.'),
                  );
                }

                final transactions = snapshot.data ?? [];

                if (transactions.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text(
                        'Belum ada pesanan.\nPesananmu akan muncul di sini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted),
                      ),
                    ),
                  );
                }

                return Column(
                  children: transactions.map((transaction) {
                    final image = transaction['food_image']?.toString() ?? '';

                    final foodName =
                        transaction['food_name']?.toString() ?? 'Makanan';

                    final seller =
                        transaction['food_seller']?.toString() ?? 'Penjual';

                    final status = transaction['status']?.toString() ??
                        'Menunggu pengambilan';

                    final date = transaction['created_at']?.toString() ?? '';

                    return ActivityCard(
                      image: image,
                      title: foodName,
                      subtitle: '$seller · ${formatActivityDate(date)}',
                      status: status,
                    );
                  }).toList(),
                );
              },
            )
          else
            FutureBuilder<List<Map<String, dynamic>>>(
              future: donationsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Gagal memuat riwayat donasi.'),
                  );
                }

                final donations = snapshot.data ?? [];

                if (donations.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text(
                        'Belum ada donasi.\nDonasi yang kamu publikasikan akan muncul di sini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted),
                      ),
                    ),
                  );
                }

                return Column(
                  children: donations.map((donation) {
                    return ActivityCard(
                      image: donation['food_image']?.toString() ?? '',
                      title: donation['food_name']?.toString() ?? 'Makanan',
                      subtitle:
                          '${donation['food_seller'] ?? 'Donasi kamu'} · ${donation['food_location'] ?? '-'}',
                      status: donation['status']?.toString() ?? 'pending',
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  String formatActivityDate(String date) {
    if (date.isEmpty) return 'Tanggal tidak tersedia';

    final parsedDate = DateTime.tryParse(date);

    if (parsedDate == null) return date;

    return '${parsedDate.day.toString().padLeft(2, '0')}-'
        '${parsedDate.month.toString().padLeft(2, '0')}-'
        '${parsedDate.year}';
  }
}

class ActivityCard extends StatelessWidget {
  final String image;
  final String title;
  final String subtitle;
  final String status;

  const ActivityCard({
    super.key,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFEAF0EC),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: image.startsWith('base64:')
                  ? Image.memory(
                      base64Decode(image.substring(7)),
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.image_not_supported);
                      },
                    )
                  : Image.asset(
                      image,
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.image_not_supported);
                      },
                    )),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  status,
                  style: const TextStyle(
                    fontSize: 11,
                    color: darkGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  final Map<String, dynamic> user;

  const ProfileScreen({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final String name = user['name']?.toString() ?? 'Pengguna Re-Food';
    final String email = user['email']?.toString() ?? '-';
    final String phone = user['phone']?.toString() ?? '-';

    final String initial =
        name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'R';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle('Profil saya'),
          const SizedBox(height: 7),
          const Text(
            'Kelola informasi akun Re-Food.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEAF0EC)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: paleGreen,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 28,
                      color: darkGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: ink,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        email,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        phone,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'AKUN AKTIF',
                        style: TextStyle(
                          color: darkGreen,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const ProfileOption(
            icon: Icons.person_outline,
            label: 'Data pribadi',
          ),
          const ProfileOption(
            icon: Icons.receipt_long_outlined,
            label: 'Riwayat pesanan',
          ),
          const ProfileOption(
            icon: Icons.favorite_border,
            label: 'Donasi saya',
          ),
          const ProfileOption(
            icon: Icons.location_on_outlined,
            label: 'Alamat tersimpan',
          ),
          const ProfileOption(
            icon: Icons.settings_outlined,
            label: 'Pengaturan',
          ),
          const ProfileOption(
            icon: Icons.help_outline,
            label: 'Pusat bantuan',
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Keluar dari akun?'),
                content: const Text(
                  'Apakah kamu yakin ingin keluar dari akun Re-Food?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => LoginScreen(
                            onLoginSuccess: (user) => getHomeByRole(user),
                          ),
                        ),
                        (_) => false,
                      );
                    },
                    child: const Text('Keluar'),
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}

class ProfileOption extends StatelessWidget {
  final IconData icon;
  final String label;
  const ProfileOption({super.key, required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
          leading: Icon(icon, color: darkGreen),
          title: Text(label,
              style: const TextStyle(color: ink, fontWeight: FontWeight.w500)),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () => showMsg(context, 'Halaman $label belum dibuat.')));
}
