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
import 'screens/cart/cart_page.dart';
import 'screens/cart/food_reviews.dart';
import 'screens/profile/profile_pages.dart';
import 'screens/profile/local_activity_page.dart';
import 'widgets/local_food_image.dart';
export 'theme/app_theme.dart';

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

  final session = await DatabaseHelper.instance.getSessionUser();
  if (session != null) {
    final settings =
        await DatabaseHelper.instance.getUserSettings(session['id'] as int);
    AppPreferences.textScale.value = (settings['text_scale'] as num).toDouble();
    AppPreferences.rememberLogin.value = settings['remember_login'] == 1;
  }
  runApp(ReFoodApp(initialUser: session));
}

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
  final Map<String, dynamic>? initialUser;
  const ReFoodApp({super.key, this.initialUser});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Re-Food',
      theme: buildAppTheme(),
      builder: (context, child) => ValueListenableBuilder<double>(
        valueListenable: AppPreferences.textScale,
        builder: (context, scale, _) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: initialUser == null
          ? const SplashScreen()
          : getHomeByRole(initialUser!),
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
  final String location;
  final String expiryDate;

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
    this.location = '',
    this.expiryDate = '',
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
      location: map['location']?.toString() ?? '',
      expiryDate: map['expiry_date']?.toString() ?? '',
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
        backgroundColor: darkGreen,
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
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 48).clamp(0.0, double.infinity),
                ),
                child: IntrinsicHeight(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Spacer(),
                        ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Image.asset('assets/images/onboard.png',
                                height: 340,
                                width: double.infinity,
                                fit: BoxFit.cover)),
                        const SizedBox(height: 30),
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                                color: paleGreen,
                                borderRadius: BorderRadius.circular(30)),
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
                            style: TextStyle(
                                color: muted, height: 1.5, fontSize: 14)),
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
                ),
              ),
            ),
          ),
        ),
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
  late Map<String, dynamic> currentUser = Map.from(widget.user);

  Future<void> logout() async {
    await DatabaseHelper.instance.clearSession();
    AppPreferences.textScale.value = 1;
    AppPreferences.rememberLogin.value = true;
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
          builder: (_) => LoginScreen(onLoginSuccess: getHomeByRole)),
      (_) => false,
    );
  }

  List<Widget> get pages => [
        HomeScreen(user: currentUser, onCheckout: _openActivity),
        ExploreScreen(user: currentUser, onCheckout: _openActivity),
        DonateScreen(user: currentUser),
        LocalActivityPage(userId: currentUser['id'] as int),
        ProfileHub(
            user: currentUser,
            onLogout: logout,
            onUserChanged: (value) => setState(() => currentUser = value)),
      ];

  void _openActivity() => setState(() => index = 3);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        onTap: (value) => setState(() => index = value),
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
  final VoidCallback? onCheckout;

  const HomeScreen({super.key, required this.user, this.onCheckout});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Food>> foodsFuture;
  String homeLocation = 'Pilih alamat utama';

  @override
  void initState() {
    super.initState();
    foodsFuture = loadFoods();
    loadLocation();
  }

  Future<void> loadLocation() async {
    final addresses =
        await DatabaseHelper.instance.getAddresses(widget.user['id'] as int);
    if (!mounted) return;
    setState(() => homeLocation = addresses.isEmpty
        ? 'Pilih alamat utama'
        : (addresses.firstWhere((a) => a['is_default'] == 1,
            orElse: () => addresses.first)['address'] as String));
  }

  Future<void> openExplore([String category = 'Semua']) async {
    final checkedOut = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (routeContext) => Scaffold(
          appBar: AppBar(title: const Text('Jelajahi makanan')),
          body: ExploreScreen(
            user: widget.user,
            initialCategory: category,
            onCheckout: () => Navigator.pop(routeContext, true),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (checkedOut == true) {
      _checkoutComplete();
    } else {
      _refreshFoods();
    }
  }

  void _refreshFoods() {
    setState(() {
      foodsFuture = loadFoods();
    });
  }

  void _checkoutComplete() {
    _refreshFoods();
    widget.onCheckout?.call();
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
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              AddressesPage(userId: widget.user['id'] as int)));
                      await loadLocation();
                    },
                    icon: const Icon(Icons.location_on_outlined, size: 18),
                    label: Text(homeLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ),
              _CartButton(
                  userId: widget.user['id'] as int,
                  onCheckout: _checkoutComplete),
            ]),
            const SizedBox(height: 30),
            Text(
              'Halo, ${widget.user['name']}!',
              style: const TextStyle(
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
                  colors: [darkGreen, green],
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
                    onPressed: () => go(context, const HelpPage()),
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
              onTap: openExplore,
              child: const SearchBox(hint: 'Cari makanan di sekitarmu'),
            ),
            const SizedBox(height: 24),
            const SectionTitle('Kategori'),
            const SizedBox(height: 12),
            Row(children: [
              CategoryTile(
                  icon: '🍱',
                  label: 'Siap saji',
                  onTap: () => openExplore('Siap saji')),
              CategoryTile(
                  icon: '🥦',
                  label: 'Sayur',
                  onTap: () => openExplore('Sayur')),
              CategoryTile(
                  icon: '🍎', label: 'Buah', onTap: () => openExplore('Buah')),
              CategoryTile(
                  icon: '🥖', label: 'Roti', onTap: () => openExplore('Roti')),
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
                        onReturn: _refreshFoods,
                        onCheckout: _checkoutComplete,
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
  final VoidCallback onTap;
  const CategoryTile(
      {super.key,
      required this.icon,
      required this.label,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
              margin: const EdgeInsets.only(right: 7),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Text(icon, style: const TextStyle(fontSize: 23)),
                const SizedBox(height: 5),
                Text(label, style: const TextStyle(fontSize: 10, color: ink))
              ]))));
}

class ExploreScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final String initialCategory;
  final VoidCallback? onCheckout;

  const ExploreScreen(
      {super.key,
      required this.user,
      this.initialCategory = 'Semua',
      this.onCheckout});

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
    category = widget.initialCategory;
    foodsFuture = loadFoods();
  }

  Future<List<Food>> loadFoods() async {
    final data = await DatabaseHelper.instance.getFoods();

    final foodList = data.map((item) => Food.fromMap(item)).toList();

    return foodList;
  }

  void _refreshFoods() {
    setState(() {
      foodsFuture = loadFoods();
    });
  }

  void _checkoutComplete() {
    _refreshFoods();
    widget.onCheckout?.call();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(children: [
            const Expanded(child: SectionTitle('Jelajahi makanan')),
            _CartButton(
                userId: widget.user['id'] as int,
                onCheckout: _checkoutComplete),
          ]),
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
                        ) ||
                    f.location.toLowerCase().contains(query.toLowerCase());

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
                  onReturn: _refreshFoods,
                  onCheckout: _checkoutComplete,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CartButton extends StatelessWidget {
  const _CartButton({
    required this.userId,
    required this.onCheckout,
    this.enabled = true,
  });

  final int userId;
  final VoidCallback onCheckout;
  final bool enabled;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.shopping_cart_outlined),
        tooltip: 'Keranjang',
        onPressed: !enabled
            ? null
            : () async {
                final orderId = await Navigator.of(context).push<int>(
                  MaterialPageRoute(
                    builder: (_) => CartPage(userId: userId),
                  ),
                );
                if (context.mounted && orderId != null) onCheckout();
              },
      );
}

class FoodCard extends StatelessWidget {
  final Food food;
  final int userId;
  final VoidCallback? onReturn;
  final VoidCallback? onCheckout;

  const FoodCard({
    super.key,
    required this.food,
    required this.userId,
    this.onReturn,
    this.onCheckout,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () async {
          final checkedOut = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => FoodDetailScreen(
                food: food,
                userId: userId,
              ),
            ),
          );
          if (!context.mounted) return;
          if (checkedOut == true && onCheckout != null) {
            onCheckout!();
          } else {
            onReturn?.call();
          }
        },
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
                  child: LocalFoodImage(
                    food.image,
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
  bool _addingToCart = false;
  int quantity = 1;

  bool get _busy => isLoading || _addingToCart;

  Future<void> _addToCart() async {
    if (_busy) return;
    setState(() => _addingToCart = true);
    try {
      await DatabaseHelper.instance.addToCart(
        userId: widget.userId,
        foodId: widget.food.id,
        quantity: quantity,
      );
      if (mounted) {
        showMsg(context, '${widget.food.name} ditambahkan ke keranjang.');
      }
    } catch (error) {
      if (!mounted) return;
      showMsg(
        context,
        error is StateError
            ? error.message.toString()
            : 'Gagal menambahkan makanan ke keranjang. Coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _addingToCart = false);
    }
  }

  Future<void> _pesanMakanan() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Konfirmasi pesanan'),
              content: Text(
                  '${widget.food.name}\n$quantity paket · Rp ${(widget.food.priceValue * quantity).toStringAsFixed(0)}\nPembayaran dan pengambilan diatur langsung dengan pemberi makanan.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Buat pesanan'))
              ],
            ));
    if (confirmed != true || !mounted) return;

    setState(() => isLoading = true);

    try {
      await DatabaseHelper.instance.createTransaction(
        userId: widget.userId,
        foodId: widget.food.id,
        quantity: quantity,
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
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: Column(
        children: [
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * .31)
                .clamp(100.0, 310.0)
                .toDouble(),
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                LocalFoodImage(food.image),
                Positioned(
                  top: topInset + 10,
                  left: 20,
                  child: CircleIcon(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                Positioned(
                  top: topInset + 10,
                  right: 20,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: _CartButton(
                      userId: widget.userId,
                      enabled: !_busy,
                      onCheckout: () => Navigator.pop(context, true),
                    ),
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
                InfoRow(icon: Icons.location_on_outlined, text: food.location),
                if (food.expiryDate.isNotEmpty)
                  InfoRow(
                      icon: Icons.event,
                      text: 'Kedaluwarsa: ${food.expiryDate.split('T').first}'),
                Row(children: [
                  const Expanded(child: Text('Jumlah paket')),
                  IconButton(
                      onPressed: !_busy && quantity > 1
                          ? () => setState(() => quantity--)
                          : null,
                      tooltip: 'Kurangi jumlah',
                      icon: const Icon(Icons.remove)),
                  Text('$quantity'),
                  IconButton(
                      onPressed: !_busy && quantity < food.stock
                          ? () => setState(() => quantity++)
                          : null,
                      tooltip: 'Tambah jumlah',
                      icon: const Icon(Icons.add)),
                ]),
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
                const SizedBox(height: 24),
                const SectionTitle('Ulasan pembeli'),
                const SizedBox(height: 8),
                FoodReviews(foodId: food.id),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 6, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: !_busy && food.stock > 0 ? _addToCart : null,
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(
                      _addingToCart ? 'Menambahkan...' : 'Tambah ke keranjang'),
                ),
                const SizedBox(height: 4),
                PrimaryButton(
                  label: food.stock <= 0
                      ? 'Stok habis'
                      : isLoading
                          ? 'Memproses pesanan...'
                          : 'Pesan $quantity paket · Rp ${(food.priceValue * quantity).toStringAsFixed(0)}',
                  enabled: !_busy && food.stock > 0,
                  onPressed: _pesanMakanan,
                ),
              ],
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
        Expanded(child: Text(text, style: const TextStyle(color: muted)))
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
  String category = 'Siap saji';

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
      if (!mounted) return;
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
          'category': category,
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
        'Donasi ${name.text.trim()} tersimpan dan menunggu persetujuan admin.',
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
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Kategori makanan'),
            items: const ['Siap saji', 'Sayur', 'Buah', 'Roti']
                .map((value) =>
                    DropdownMenuItem(value: value, child: Text(value)))
                .toList(),
            onChanged:
                isLoading ? null : (value) => setState(() => category = value!),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
              onPressed: () async {
                final addresses = await DatabaseHelper.instance
                    .getAddresses(widget.user['id'] as int);
                if (!context.mounted) return;
                if (addresses.isEmpty) {
                  await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          AddressesPage(userId: widget.user['id'] as int)));
                  return;
                }
                final selected = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                          title: const Text('Pilih alamat'),
                          children: addresses
                              .map((address) => SimpleDialogOption(
                                  onPressed: () => Navigator.pop(
                                      context, address['address'] as String),
                                  child: Text(
                                      '${address['label']} · ${address['address']}')))
                              .toList(),
                        ));
                if (selected != null && mounted) location.text = selected;
              },
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Gunakan alamat tersimpan')),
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
