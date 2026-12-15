import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../database/database_helper.dart';
import '../../theme/app_theme.dart' as theme;

final _db = DatabaseHelper.instance;

class ProfileHub extends StatefulWidget {
  const ProfileHub({
    super.key,
    required this.user,
    required this.onLogout,
    required this.onUserChanged,
  });

  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  final ValueChanged<Map<String, dynamic>> onUserChanged;

  @override
  State<ProfileHub> createState() => _ProfileHubState();
}

class _ProfileHubState extends State<ProfileHub> {
  late Map<String, dynamic> _user;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _user = Map<String, dynamic>.from(widget.user);
  }

  @override
  void didUpdateWidget(covariant ProfileHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    _user = Map<String, dynamic>.from(widget.user);
  }

  int get _userId => (_user['id'] as num).toInt();

  Future<void> _editProfile() async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => _EditProfilePage(user: _user)),
    );
    if (!mounted || updated == null) return;
    setState(() => _user = updated);
    widget.onUserChanged(Map<String, dynamic>.from(updated));
    _message(context, 'Profil berhasil diperbarui.');
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await _confirm(
      context,
      title: 'Keluar dari akun?',
      message: 'Sesi login tersimpan akan dihapus. Data akun tetap tersedia.',
      action: 'Keluar',
    );
    if (!mounted || !confirmed) return;
    setState(() => _loggingOut = true);
    try {
      await _db.clearSession();
      if (!mounted) return;
      widget.onLogout();
    } catch (error) {
      if (mounted) _message(context, _errorText(error));
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _open(Widget page) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final name = _text(_user['name'], 'Pengguna');
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text('Akun saya', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 20),
          _Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: theme.paleGreen,
                      child: Text(
                        name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: theme.darkGreen,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 4),
                          Text(_user['role'] == 'admin'
                              ? 'Administrator'
                              : 'Anggota Re-Food'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _DetailRow(label: 'Email', value: _text(_user['email'])),
                _DetailRow(label: 'Telepon', value: _text(_user['phone'])),
                _DetailRow(
                    label: 'Bergabung', value: _date(_user['created_at'])),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _editProfile,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Ubah profil'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _menu(
              Icons.receipt_long_outlined,
              'Riwayat pesanan',
              'Detail dan status pesanan Anda',
              () => _open(OrderHistoryPage(userId: _userId))),
          if (_user['role'] == 'admin')
            _menu(
                Icons.fact_check_outlined,
                'Kelola pesanan',
                'Selesaikan pesanan dan tinjau pengajuan pembatalan',
                () => _open(OrderHistoryPage(userId: _userId, admin: true))),
          _menu(
              Icons.volunteer_activism_outlined,
              'Riwayat donasi',
              'Pantau persetujuan dan ubah donasi tertunda',
              () => _open(DonationHistoryPage(userId: _userId))),
          _menu(
              Icons.location_on_outlined,
              'Alamat tersimpan',
              'Kelola alamat dan alamat utama',
              () => _open(AddressesPage(userId: _userId))),
          _menu(Icons.tune_outlined, 'Pengaturan', 'Login dan ukuran teks',
              () => _open(SettingsPage(userId: _userId))),
          _menu(Icons.help_outline, 'Bantuan', 'Panduan penggunaan Re-Food',
              () => _open(const HelpPage())),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _loggingOut ? null : _logout,
            icon:
                _loggingOut ? const _SmallProgress() : const Icon(Icons.logout),
            label: Text(_loggingOut ? 'Keluar…' : 'Keluar dari akun'),
          ),
        ],
      ),
    );
  }

  Widget _menu(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Icon(icon, color: theme.green),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _EditProfilePage extends StatefulWidget {
  const _EditProfilePage({required this.user});
  final Map<String, dynamic> user;

  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user['name']?.toString() ?? '');
    _email =
        TextEditingController(text: widget.user['email']?.toString() ?? '');
    _phone =
        TextEditingController(text: widget.user['phone']?.toString() ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await _db.updateProfile(
        userId: (widget.user['id'] as num).toInt(),
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: 'Ubah profil',
      saving: _saving,
      error: _error,
      onSave: _save,
      child: Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama lengkap'),
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              validator: (value) {
                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                    .hasMatch(value?.trim() ?? '')) {
                  return 'Masukkan alamat email yang valid.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              decoration:
                  const InputDecoration(labelText: 'Telepon (opsional)'),
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              validator: (value) {
                if (value != null &&
                    value.trim().isNotEmpty &&
                    !RegExp(r'^\+?[0-9 ()-]{6,20}$').hasMatch(value.trim())) {
                  return 'Masukkan nomor telepon yang valid.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}

abstract class _RecordsState<T extends StatefulWidget> extends State<T> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  bool busy = false;
  String? error;
  int _loadVersion = 0;

  Future<List<Map<String, dynamic>>> fetchRows();

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted) return;
    final version = ++_loadVersion;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await fetchRows();
      if (mounted && version == _loadVersion) setState(() => rows = result);
    } catch (failure) {
      if (mounted && version == _loadVersion) {
        setState(() => error = _errorText(failure));
      }
    } finally {
      if (mounted && version == _loadVersion) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> mutate(Future<void> Function() action, String success) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (!mounted) return;
      _message(context, success);
      await reload();
    } catch (failure) {
      if (!mounted) return;
      _message(context, _errorText(failure));
      await reload();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key, required this.userId, this.admin = false});
  final int userId;
  final bool admin;

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends _RecordsState<OrderHistoryPage> {
  String _status = 'all';

  @override
  Future<List<Map<String, dynamic>>> fetchRows() => widget.admin
      ? _db.getAdminTransactions()
      : _db.getTransactions(widget.userId);

  Future<void> _complete(_Order order) async {
    if (busy) return;
    final confirmed = await _confirm(
      context,
      title: 'Selesaikan pesanan?',
      message: 'Pastikan semua menu pada pesanan #${order.id} sudah diambil.',
      action: 'Selesaikan pesanan',
    );
    if (!mounted || !confirmed) return;
    await mutate(
      () => _db.completeOrder(orderId: order.id, adminId: widget.userId),
      'Pesanan selesai.',
    );
  }

  Future<void> _requestCancellation(_Order order) async {
    if (busy) return;
    final reason = await _askForReason(
      context,
      title: 'Ajukan pembatalan',
      message:
          'Admin akan meninjau alasan pembatalan untuk semua menu di pesanan #${order.id}.',
      label: 'Alasan pembatalan',
      hint: 'Contoh: Saya berhalangan mengambil pesanan di lokasi penyedia.',
      action: 'Kirim pengajuan',
    );
    if (!mounted || reason == null) return;
    await mutate(
      () => _db.requestOrderCancellation(
        orderId: order.id,
        userId: widget.userId,
        reason: reason,
      ),
      'Pengajuan pembatalan dikirim ke admin.',
    );
  }

  Future<void> _decideCancellation(_Order order,
      {required bool approve}) async {
    if (busy) return;
    final requestId = order.first['cancellation_id'] as int;
    final reason = _text(order.first['cancellation_reason']);
    String? note;
    if (approve) {
      final confirmed = await _confirm(
        context,
        title: 'Setujui pembatalan?',
        message:
            'Semua menu di pesanan #${order.id} akan dibatalkan dan stoknya dikembalikan.\n\nAlasan pemesan\n$reason',
        action: 'Setujui pembatalan',
      );
      if (!mounted || !confirmed) return;
    } else {
      note = await _askForReason(
        context,
        title: 'Tolak pembatalan?',
        message:
            'Pesanan #${order.id} akan tetap diproses. Alasan penolakan dapat dibaca pemesan.\n\nAlasan pemesan\n$reason',
        label: 'Alasan penolakan',
        hint:
            'Contoh: Pesanan sudah disiapkan dan pengambilan sudah disepakati.',
        action: 'Tolak pengajuan',
      );
      if (!mounted || note == null) return;
    }
    await mutate(
      () => _db.decideOrderCancellation(
        orderId: order.id,
        requestId: requestId,
        adminId: widget.userId,
        approve: approve,
        note: note,
      ),
      approve ? 'Pembatalan disetujui.' : 'Pengajuan pembatalan ditolak.',
    );
  }

  Future<void> _review(Map<String, dynamic> item) async {
    if (busy) return;
    final review = await showDialog<(int, String)>(
      context: context,
      builder: (_) => _ReviewDialog(
        foodName: _text(item['food_name'], 'Makanan'),
        rating: (item['review_rating'] as num?)?.toInt(),
        comment: _text(item['review_comment'], ''),
      ),
    );
    if (!mounted || review == null) return;
    await mutate(
      () => _db.saveFoodReview(
        transactionId: item['id'] as int,
        userId: widget.userId,
        rating: review.$1,
        comment: review.$2,
      ),
      'Ulasan disimpan.',
    );
  }

  Future<void> _details(_Order order) async {
    final itemToReview = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Pesanan #${order.id}'),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusBadge(status: order.displayStatus),
              const SizedBox(height: 16),
              if (widget.admin) ...[
                _DetailRow(
                    label: 'Pemesan', value: _text(order.first['user_name'])),
                _DetailRow(
                    label: 'Email', value: _text(order.first['user_email'])),
              ],
              _DetailRow(label: 'Total', value: _rupiah(order.total)),
              _DetailRow(
                  label: 'Dibuat',
                  value: _date(order.first['created_at'], time: true)),
              if (order.cancellationStatus != null) ...[
                _OrderCancellationDetails(order: order, full: true),
                const Divider(height: 24),
              ],
              for (final item in order.items) ...[
                _OrderMenuDetails(
                  item: item,
                  onReview:
                      !widget.admin && !busy && order.status == 'completed'
                          ? () => Navigator.of(context).pop(item)
                          : null,
                ),
                if (item != order.items.last) const Divider(height: 24),
              ],
              const SizedBox(height: 8),
              const Text('Ambil setiap menu di lokasi penyedianya.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    if (!mounted || itemToReview == null) return;
    await _review(itemToReview);
  }

  List<Widget> _actions(_Order order) {
    if (order.status == 'pending') {
      if (order.cancellationStatus == 'pending') {
        if (!widget.admin) return const [];
        return [
          FilledButton(
            onPressed:
                busy ? null : () => _decideCancellation(order, approve: true),
            child: const Text('Setujui pembatalan'),
          ),
          OutlinedButton(
            onPressed:
                busy ? null : () => _decideCancellation(order, approve: false),
            child: const Text('Tolak pembatalan'),
          ),
        ];
      }
      if (widget.admin) {
        return [
          FilledButton.icon(
            onPressed: busy ? null : () => _complete(order),
            icon: const Icon(Icons.check),
            label: const Text('Selesaikan'),
          ),
        ];
      }
      return [
        OutlinedButton(
          onPressed: busy ? null : () => _requestCancellation(order),
          child: const Text('Ajukan pembatalan'),
        ),
      ];
    }
    if (widget.admin || order.status != 'completed') return const [];
    final singleItem = order.items.length == 1;
    return [
      OutlinedButton.icon(
        onPressed: busy
            ? null
            : () => singleItem ? _review(order.first) : _details(order),
        icon: const Icon(Icons.star_outline),
        label: Text(singleItem ? _reviewLabel(order.first) : 'Beri ulasan'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.canvas,
      appBar:
          widget.admin ? null : AppBar(title: const Text('Riwayat pesanan')),
      body: _HistoryBody<_Order>(
        rows: _Order.group(rows),
        loading: loading,
        busy: busy,
        error: error,
        status: _status,
        statuses: const [
          'pending',
          'cancellation_pending',
          'completed',
          'cancelled',
          'cancellation_rejected',
        ],
        matchesStatus: (order, status) => order.matchesStatus(status),
        onStatus: (value) => setState(() => _status = value),
        onRefresh: reload,
        empty: 'Belum ada pesanan.',
        buildRecord: (order) => _RecordCard(
          row: order.cardRow,
          subtitle: '${order.quantity} porsi • ${_rupiah(order.total)}',
          statusDetails: order.cancellationStatus == null
              ? null
              : _OrderCancellationDetails(order: order),
          onDetails: () => _details(order),
          actions: _actions(order),
        ),
      ),
    );
  }
}

class _Order {
  const _Order(this.id, this.items);

  final int id;
  final List<Map<String, dynamic>> items;

  Map<String, dynamic> get first => items.first;
  String get status => first['status'] as String;
  String? get cancellationStatus => first['cancellation_status'] as String?;
  String get displayStatus =>
      cancellationStatus == 'pending' ? 'cancellation_pending' : status;
  int get quantity =>
      items.fold(0, (sum, item) => sum + (item['quantity'] as int));
  num get total =>
      items.fold(0, (sum, item) => sum + (item['total_price'] as num));

  Map<String, dynamic> get cardRow => {
        ...first,
        'id': id,
        'status': displayStatus,
        if (items.length > 1)
          'food_name':
              '${_text(first['food_name'], 'Makanan')} + ${items.length - 1} menu',
      };

  bool matchesStatus(String filter) => switch (filter) {
        'cancellation_pending' => cancellationStatus == 'pending',
        'cancellation_rejected' => cancellationStatus == 'rejected',
        'pending' => status == filter && cancellationStatus != 'pending',
        _ => status == filter,
      };

  static List<_Order> group(List<Map<String, dynamic>> rows) {
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final row in rows.reversed) {
      final id = (row['checkout_id'] ?? row['id']) as int;
      groups.putIfAbsent(id, () => []).add(row);
    }
    return [
      for (final entry in groups.entries.toList().reversed)
        _Order(entry.key, entry.value),
    ];
  }
}

class _OrderCancellationDetails extends StatelessWidget {
  const _OrderCancellationDetails({required this.order, this.full = false});

  final _Order order;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final status = order.cancellationStatus;
    final reason = _text(order.first['cancellation_reason'], '');
    final note = _text(order.first['cancellation_admin_note'], '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status != 'pending')
          Text(
            status == 'approved'
                ? 'Pembatalan disetujui'
                : 'Pembatalan ditolak',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        if (reason.isNotEmpty)
          Text('Alasan pembatalan: $reason',
              maxLines: full ? null : 2,
              overflow: full ? null : TextOverflow.ellipsis),
        if (note.isNotEmpty)
          Text('Catatan admin: $note',
              maxLines: full ? null : 2,
              overflow: full ? null : TextOverflow.ellipsis),
      ],
    );
  }
}

class _OrderMenuDetails extends StatelessWidget {
  const _OrderMenuDetails({required this.item, this.onReview});

  final Map<String, dynamic> item;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final rating = item['review_rating'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 60,
              child: _FoodImage(value: item['food_image'], height: 60),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_text(item['food_name'], 'Makanan'),
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(
                      '${item['quantity']} porsi • ${_rupiah(item['total_price'])}'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _DetailRow(label: 'Penyedia', value: _text(item['food_seller'])),
        _DetailRow(
          label: 'Lokasi pengambilan',
          value: _text(item['food_location']),
        ),
        if (onReview != null) ...[
          if (rating != null) Text('Ulasan Anda: $rating/5'),
          OutlinedButton(
            onPressed: onReview,
            child: Text(_reviewLabel(item)),
          ),
        ],
      ],
    );
  }
}

String _reviewLabel(Map<String, dynamic> item) =>
    item['review_rating'] == null ? 'Tulis ulasan' : 'Edit ulasan';

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.foodName,
    required this.rating,
    required this.comment,
  });

  final String foodName;
  final int? rating;
  final String comment;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _form = GlobalKey<FormState>();
  int? _selectedRating;
  String _comment = '';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.rating == null ? 'Tulis ulasan' : 'Edit ulasan'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.foodName,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            FormField<int>(
              initialValue: widget.rating,
              validator: (value) =>
                  value == null ? 'Pilih jumlah bintang.' : null,
              onSaved: (value) => _selectedRating = value,
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Penilaian'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (var value = 1; value <= 5; value++)
                        ChoiceChip(
                          label: Text('$value bintang'),
                          selected: field.value == value,
                          onSelected: (selected) =>
                              field.didChange(selected ? value : null),
                        ),
                    ],
                  ),
                  if (field.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(field.errorText!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: widget.comment,
              decoration: const InputDecoration(labelText: 'Komentar'),
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              onSaved: (value) => _comment = value?.trim() ?? '',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        FilledButton(
          onPressed: () {
            final state = _form.currentState!;
            if (!state.validate()) return;
            state.save();
            Navigator.of(context).pop((_selectedRating!, _comment));
          },
          child: const Text('Simpan ulasan'),
        ),
      ],
    );
  }
}

Future<String?> _askForReason(
  BuildContext context, {
  required String title,
  required String message,
  required String label,
  required String hint,
  required String action,
}) {
  final form = GlobalKey<FormState>();
  var reason = '';
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 12),
            TextFormField(
              decoration: InputDecoration(labelText: label, hintText: hint),
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              validator: (value) => (value?.trim().characters.length ?? 0) < 10
                  ? 'Jelaskan alasannya dalam minimal 10 karakter.'
                  : null,
              onSaved: (value) => reason = value!.trim(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        FilledButton(
          onPressed: () {
            final state = form.currentState!;
            if (!state.validate()) return;
            state.save();
            Navigator.of(context).pop(reason);
          },
          child: Text(action),
        ),
      ],
    ),
  );
}

class DonationHistoryPage extends StatefulWidget {
  const DonationHistoryPage({super.key, required this.userId});
  final int userId;

  @override
  State<DonationHistoryPage> createState() => _DonationHistoryPageState();
}

class _DonationHistoryPageState extends _RecordsState<DonationHistoryPage> {
  String _status = 'all';

  @override
  Future<List<Map<String, dynamic>>> fetchRows() =>
      _db.getDonations(widget.userId);

  Future<void> _edit(Map<String, dynamic> row) async {
    if (busy) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _EditDonationPage(userId: widget.userId, donation: row),
    ));
    if (!mounted) return;
    if (saved == true) _message(context, 'Donasi berhasil diperbarui.');
    await reload();
  }

  Future<void> _cancel(Map<String, dynamic> row) async {
    if (busy) return;
    final confirmed = await _confirm(
      context,
      title: 'Batalkan donasi?',
      message:
          'Donasi “${_text(row['food_name'])}” akan dibatalkan dan tidak diajukan untuk persetujuan. Tindakan ini tidak dapat dibatalkan.',
      action: 'Batalkan donasi',
    );
    if (!mounted || !confirmed) return;
    await mutate(
      () => _db.cancelDonation(
        donationId: (row['id'] as num).toInt(),
        userId: widget.userId,
      ),
      'Donasi dibatalkan.',
    );
  }

  void _details(Map<String, dynamic> row) {
    _showDetails(context, title: 'Donasi #${row['id']}', row: row, details: [
      _DetailRow(label: 'Jumlah', value: '${row['quantity']} porsi'),
      const _DetailRow(label: 'Total harga', value: 'Gratis (donasi)'),
      _DetailRow(label: 'Dibuat', value: _date(row['created_at'], time: true)),
      _DetailRow(label: 'Kategori', value: _text(row['food_category'])),
      _DetailRow(
          label: 'Lokasi pengambilan', value: _text(row['food_location'])),
      _DetailRow(label: 'Kedaluwarsa', value: _date(row['food_expiry_date'])),
      _DetailRow(label: 'Deskripsi', value: _text(row['food_description'])),
      const SizedBox(height: 12),
      Text(_donationExplanation(row['status']?.toString() ?? '')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.canvas,
      appBar: AppBar(title: const Text('Riwayat donasi')),
      body: _HistoryBody(
        rows: rows,
        loading: loading,
        busy: busy,
        error: error,
        status: _status,
        statuses: const ['pending', 'approved', 'rejected', 'cancelled'],
        matchesStatus: (row, status) => row['status'] == status,
        onStatus: (value) => setState(() => _status = value),
        onRefresh: reload,
        empty: 'Belum ada donasi.',
        buildRecord: (row) => _RecordCard(
          row: row,
          subtitle: '${row['quantity']} porsi • ${_text(row['food_category'])}',
          explanation: _donationExplanation(row['status']?.toString() ?? ''),
          onDetails: () => _details(row),
          actions: row['status'] == 'pending'
              ? [
                  FilledButton.icon(
                    onPressed: busy ? null : () => _edit(row),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Ubah donasi'),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : () => _cancel(row),
                    child: const Text('Batalkan'),
                  ),
                ]
              : const [],
        ),
      ),
    );
  }
}

class _EditDonationPage extends StatefulWidget {
  const _EditDonationPage({required this.userId, required this.donation});
  final int userId;
  final Map<String, dynamic> donation;

  @override
  State<_EditDonationPage> createState() => _EditDonationPageState();
}

class _EditDonationPageState extends State<_EditDonationPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late final TextEditingController _category;
  late final TextEditingController _location;
  late final TextEditingController _description;
  late final TextEditingController _expiry;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.donation;
    _name = TextEditingController(text: row['food_name']?.toString() ?? '');
    _quantity = TextEditingController(text: row['quantity']?.toString() ?? '');
    _category =
        TextEditingController(text: row['food_category']?.toString() ?? '');
    _location =
        TextEditingController(text: row['food_location']?.toString() ?? '');
    _description =
        TextEditingController(text: row['food_description']?.toString() ?? '');
    final parsed = DateTime.tryParse(row['food_expiry_date']?.toString() ?? '');
    _expiry =
        TextEditingController(text: parsed == null ? '' : _isoDate(parsed));
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _quantity,
      _category,
      _location,
      _description,
      _expiry
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validateExpiry(String? value) {
    final raw = value?.trim() ?? '';
    final parsed = DateTime.tryParse(raw);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw) ||
        parsed == null ||
        _isoDate(parsed) != raw) {
      return 'Gunakan tanggal valid dengan format YYYY-MM-DD.';
    }
    final now = DateTime.now();
    if (parsed.isBefore(DateTime(now.year, now.month, now.day))) {
      return 'Tanggal kedaluwarsa tidak boleh sebelum hari ini.';
    }
    return null;
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final parsed = DateTime.tryParse(_expiry.text);
    final last = DateTime(now.year + 20, 12, 31);
    final initial =
        parsed != null && !parsed.isBefore(first) && !parsed.isAfter(last)
            ? parsed
            : first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Tanggal kedaluwarsa',
      cancelText: 'Kembali',
      confirmText: 'Pilih tanggal',
    );
    if (mounted && picked != null) _expiry.text = _isoDate(picked);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _db.updatePendingDonation(
        donationId: (widget.donation['id'] as num).toInt(),
        userId: widget.userId,
        quantity: int.parse(_quantity.text.trim()),
        foodData: {
          'name': _name.text.trim(),
          'category': _category.text.trim(),
          'location': _location.text.trim(),
          'description': _description.text.trim(),
          'expiry_date': _expiry.text.trim(),
          'image': widget.donation['food_image'],
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: 'Ubah donasi',
      saving: _saving,
      error: _error,
      onSave: _save,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FoodImage(value: widget.donation['food_image'], height: 180),
            const SizedBox(height: 20),
            const Text(
                'Donasi hanya dapat diubah selama menunggu persetujuan. Foto yang sudah tersimpan tetap digunakan.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama makanan'),
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _quantity,
              decoration: const InputDecoration(labelText: 'Jumlah porsi'),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) {
                final number = int.tryParse(value?.trim() ?? '');
                return number == null || number <= 0
                    ? 'Jumlah porsi harus lebih dari 0.'
                    : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _location,
              decoration:
                  const InputDecoration(labelText: 'Lokasi pengambilan'),
              minLines: 2,
              maxLines: 4,
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Deskripsi makanan'),
              minLines: 3,
              maxLines: 6,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _expiry,
              decoration: InputDecoration(
                labelText: 'Tanggal kedaluwarsa',
                hintText: 'YYYY-MM-DD',
                suffixIcon: IconButton(
                  tooltip: 'Pilih tanggal',
                  onPressed: _pickExpiry,
                  icon: const Icon(Icons.calendar_today_outlined),
                ),
              ),
              keyboardType: TextInputType.datetime,
              validator: _validateExpiry,
            ),
          ],
        ),
      ),
    );
  }
}

class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key, required this.userId});
  final int userId;

  @override
  State<AddressesPage> createState() => _AddressesPageState();
}

class _AddressesPageState extends _RecordsState<AddressesPage> {
  @override
  Future<List<Map<String, dynamic>>> fetchRows() =>
      _db.getAddresses(widget.userId);

  Future<void> _edit([Map<String, dynamic>? row]) async {
    if (busy) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _EditAddressPage(userId: widget.userId, address: row),
    ));
    if (!mounted || saved != true) return;
    _message(context, 'Alamat berhasil disimpan.');
    await reload();
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    if (busy) return;
    final confirmed = await _confirm(
      context,
      title: 'Hapus alamat?',
      message:
          'Alamat “${_text(row['label'])}” akan dihapus.${row['is_default'] == 1 ? ' Jika masih ada alamat lain, alamat tersebut akan menjadi alamat utama.' : ''}',
      action: 'Hapus alamat',
    );
    if (!mounted || !confirmed) return;
    await mutate(
      () => _db.deleteAddress(
          userId: widget.userId, id: (row['id'] as num).toInt()),
      'Alamat dihapus.',
    );
  }

  Future<void> _makeDefault(Map<String, dynamic> row) async {
    if (busy) return;
    final confirmed = await _confirm(
      context,
      title: 'Jadikan alamat utama?',
      message:
          'Alamat “${_text(row['label'])}” akan menggantikan alamat utama saat ini.',
      action: 'Jadikan utama',
    );
    if (!mounted || !confirmed) return;
    await mutate(
      () => _db.setDefaultAddress(
          userId: widget.userId, id: (row['id'] as num).toInt()),
      'Alamat utama diperbarui.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.canvas,
      appBar: AppBar(title: const Text('Alamat tersimpan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy || loading ? null : () => _edit(),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Tambah alamat'),
              ),
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: _LoadBody(
              loading: loading,
              error: error,
              onRetry: reload,
              child: RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  children: [
                    const Text(
                        'Alamat disimpan sebagai catatan pribadi. Lokasi pengambilan pesanan tetap mengikuti penyedia makanan.'),
                    const SizedBox(height: 16),
                    if (rows.isEmpty)
                      const _EmptyState(
                          icon: Icons.location_on_outlined,
                          text:
                              'Belum ada alamat tersimpan. Tambahkan alamat pertama Anda.'),
                    for (final row in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _Surface(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_text(row['label']),
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              if (row['is_default'] == 1) ...[
                                const SizedBox(height: 8),
                                const Chip(
                                    label: Text('Alamat utama'),
                                    avatar: Icon(Icons.check_circle_outline,
                                        size: 18)),
                              ],
                              const SizedBox(height: 8),
                              Text(_text(row['address'])),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (row['is_default'] != 1)
                                    OutlinedButton(
                                        onPressed: busy
                                            ? null
                                            : () => _makeDefault(row),
                                        child: const Text('Jadikan utama')),
                                  TextButton.icon(
                                      onPressed: busy ? null : () => _edit(row),
                                      icon: const Icon(Icons.edit_outlined),
                                      label: const Text('Ubah')),
                                  TextButton.icon(
                                      onPressed:
                                          busy ? null : () => _delete(row),
                                      icon: const Icon(Icons.delete_outline),
                                      label: const Text('Hapus')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditAddressPage extends StatefulWidget {
  const _EditAddressPage({required this.userId, this.address});
  final int userId;
  final Map<String, dynamic>? address;

  @override
  State<_EditAddressPage> createState() => _EditAddressPageState();
}

class _EditAddressPageState extends State<_EditAddressPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _label;
  late final TextEditingController _address;
  late bool _default;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _label =
        TextEditingController(text: widget.address?['label']?.toString() ?? '');
    _address = TextEditingController(
        text: widget.address?['address']?.toString() ?? '');
    _default = widget.address?['is_default'] == 1;
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_default && widget.address?['is_default'] != 1) {
      final confirmed = await _confirm(
        context,
        title: 'Simpan sebagai alamat utama?',
        message:
            'Alamat ini akan menjadi alamat utama dan menggantikan pilihan sebelumnya jika ada.',
        action: 'Simpan alamat',
      );
      if (!mounted || !confirmed) return;
    }
    if (!mounted || _saving) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _db.saveAddress(
        userId: widget.userId,
        id: (widget.address?['id'] as num?)?.toInt(),
        label: _label.text,
        address: _address.text,
        isDefault: _default,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: widget.address == null ? 'Tambah alamat' : 'Ubah alamat',
      saving: _saving,
      error: _error,
      onSave: _save,
      child: Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _label,
              decoration: const InputDecoration(
                  labelText: 'Label alamat',
                  hintText: 'Rumah, kantor, atau lainnya'),
              textCapitalization: TextCapitalization.words,
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Alamat lengkap'),
              minLines: 3,
              maxLines: 6,
              keyboardType: TextInputType.streetAddress,
              validator: _required,
            ),
            const SizedBox(height: 16),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Alamat utama'),
              subtitle: Text(widget.address?['is_default'] == 1
                  ? 'Pilih alamat lain dari daftar untuk mengganti alamat utama.'
                  : 'Alamat pertama otomatis menjadi alamat utama.'),
              value: _default,
              onChanged: widget.address?['is_default'] == 1
                  ? null
                  : (value) => setState(() => _default = value),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.userId});
  final int userId;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loading = true;
  bool _saving = false;
  bool _remember = true;
  double _scale = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final settings = await _db.getUserSettings(widget.userId);
      if (!mounted) return;
      final scale = (settings['text_scale'] as num).toDouble();
      final remember = settings['remember_login'] == 1;
      setState(() {
        _remember = remember;
        _scale = scale;
      });
      theme.AppPreferences.textScale.value = scale;
      theme.AppPreferences.rememberLogin.value = remember;
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool? remember, double? scale}) async {
    if (_saving) return;
    final nextRemember = remember ?? _remember;
    final nextScale = scale ?? _scale;
    setState(() => _saving = true);
    try {
      await _db.updateUserSettings(
        userId: widget.userId,
        rememberLogin: nextRemember,
        textScale: nextScale,
      );
      if (!mounted) return;
      setState(() {
        _remember = nextRemember;
        _scale = nextScale;
      });
      theme.AppPreferences.textScale.value = nextScale;
      theme.AppPreferences.rememberLogin.value = nextRemember;
      if (nextRemember) {
        try {
          await _db.saveSession(widget.userId);
        } catch (_) {
          if (mounted) {
            _message(context,
                'Pengaturan tersimpan, tetapi sesi login gagal disimpan. Coba aktifkan kembali Ingat login.');
          }
          return;
        }
      }
      if (mounted) _message(context, 'Pengaturan tersimpan.');
    } catch (error) {
      if (mounted) _message(context, _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scales = <double>{1, 1.15, 1.3, 1.5, _scale}.toList()..sort();
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: theme.canvas,
        appBar: AppBar(title: const Text('Pengaturan')),
        body: _LoadBody(
          loading: _loading,
          error: _error,
          onRetry: _load,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_saving) const LinearProgressIndicator(),
              _Surface(
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ingat login'),
                  subtitle: const Text(
                      'Aktif: akun dibuka kembali saat aplikasi dijalankan di perangkat ini. Nonaktif: login kembali setelah aplikasi ditutup.'),
                  value: _remember,
                  onChanged: _saving ? null : (value) => _save(remember: value),
                ),
              ),
              const SizedBox(height: 16),
              _Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ukuran teks',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text(
                        'Pilihan berlaku langsung di aplikasi dan disimpan untuk akun ini.'),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final scale in scales)
                          ChoiceChip(
                            label: Text('${(scale * 100).round()}%'),
                            selected: (_scale - scale).abs() < 0.001,
                            onSelected: _saving
                                ? null
                                : (selected) {
                                    if (selected) _save(scale: scale);
                                  },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Berbagi makanan, mengurangi makanan terbuang.'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                  'Pengaturan dan data akun disimpan pada perangkat ini. Tidak ada sinkronisasi ke perangkat lain.',
                  style: TextStyle(color: theme.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    const questions = <(String, String)>[
      (
        'Bagaimana cara mengambil pesanan?',
        'Buka riwayat pesanan, lalu pilih Lihat detail. Ambil makanan di lokasi penyedia yang tercantum. Aplikasi tidak menyediakan pengiriman atau pelacakan kurir.'
      ),
      (
        'Apakah pembayaran diproses di aplikasi?',
        'Total pesanan merupakan catatan harga makanan. Aplikasi ini tidak memproses pembayaran, transfer, atau pengembalian uang. Koordinasikan pembayaran langsung dengan penyedia saat pengambilan.'
      ),
      (
        'Bagaimana membatalkan pesanan?',
        'Buka Riwayat pesanan, pilih Ajukan pembatalan pada pesanan yang masih menunggu, lalu tulis alasannya. Pantau hasil pengajuan di riwayat. Stok dikembalikan setelah admin menyetujui pembatalan.'
      ),
      (
        'Mengapa donasi saya belum tampil?',
        'Donasi baru menunggu persetujuan admin. Donasi yang disetujui dapat tersedia selama stok masih ada dan belum kedaluwarsa. Donasi yang ditolak atau dibatalkan tidak ditampilkan sebagai makanan tersedia.'
      ),
      (
        'Bisakah donasi diubah?',
        'Nama, jumlah, kategori, lokasi, deskripsi, dan tanggal kedaluwarsa dapat diubah dari Riwayat donasi selama statusnya Menunggu. Foto lama tetap digunakan. Donasi yang sudah diproses tidak dapat diubah atau dibatalkan dari halaman ini.'
      ),
      (
        'Apakah alamat utama menjadi lokasi pengambilan?',
        'Tidak. Alamat tersimpan adalah catatan pribadi. Pesanan tetap diambil di lokasi penyedia pada detail pesanan. Mengubah alamat tidak mengubah pesanan yang sudah dibuat.'
      ),
      (
        'Apakah aplikasi dapat digunakan tanpa internet?',
        'Akun, pesanan, donasi, alamat, dan pengaturan disimpan di database lokal perangkat ini. Data tidak otomatis dikirim ke server, admin di perangkat lain, atau akun pada perangkat lain. Jangan menganggap status lokal sebagai konfirmasi dari penyedia di luar aplikasi.'
      ),
      (
        'Apa yang terjadi jika aplikasi dihapus?',
        'Data lokal dapat hilang saat aplikasi dihapus atau data aplikasi dibersihkan melalui pengaturan perangkat. Aplikasi ini belum menyediakan pencadangan atau pemulihan lintas perangkat.'
      ),
      (
        'Bagaimana melaporkan masalah?',
        'Belum ada layanan chat, email dukungan, atau pengiriman laporan di aplikasi. Catat langkah kejadian dan pesan kesalahan, lalu sampaikan langsung kepada pengelola yang menyediakan aplikasi ini. Halaman bantuan tidak mengirim pesan.'
      ),
      (
        'Bagaimana memastikan makanan layak dikonsumsi?',
        'Periksa tanggal kedaluwarsa, kondisi kemasan, serta kondisi makanan saat pengambilan. Tanyakan bahan dan alergen langsung kepada penyedia. Jangan konsumsi makanan yang kondisinya meragukan.'
      ),
    ];
    return Scaffold(
      backgroundColor: theme.canvas,
      appBar: AppBar(title: const Text('Bantuan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Panduan Re-Food',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
              'Jawaban tentang pesanan, donasi, dan penyimpanan data lokal.'),
          const SizedBox(height: 20),
          for (final question in questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  title: Text(question.$1),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(question.$2)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryBody<T> extends StatelessWidget {
  const _HistoryBody({
    required this.rows,
    required this.loading,
    required this.busy,
    required this.error,
    required this.status,
    required this.statuses,
    required this.matchesStatus,
    required this.onStatus,
    required this.onRefresh,
    required this.empty,
    required this.buildRecord,
  });

  final List<T> rows;
  final bool loading;
  final bool busy;
  final String? error;
  final String status;
  final List<String> statuses;
  final bool Function(T row, String status) matchesStatus;
  final ValueChanged<String> onStatus;
  final Future<void> Function() onRefresh;
  final String empty;
  final Widget Function(T row) buildRecord;

  @override
  Widget build(BuildContext context) {
    final filtered = rows
        .where((row) => status == 'all' || matchesStatus(row, status))
        .toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in ['all', ...statuses])
                ChoiceChip(
                  label: Text(value == 'all' ? 'Semua' : _statusLabel(value)),
                  selected: status == value,
                  onSelected: (selected) {
                    if (selected) onStatus(value);
                  },
                ),
            ],
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: _LoadBody(
            loading: loading,
            error: error,
            onRetry: onRefresh,
            child: RefreshIndicator(
              onRefresh: onRefresh,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                itemCount: filtered.isEmpty ? 1 : filtered.length,
                itemBuilder: (context, index) {
                  if (filtered.isEmpty) {
                    return _EmptyState(
                      icon: Icons.inbox_outlined,
                      text: rows.isEmpty
                          ? empty
                          : 'Tidak ada data dengan status ${_statusLabel(status).toLowerCase()}.',
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: buildRecord(filtered[index]),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard(
      {required this.row,
      required this.subtitle,
      required this.onDetails,
      required this.actions,
      this.statusDetails,
      this.explanation});
  final Map<String, dynamic> row;
  final String subtitle;
  final VoidCallback onDetails;
  final List<Widget> actions;
  final Widget? statusDetails;
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                  width: 72,
                  child: _FoodImage(value: row['food_image'], height: 72)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_text(row['food_name'], 'Makanan'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(subtitle),
                    const SizedBox(height: 4),
                    Text('#${row['id']} • ${_date(row['created_at'])}',
                        style: const TextStyle(color: theme.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatusBadge(status: row['status']?.toString() ?? ''),
          if (statusDetails != null) ...[
            const SizedBox(height: 8),
            statusDetails!,
          ],
          if (explanation != null) ...[
            const SizedBox(height: 8),
            Text(explanation!),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                  onPressed: onDetails, child: const Text('Lihat detail')),
              ...actions,
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final Color background;
    switch (status) {
      case 'completed':
      case 'approved':
        color = theme.darkGreen;
        background = theme.paleGreen;
      case 'pending':
      case 'cancellation_pending':
        color = const Color(0xFF784B00);
        background = const Color(0xFFFFF0CE);
      default:
        color = theme.ink;
        background = const Color(0xFFF0F1F2);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(12)),
      child: Text(_statusLabel(status),
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _FoodImage extends StatelessWidget {
  const _FoodImage({required this.value, required this.height});
  final Object? value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final source = value?.toString().trim() ?? '';
    final fallback = ColoredBox(
      color: theme.paleGreen,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: const Center(
            child: Icon(Icons.restaurant_outlined,
                color: theme.darkGreen, size: 32)),
      ),
    );
    Widget image = fallback;
    if (source.startsWith('assets/')) {
      image = Image.asset(source,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback);
    } else if (source.isNotEmpty) {
      try {
        final data = source.startsWith('base64:')
            ? source.substring('base64:'.length)
            : source.startsWith('data:')
                ? source.substring(source.indexOf(',') + 1)
                : source;
        image = Image.memory(base64Decode(data),
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback);
      } on FormatException {
        image = fallback;
      }
    }
    return Semantics(
      label: 'Foto makanan',
      image: true,
      child: ExcludeSemantics(
          child:
              ClipRRect(borderRadius: BorderRadius.circular(12), child: image)),
    );
  }
}

class _FormShell extends StatelessWidget {
  const _FormShell(
      {required this.title,
      required this.saving,
      required this.error,
      required this.onSave,
      required this.child});
  final String title;
  final bool saving;
  final String? error;
  final VoidCallback onSave;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        backgroundColor: theme.canvas,
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AbsorbPointer(absorbing: saving, child: child),
              if (error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                    liveRegion: true,
                    child: Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: saving ? null : onSave,
                icon: saving ? const _SmallProgress() : const Icon(Icons.check),
                label: Text(saving ? 'Menyimpan…' : 'Simpan perubahan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadBody extends StatelessWidget {
  const _LoadBody(
      {required this.loading,
      required this.error,
      required this.onRetry,
      required this.child});
  final bool loading;
  final String? error;
  final Future<void> Function() onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error == null) return child;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: theme.muted, size: 36),
            const SizedBox(height: 12),
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 48, color: theme.green),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: theme.muted, fontSize: 13)),
          const SizedBox(height: 3),
          SelectableText(value, style: const TextStyle(color: theme.ink)),
        ],
      ),
    );
  }
}

class _SmallProgress extends StatelessWidget {
  const _SmallProgress();

  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

Future<void> _showDetails(BuildContext context,
    {required String title,
    required Map<String, dynamic> row,
    required List<Widget> details}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FoodImage(value: row['food_image'], height: 160),
            const SizedBox(height: 16),
            Text(_text(row['food_name'], 'Makanan'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Align(
                alignment: Alignment.centerLeft,
                child: _StatusBadge(status: row['status']?.toString() ?? '')),
            const SizedBox(height: 16),
            ...details,
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'))
      ],
    ),
  );
}

Future<bool> _confirm(BuildContext context,
    {required String title,
    required String message,
    required String action}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          scrollable: true,
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Kembali')),
            FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(action)),
          ],
        ),
      ) ??
      false;
}

void _message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String _errorText(Object error) {
  if (error is StateError) return error.message;
  if (error is ArgumentError && error.message != null) {
    return error.message.toString();
  }
  return 'Data gagal diproses. Coba lagi. Jika tetap gagal, tutup dan buka kembali halaman ini.';
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Kolom ini wajib diisi.' : null;

String _text(Object? value, [String fallback = 'Belum diisi']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

String _statusLabel(String status) => switch (status) {
      'pending' => 'Menunggu',
      'completed' => 'Selesai',
      'approved' => 'Disetujui',
      'rejected' => 'Ditolak',
      'cancelled' => 'Dibatalkan',
      'cancellation_pending' => 'Menunggu persetujuan',
      'cancellation_rejected' => 'Pembatalan ditolak',
      _ => 'Status tidak dikenal',
    };

String _donationExplanation(String status) => switch (status) {
      'pending' =>
        'Menunggu persetujuan admin. Donasi masih dapat diubah atau dibatalkan.',
      'approved' =>
        'Disetujui admin. Ketersediaan makanan mengikuti sisa stok dan tanggal kedaluwarsa.',
      'rejected' => 'Ditolak admin. Makanan tidak tersedia untuk dipesan.',
      'cancelled' => 'Dibatalkan oleh pemilik donasi.',
      _ => 'Status donasi tidak dikenal. Muat ulang untuk memeriksa data.',
    };

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _date(Object? value, {bool time = false}) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return 'Tanggal tidak tersedia';
  final date = parsed.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des'
  ];
  final day = '${date.day} ${months[date.month - 1]} ${date.year}';
  return time
      ? '$day, ${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}'
      : day;
}

String _rupiah(Object? value) {
  final amount =
      value is num ? value : num.tryParse(value?.toString() ?? '') ?? 0;
  final parts = amount.toStringAsFixed(0).split('');
  final result = StringBuffer();
  for (var index = 0; index < parts.length; index++) {
    if (index > 0 && (parts.length - index) % 3 == 0) result.write('.');
    result.write(parts[index]);
  }
  return 'Rp${result.toString()}';
}
