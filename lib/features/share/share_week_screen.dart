import 'package:flutter/material.dart';
import '../../models/share_data.dart';
import 'share_screen.dart';

class ShareWeekScreen extends StatelessWidget {
  const ShareWeekScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ShareScreen(initialPeriod: SharePeriod.weekly);
  }
}
