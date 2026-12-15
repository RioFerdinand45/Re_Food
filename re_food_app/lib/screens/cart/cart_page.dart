import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_food_image.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key, required this.userId});

  final int userId;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final _db = DatabaseHelper.instance;
  List<_CartItem> _items = [];
  bool _loading = true;
  bool _busy = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _db.getCart(widget.userId);
      if (!mounted) return;
      setState(() {
        _items = rows.map(_CartItem.fromRow).toList();
        _loadFailed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  void _showError(Object error) {
    final message = error is StateError
        ? error.message.toString()
        : 'Perubahan keranjang gagal. Coba lagi.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setQuantity(_CartItem item, int quantity) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _db.setCartQuantity(
          userId: widget.userId, foodId: item.id, quantity: quantity);
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkout(double total) async {
    if (_busy) return;
    final quantities = {for (final item in _items) item.id: item.quantity};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi pesanan keranjang'),
        content: Text(
          '${quantities.length} menu · Total ${_price(total)}\n\n'
          'Pembayaran dan pengambilan diatur langsung dengan pemberi makanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Buat pesanan'),
          ),
        ],
      ),
    );
    if (!mounted || _busy || confirmed != true) return;

    setState(() => _busy = true);
    try {
      final orderId = await _db.checkoutCart(
        widget.userId,
        expectedQuantities: quantities,
        expectedTotal: total,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pesanan #$orderId berhasil dibuat.')),
      );
      Navigator.pop(context, orderId);
    } catch (error) {
      if (!mounted) return;
      _showError(error);
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasItems = !_loading && !_loadFailed && _items.isNotEmpty;
    final total = _items.fold<double>(0, (amount, item) => amount + item.total);
    final canCheckout = hasItems && _items.every((item) => item.canOrder);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Keranjang')),
        body: _buildBody(context),
        bottomNavigationBar: hasItems
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Total ${_price(total)}',
                        style: Theme.of(context).textTheme.titleMedium),
                    if (!canCheckout)
                      const Text(
                          'Sesuaikan jumlah atau hapus menu yang habis.'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed:
                          canCheckout && !_busy ? () => _checkout(total) : null,
                      child: const Text('Pesan semua'),
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Keranjang gagal dimuat.'),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.shopping_cart_outlined, size: 48, color: muted),
              const SizedBox(height: 12),
              const Text('Keranjang masih kosong.'),
              TextButton(
                onPressed: _busy ? null : () => Navigator.pop(context),
                child: const Text('Pilih makanan'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _busy ? () async {} : _load,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _items[index];
                return _CartItemCard(
                  item: item,
                  onRemove: _busy ? null : () => _setQuantity(item, 0),
                  onDecrease: !_busy &&
                          item.available &&
                          item.stock > 0 &&
                          item.quantity > 1
                      ? () => _setQuantity(
                          item, math.min(item.quantity - 1, item.stock))
                      : null,
                  onIncrease:
                      !_busy && item.available && item.quantity < item.stock
                          ? () => _setQuantity(item, item.quantity + 1)
                          : null,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CartItem {
  _CartItem.fromRow(Map<String, dynamic> row)
      : id = row['id'] as int,
        name = row['name'] as String,
        seller = row['seller'] as String? ?? '',
        image = row['image'] as String? ?? '',
        price = row['price'] as num,
        stock = row['stock'] as int,
        quantity = row['quantity'] as int,
        available = row['is_available'] == true;

  final int id, stock, quantity;
  final String name, seller, image;
  final num price;
  final bool available;

  double get total => (price * quantity).toDouble();
  bool get canOrder => available && quantity <= stock;
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onRemove,
    required this.onDecrease,
    required this.onIncrease,
  });

  final _CartItem item;
  final VoidCallback? onRemove, onDecrease, onIncrease;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.square(
                    dimension: 56,
                    child: LocalFoodImage(item.image),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name,
                          style: Theme.of(context).textTheme.titleSmall),
                      if (item.seller.isNotEmpty) Text(item.seller),
                      Text('${_price(item.price)} / paket'),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus ${item.name}',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            if (!item.canOrder)
              Text(
                item.available
                    ? 'Stok tersisa ${item.stock} paket.'
                    : 'Menu ini sudah tidak tersedia.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Kurangi ${item.name}',
                  onPressed: onDecrease,
                  icon: const Icon(Icons.remove),
                ),
                Text('${item.quantity} paket'),
                IconButton(
                  tooltip: 'Tambah ${item.name}',
                  onPressed: onIncrease,
                  icon: const Icon(Icons.add),
                ),
                Text(_price(item.total),
                    style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _price(num amount) => 'Rp ${amount.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    )}';
