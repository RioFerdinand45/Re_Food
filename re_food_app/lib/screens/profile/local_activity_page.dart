import 'package:flutter/material.dart';
import 'profile_pages.dart';

class LocalActivityPage extends StatelessWidget {
  final int userId;
  const LocalActivityPage({super.key, required this.userId});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Column(children: [
          const SafeArea(
              bottom: false,
              child: TabBar(tabs: [
                Tab(text: 'Pesanan'),
                Tab(text: 'Donasi'),
              ])),
          Expanded(
              child: TabBarView(children: [
            OrderHistoryPage(userId: userId),
            DonationHistoryPage(userId: userId),
          ])),
        ]),
      );
}
