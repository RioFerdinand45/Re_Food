import 'package:flutter/material.dart';
import '../../database/database_helper.dart';
import '../auth/login_screen.dart';

class AdminShell extends StatefulWidget {
  final Map<String, dynamic> user;
  final Widget Function(Map<String, dynamic> user) onLoginSuccess;

  const AdminShell({
    super.key,
    required this.user,
    required this.onLoginSuccess,
  });

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int selectedIndex = 0;

  late final List<Widget> pages;

  @override
  void initState() {
    super.initState();

    pages = [
      AdminDashboardScreen(user: widget.user),
      const AdminUsersScreen(),
      const AdminFoodsScreen(),
      const AdminOrdersScreen(),
      const AdminDonationsScreen(),
    ];
  }

  final List<NavigationDestination> destinations = const [
    NavigationDestination(
      icon: Icon(Icons.dashboard_outlined),
      selectedIcon: Icon(Icons.dashboard),
      label: 'Dashboard',
    ),
    NavigationDestination(
      icon: Icon(Icons.people_outline),
      selectedIcon: Icon(Icons.people),
      label: 'Pengguna',
    ),
    NavigationDestination(
      icon: Icon(Icons.restaurant_outlined),
      selectedIcon: Icon(Icons.restaurant),
      label: 'Makanan',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_long_outlined),
      selectedIcon: Icon(Icons.receipt_long),
      label: 'Pesanan',
    ),
    NavigationDestination(
      icon: Icon(Icons.volunteer_activism_outlined),
      selectedIcon: Icon(Icons.volunteer_activism),
      label: 'Donasi',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(destinations[selectedIndex].label),
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: selectedIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: destinations,
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Apakah kamu yakin ingin keluar dari akun administrator?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          onLoginSuccess: widget.onLoginSuccess,
        ),
      ),
      (route) => false,
    );
  }
}

// ========================================
// DASHBOARD ADMIN
// ========================================

class AdminDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const AdminDashboardScreen({
    super.key,
    required this.user,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<Map<String, int>> statisticsFuture;

  @override
  void initState() {
    super.initState();
    statisticsFuture = DatabaseHelper.instance.getAdminStatistics();
  }

  Future<void> refreshStatistics() async {
    setState(() {
      statisticsFuture = DatabaseHelper.instance.getAdminStatistics();
    });

    await statisticsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refreshStatistics,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 12),
          const Text(
            'Admin Re-Food',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Selamat datang, ${widget.user['name'] ?? 'Administrator'}',
            style: const TextStyle(
              fontSize: 15,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Ringkasan Aplikasi',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, int>>(
            future: statisticsFuture,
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
                return Column(
                  children: [
                    const Text(
                      'Gagal mengambil statistik aplikasi.',
                    ),
                    TextButton(
                      onPressed: refreshStatistics,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }

              final stats = snapshot.data!;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  AdminStatCard(
                    title: 'Pengguna',
                    value: '${stats['users']}',
                    icon: Icons.people,
                  ),
                  AdminStatCard(
                    title: 'Makanan',
                    value: '${stats['foods']}',
                    icon: Icons.restaurant,
                  ),
                  AdminStatCard(
                    title: 'Pesanan',
                    value: '${stats['transactions']}',
                    icon: Icons.receipt_long,
                  ),
                  AdminStatCard(
                    title: 'Donasi',
                    value: '${stats['donations']}',
                    icon: Icons.volunteer_activism,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          const Text(
            'Panel Administrator',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Gunakan menu navigasi di bagian bawah '
            'untuk mengelola data aplikasi Re-Food.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ========================================
// KARTU STATISTIK
// ========================================

class AdminStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const AdminStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 155,
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 28,
                color: Colors.green,
              ),
              const SizedBox(height: 14),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ========================================
// HALAMAN PENGELOLAAN PENGGUNA
// ========================================

// ========================================
// HALAMAN KELOLA PENGGUNA
// ========================================

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminDataPage(
      title: 'Daftar Pengguna',
      icon: Icons.people_outline,
      loadData: DatabaseHelper.instance.getUsers,
      emptyMessage: 'Belum ada pengguna yang terdaftar.',
      itemBuilder: (item) {
        return AdminDataCard(
          icon: Icons.person,
          title: item['name']?.toString() ?? 'Tanpa nama',
          subtitle: item['email']?.toString() ?? '-',
          details: [
            'ID: ${item['id']}',
            'Telepon: ${item['phone'] ?? '-'}',
            'Role: ${item['role'] ?? 'user'}',
            'Terdaftar: ${item['created_at'] ?? '-'}',
          ],
        );
      },
    );
  }
}

// ========================================
// HALAMAN KELOLA MAKANAN
// ========================================

class AdminFoodsScreen extends StatefulWidget {
  const AdminFoodsScreen({super.key});

  @override
  State<AdminFoodsScreen> createState() => _AdminFoodsScreenState();
}

class _AdminFoodsScreenState extends State<AdminFoodsScreen> {
  List<Map<String, dynamic>> foods = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadFoods();
  }

  Future<void> loadFoods() async {
    try {
      final data = await DatabaseHelper.instance.getAllFoods();

      if (!mounted) return;

      setState(() {
        foods = data;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat makanan: $e')),
      );
    }
  }

  Future<void> showFoodForm({
    Map<String, dynamic>? food,
  }) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => FoodFormDialog(food: food),
    );

    if (result == null) return;

    try {
      if (food == null) {
        await DatabaseHelper.instance.insertFood(result);
      } else {
        await DatabaseHelper.instance.updateFood(
          food['id'] as int,
          result,
        );
      }

      await loadFoods();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            food == null
                ? 'Makanan berhasil ditambahkan.'
                : 'Makanan berhasil diperbarui.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan makanan: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Kelola Makanan',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => showFoodForm(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
              ),
            ],
          ),
        ),
        Expanded(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: loadFoods,
                  child: foods.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 100),
                            Center(
                              child: Text(
                                'Belum ada makanan yang tersedia.',
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: foods.length,
                          itemBuilder: (context, index) {
                            final item = foods[index];

                            final price =
                                (item['price'] as num?)?.toDouble() ?? 0;

                            final stock = item['stock'] ?? 0;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.restaurant,
                                          size: 30,
                                          color: Colors.green,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            item['name']?.toString() ??
                                                'Tanpa nama',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Edit makanan',
                                          onPressed: () {
                                            showFoodForm(food: item);
                                          },
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            color: Colors.blue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Penjual: ${item['seller'] ?? '-'}',
                                    ),
                                    Text(
                                      'Kategori: ${item['category'] ?? '-'}',
                                    ),
                                    Text(
                                      'Harga: Rp ${price.toStringAsFixed(0)}',
                                    ),
                                    Text('Stok: $stock'),
                                    Text(
                                      'Lokasi: ${item['location'] ?? '-'}',
                                    ),
                                    Text(
                                      'Status: ${item['status'] ?? '-'}',
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }
}

class FoodFormDialog extends StatefulWidget {
  final Map<String, dynamic>? food;

  const FoodFormDialog({
    super.key,
    this.food,
  });

  @override
  State<FoodFormDialog> createState() => _FoodFormDialogState();
}

class _FoodFormDialogState extends State<FoodFormDialog> {
  final formKey = GlobalKey<FormState>();

  late TextEditingController nameController;
  late TextEditingController descriptionController;
  late TextEditingController categoryController;
  late TextEditingController priceController;
  late TextEditingController sellerController;
  late TextEditingController distanceController;
  late TextEditingController locationController;
  late TextEditingController expiryController;
  late TextEditingController stockController;
  late TextEditingController imageController;

  String status = 'available';

  bool get isEditing => widget.food != null;

  @override
  void initState() {
    super.initState();

    final food = widget.food;

    nameController = TextEditingController(
      text: food?['name']?.toString() ?? '',
    );

    descriptionController = TextEditingController(
      text: food?['description']?.toString() ?? '',
    );

    categoryController = TextEditingController(
      text: food?['category']?.toString() ?? '',
    );

    priceController = TextEditingController(
      text: food?['price']?.toString() ?? '',
    );

    sellerController = TextEditingController(
      text: food?['seller']?.toString() ?? '',
    );

    distanceController = TextEditingController(
      text: food?['distance']?.toString() ?? '',
    );

    locationController = TextEditingController(
      text: food?['location']?.toString() ?? '',
    );

    expiryController = TextEditingController(
      text: food?['expiry_date']?.toString() ?? '',
    );

    stockController = TextEditingController(
      text: food?['stock']?.toString() ?? '',
    );

    imageController = TextEditingController(
      text: food?['image']?.toString() ?? '',
    );

    final savedStatus = food?['status']?.toString();

    if (['available', 'sold_out', 'unavailable'].contains(savedStatus)) {
      status = savedStatus!;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    categoryController.dispose();
    priceController.dispose();
    sellerController.dispose();
    distanceController.dispose();
    locationController.dispose();
    expiryController.dispose();
    stockController.dispose();
    imageController.dispose();

    super.dispose();
  }

  Widget buildField(
    String label,
    TextEditingController controller, {
    TextInputType keyboardType = TextInputType.text,
    bool required = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return '$label wajib diisi';
                }

                return null;
              }
            : null,
      ),
    );
  }

  void saveFood() {
    if (!formKey.currentState!.validate()) return;

    final price = double.tryParse(priceController.text);
    final stock = int.tryParse(stockController.text);

    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga tidak valid.')),
      );
      return;
    }

    if (stock == null || stock < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok tidak valid.')),
      );
      return;
    }

    final expiry = expiryController.text.trim();

    if (expiry.isNotEmpty && DateTime.tryParse(expiry) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tanggal harus menggunakan format YYYY-MM-DD.'),
        ),
      );
      return;
    }

    Navigator.pop(context, {
      'name': nameController.text.trim(),
      'description': descriptionController.text.trim(),
      'category': categoryController.text.trim(),
      'price': price,
      'seller': sellerController.text.trim(),
      'distance': distanceController.text.trim(),
      'location': locationController.text.trim(),
      'expiry_date': expiry.isEmpty ? null : expiry,
      'stock': stock,
      'image': imageController.text.trim(),
      'status': status,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        isEditing ? 'Edit Makanan' : 'Tambah Makanan',
      ),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                buildField(
                  'Nama Makanan',
                  nameController,
                  required: true,
                ),
                buildField(
                  'Deskripsi',
                  descriptionController,
                  maxLines: 3,
                ),
                buildField(
                  'Kategori',
                  categoryController,
                  required: true,
                ),
                buildField(
                  'Harga',
                  priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  required: true,
                ),
                buildField('Penjual', sellerController),
                buildField('Jarak', distanceController),
                buildField('Lokasi', locationController),
                buildField(
                  'Tanggal Kedaluwarsa (YYYY-MM-DD)',
                  expiryController,
                ),
                buildField(
                  'Stok',
                  stockController,
                  keyboardType: TextInputType.number,
                  required: true,
                ),
                buildField(
                  'Data gambar (opsional)',
                  imageController,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(
                    labelText: 'Status Makanan',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'available',
                      child: Text('Tersedia'),
                    ),
                    DropdownMenuItem(
                      value: 'sold_out',
                      child: Text('Habis'),
                    ),
                    DropdownMenuItem(
                      value: 'unavailable',
                      child: Text('Tidak tersedia'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        status = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          onPressed: saveFood,
          icon: const Icon(Icons.save),
          label: const Text('Simpan'),
        ),
      ],
    );
  }
}

// ========================================
// HALAMAN KELOLA PESANAN
// ========================================

class AdminOrdersScreen extends StatelessWidget {
  const AdminOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminDataPage(
      title: 'Daftar Pesanan',
      icon: Icons.receipt_long_outlined,
      loadData: DatabaseHelper.instance.getAdminTransactions,
      emptyMessage: 'Belum ada transaksi pemesanan.',
      itemBuilder: (item) {
        final total = (item['total_price'] as num?)?.toDouble() ?? 0;

        return AdminDataCard(
          icon: Icons.receipt_long,
          title: item['food_name']?.toString() ?? 'Makanan tidak ditemukan',
          subtitle: item['user_name']?.toString() ?? 'Pengguna tidak ditemukan',
          details: [
            'ID Pesanan: ${item['id']}',
            'Email: ${item['user_email'] ?? '-'}',
            'Jumlah: ${item['quantity'] ?? 0}',
            'Total: Rp ${total.toStringAsFixed(0)}',
            'Status: ${item['status'] ?? '-'}',
            'Tanggal: ${item['created_at'] ?? '-'}',
          ],
        );
      },
    );
  }
}

// ========================================
// HALAMAN KELOLA DONASI
// ========================================

class AdminDonationsScreen extends StatefulWidget {
  const AdminDonationsScreen({super.key});

  @override
  State<AdminDonationsScreen> createState() => _AdminDonationsScreenState();
}

class _AdminDonationsScreenState extends State<AdminDonationsScreen> {
  List<Map<String, dynamic>> donations = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadDonations();
  }

  Future<void> loadDonations() async {
    try {
      final data = await DatabaseHelper.instance.getAdminDonations();

      if (!mounted) return;

      setState(() {
        donations = data;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat donasi: $e'),
        ),
      );
    }
  }

  Future<void> processDonation(
    Map<String, dynamic> donation,
    String status,
  ) async {
    final isApproved = status == 'approved';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isApproved ? 'Setujui Donasi?' : 'Tolak Donasi?',
        ),
        content: Text(
          isApproved
              ? 'Apakah kamu yakin ingin menyetujui donasi ${donation['food_name']}?'
              : 'Apakah kamu yakin ingin menolak donasi ${donation['food_name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isApproved ? Colors.green : Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(
              isApproved ? 'Ya, ACC' : 'Ya, Tolak',
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await DatabaseHelper.instance.updateDonationStatus(
        donationId: donation['id'] as int,
        status: status,
      );

      await loadDonations();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isApproved
                ? 'Donasi berhasil disetujui.'
                : 'Donasi berhasil ditolak.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses donasi: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Kelola Donasi',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: loadDonations,
                tooltip: 'Muat ulang',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(),
                )
              : RefreshIndicator(
                  onRefresh: loadDonations,
                  child: donations.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 100),
                            Center(
                              child: Text(
                                'Belum ada donasi yang tercatat.',
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: donations.length,
                          itemBuilder: (context, index) {
                            final item = donations[index];

                            final status =
                                item['status']?.toString() ?? 'pending';

                            final isPending = status == 'pending';

                            final isApproved = status == 'approved';

                            final statusColor = isPending
                                ? Colors.orange
                                : isApproved
                                    ? Colors.green
                                    : Colors.red;

                            return Card(
                              margin: const EdgeInsets.only(
                                bottom: 12,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.volunteer_activism,
                                          color: Colors.green,
                                          size: 30,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            item['food_name']?.toString() ??
                                                'Makanan tidak ditemukan',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Donatur: ${item['user_name'] ?? '-'}',
                                    ),
                                    Text(
                                      'Email: ${item['user_email'] ?? '-'}',
                                    ),
                                    Text(
                                      'Jumlah: ${item['quantity'] ?? 0}',
                                    ),
                                    Text(
                                      'Lokasi: ${item['food_location'] ?? '-'}',
                                    ),
                                    Text(
                                      'Tanggal: ${item['created_at'] ?? '-'}',
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Text(
                                          'Status: ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                statusColor.withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            status.toUpperCase(),
                                            style: TextStyle(
                                              color: statusColor,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isPending) ...[
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              onPressed: () => processDonation(
                                                item,
                                                'approved',
                                              ),
                                              icon: const Icon(
                                                Icons.check,
                                              ),
                                              label: const Text(
                                                'ACC',
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.green,
                                                foregroundColor: Colors.white,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              onPressed: () => processDonation(
                                                item,
                                                'rejected',
                                              ),
                                              icon: const Icon(
                                                Icons.close,
                                              ),
                                              label: const Text(
                                                'Tolak',
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.red,
                                                foregroundColor: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }
}

// ========================================
// KOMPONEN HALAMAN DATA ADMIN
// ========================================

class AdminDataPage extends StatefulWidget {
  final String title;
  final IconData icon;
  final Future<List<Map<String, dynamic>>> Function() loadData;
  final String emptyMessage;
  final Widget Function(Map<String, dynamic>) itemBuilder;

  const AdminDataPage({
    super.key,
    required this.title,
    required this.icon,
    required this.loadData,
    required this.emptyMessage,
    required this.itemBuilder,
  });

  @override
  State<AdminDataPage> createState() => _AdminDataPageState();
}

class _AdminDataPageState extends State<AdminDataPage> {
  late Future<List<Map<String, dynamic>>> dataFuture;

  @override
  void initState() {
    super.initState();
    dataFuture = widget.loadData();
  }

  Future<void> refreshData() async {
    final future = widget.loadData();

    setState(() {
      dataFuture = future;
    });

    await future;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                const Text('Gagal mengambil data.'),
                TextButton(
                  onPressed: refreshData,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final items = snapshot.data ?? [];

        return RefreshIndicator(
          onRefresh: refreshData,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Icon(widget.icon, size: 26, color: Colors.green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${items.length} data',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: Column(
                    children: [
                      Icon(
                        widget.icon,
                        size: 54,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.emptyMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                )
              else
                ...items.map(widget.itemBuilder),
            ],
          ),
        );
      },
    );
  }
}

// ========================================
// KARTU DATA ADMIN
// ========================================

class AdminDataCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> details;

  const AdminDataCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.details,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: Colors.green.withValues(alpha: 0.12),
                  child: Icon(icon, color: Colors.green),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...details.map(
              (detail) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  detail,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
