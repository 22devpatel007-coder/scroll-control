import 'package:flutter/material.dart';
import '../../models/share_data.dart';
import 'share_card.dart';

class WeekCard extends StatelessWidget {
  final ShareCardData data;
  final List<String> dayInitials;

  const WeekCard({
    super.key,
    required this.data,
    this.dayInitials = const [],
  });

  static const double cardWidth = ShareCard.cardWidth;
  static const double cardHeight = ShareCard.cardHeight;

  @override
  Widget build(BuildContext context) {
    return ShareCard(
      period: SharePeriod.weekly,
      data: data,
      dayInitials: dayInitials,
    );
  }
}
