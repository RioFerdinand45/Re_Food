import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../theme/app_theme.dart';

class FoodReviews extends StatefulWidget {
  const FoodReviews({super.key, required this.foodId});

  final int foodId;

  @override
  State<FoodReviews> createState() => _FoodReviewsState();
}

class _FoodReviewsState extends State<FoodReviews> {
  late Future<List<Map<String, dynamic>>> _reviews;

  Future<List<Map<String, dynamic>>> _load() =>
      DatabaseHelper.instance.getFoodReviews(widget.foodId);

  @override
  void initState() {
    super.initState();
    _reviews = _load();
  }

  @override
  void didUpdateWidget(covariant FoodReviews oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foodId != widget.foodId) _reviews = _load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _reviews,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ulasan gagal dimuat.'),
              TextButton(
                onPressed: () {
                  setState(() {
                    _reviews = _load();
                  });
                },
                child: const Text('Coba lagi'),
              ),
            ],
          );
        }
        final reviews = snapshot.data!;
        if (reviews.isEmpty) {
          return const Text('Belum ada ulasan.',
              style: TextStyle(color: muted));
        }
        final average = reviews.fold<int>(
                0, (sum, review) => sum + (review['rating'] as int)) /
            reviews.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.star, size: 20, color: darkGreen),
                Text(
                  '${average.toStringAsFixed(1).replaceAll('.', ',')}/5 · '
                  '${reviews.length} ulasan',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final review in reviews) _ReviewCard(review: review),
          ],
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Map<String, dynamic> review;

  @override
  Widget build(BuildContext context) {
    final reviewer = review['reviewer_name'] as String;
    final rating = review['rating'] as int;
    final comment = review['comment'] as String;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reviewer, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Semantics(
              label: '$rating dari 5 bintang',
              excludeSemantics: true,
              child: Row(children: [
                for (var star = 1; star <= 5; star++)
                  Icon(star <= rating ? Icons.star : Icons.star_border,
                      size: 18, color: darkGreen),
              ]),
            ),
            if (comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(comment),
            ],
          ],
        ),
      ),
    );
  }
}
