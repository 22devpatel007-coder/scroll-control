import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../core/channels/share_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../models/share_data.dart';
import 'share_card.dart';

class ShareScreen extends StatefulWidget {
  final SharePeriod initialPeriod;

  const ShareScreen({
    super.key,
    this.initialPeriod = SharePeriod.weekly,
  });

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _revealDuration = Duration(milliseconds: 1600);
  static const List<String> _weekdayInitials = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  final GlobalKey _cardKey = GlobalKey();

  late final AnimationController _revealController;
  late SharePeriod _period;
  ShareCardData? _data;
  bool _loading = true;
  Object? _loadError;
  bool _sharing = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: _revealDuration,
    )..addStatusListener((_) {
        if (mounted) setState(() {});
      });
    _period = widget.initialPeriod;
    _load(_period);
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  void _startRevealAnimation() {
    if (!mounted) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _revealController.value = 1.0;
    } else {
      _revealController.forward(from: 0.0);
    }
  }

  Future<void> _load(SharePeriod period) async {
    final requestId = ++_requestId;
    setState(() {
      _period = period;
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await ShareChannel.instance.getShareCard(period: period);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _data = data;
        _loading = false;
        _loadError = null;
      });
      if (data.hasRecords) {
        _startRevealAnimation();
      } else {
        _revealController.value = 0.0;
      }
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _loadError = e;
      });
    }
  }

  void _selectPeriod(SharePeriod period) {
    if (period == _period && !_loading && _loadError == null) return;
    if (period == _period && _loading) return;
    _load(period);
  }

  Future<void> _share() async {
    if (_sharing) return;
    final data = _data;
    if (data == null || !data.hasRecords) return;

    setState(() => _sharing = true);
    ui.Image? image;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final renderObject = _cardKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw ShareChannelException('SHARE_FAILED', 'Card is not ready yet.');
      }
      image = await renderObject.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw ShareChannelException('SHARE_FAILED', 'Could not encode image.');
      }
      await ShareChannel.instance.shareImage(byteData.buffer.asUint8List());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(ShareChannel.mapError(e)),
          ),
        );
    } finally {
      image?.dispose();
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  /// 7 completed-day initials ending yesterday (`today - 7` .. `today - 1`).
  static List<String> _buildDayInitials(DateTime today) {
    return List<String>.generate(7, (i) {
      final date = today.subtract(Duration(days: 7 - i));
      return _weekdayInitials[date.weekday - 1];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.screenPaddingH,
            AppTheme.screenPaddingTop,
            AppTheme.screenPaddingH,
            AppTheme.space24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: AppTheme.space12),
              _buildPeriodSelector(),
              const SizedBox(height: AppTheme.space16),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: 'Back',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.arrow_back,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(width: AppTheme.space4),
          Expanded(
            child: Semantics(
              header: true,
              child: Text('Share progress', style: AppTheme.title),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector() {
    return Container(
      padding: const EdgeInsets.all(AppTheme.space4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusBanner),
        border: Border.all(
          color: AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Row(
        children: SharePeriod.values.map((period) {
          final selected = period == _period;
          return Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              child: Material(
                color: selected ? AppTheme.textPrimary : AppTheme.transparent,
                borderRadius: BorderRadius.circular(AppTheme.radiusBanner - 3),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _selectPeriod(period),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppTheme.touchTargetMin,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space8,
                        vertical: AppTheme.space8,
                      ),
                      child: Center(
                        child: Text(
                          period.label,
                          textAlign: TextAlign.center,
                          style: AppTheme.pill.copyWith(
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected
                                ? AppTheme.textOnLight
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppTheme.textSecondary,
        ),
      );
    }

    if (_loadError != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ShareChannel.mapError(_loadError),
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: AppTheme.space12),
              OutlinedButton(
                onPressed: () => _load(_period),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _data;
    if (data == null || !data.hasRecords) {
      return Align(
        alignment: Alignment.topCenter,
        child: AppCard(
          child: Text(
            'No data for this period yet',
            style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    final dayInitials = _buildDayInitials(DateTime.now());
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isRevealComplete =
        disableAnimations || _revealController.isCompleted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedBuilder(
                    animation: _revealController,
                    builder: (context, _) {
                      final progress = disableAnimations
                          ? 1.0
                          : _revealController.value;
                      return RepaintBoundary(
                        key: _cardKey,
                        child: ShareCard(
                          period: _period,
                          data: data,
                          dayInitials: dayInitials,
                          revealProgress: progress,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTheme.space20),
        SizedBox(
          height: AppTheme.buttonHeight,
          child: ElevatedButton(
            onPressed: (_sharing || !isRevealComplete) ? null : _share,
            child: Text(_sharing ? 'Sharing...' : 'Share'),
          ),
        ),
      ],
    );
  }
}
