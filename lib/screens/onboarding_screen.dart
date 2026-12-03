import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/nudgilo_tokens.dart';
import '../widgets/animated_wave_mascot.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < 2) {
      _controller.nextPage(
        duration: NMotion.normal,
        curve: NMotion.curve,
      );
    } else {
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NColors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: Logo + Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 14, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/brand/logo_mark_indigo.png',
                      width: 34,
                      height: 34,
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onComplete,
                    child: Text(
                      'Skip',
                      style: NText.label.copyWith(
                        color: NColors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Slides
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _SlidePage(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFEFEBFF), Color(0xFFFBE8F4)],
                    ),
                    blobs: const [
                      _ArtBlob(
                        size: 200,
                        color: Color(0xFFC9BCFF),
                        left: -40,
                        top: -40,
                      ),
                      _ArtBlob(
                        size: 160,
                        color: Color(0xFFFFC2E1),
                        right: -30,
                        bottom: 30,
                      ),
                    ],
                    title: 'Just say it.\nWe’ll remember.',
                    body:
                        'Tap the mic and speak the way you talk — Hindi, English or Hinglish. Nudgilo turns it into a reminder in seconds.',
                    art: _Slide1Art(),
                  ),
                  _SlidePage(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF3D9), Color(0xFFFFE6DD)],
                    ),
                    blobs: const [
                      _ArtBlob(
                        size: 220,
                        color: Color(0xFFFFD27A),
                        right: -60,
                        top: -50,
                      ),
                    ],
                    title: 'A heads-up,\nright on time.',
                    body:
                        'Get a spoken nudge before things start. I’m getting ready, snooze, or done — one tap or just say it.',
                    art: _Slide2Art(),
                  ),
                  _SlidePage(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFDCF5F2), Color(0xFFE5F0FF)],
                    ),
                    blobs: const [
                      _ArtBlob(
                        size: 200,
                        color: Color(0xFF9DE7DF),
                        left: -50,
                        bottom: -40,
                      ),
                    ],
                    title: 'Leave on time.\nLeave nothing behind.',
                    body:
                        'Bus arriving at 5 AM? Hotel checkout at 11? Get a checklist nudge for your charger, wallet and key card before you go.',
                    art: _Slide3Art(),
                  ),
                ],
              ),
            ),

            // Bottom pager dots + Next / Get started button (.ob-foot)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Row(
                children: [
                  Row(
                    children: List.generate(3, (k) {
                      final active = k == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: NMotion.curve,
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 26 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: active ? NColors.brand : const Color(0xFFDCD7EA),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: NColors.brand,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: NColors.brand.withValues(alpha: 0.45),
                          blurRadius: 24,
                          spreadRadius: -8,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: _next,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _index < 2 ? 'Next' : 'Get started',
                                style: NText.button.copyWith(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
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
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({
    required this.gradient,
    required this.blobs,
    required this.title,
    required this.body,
    required this.art,
  });

  final Gradient gradient;
  final List<Widget> blobs;
  final String title;
  final String body;
  final Widget art;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 380,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Stack(
              children: [
                ...blobs,
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(child: art),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: NText.display.copyWith(
                    fontSize: 29,
                    height: 1.15,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  body,
                  style: NText.body.copyWith(
                    fontSize: 14.5,
                    color: NColors.ink2,
                    height: 1.6,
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

class _ArtBlob extends StatelessWidget {
  const _ArtBlob({
    required this.size,
    required this.color,
    this.left,
    this.top,
    this.right,
    this.bottom,
  });

  final double size;
  final Color color;
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.6),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _Slide1Art extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: NColors.brand,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
              boxShadow: [
                BoxShadow(
                  color: NColors.brandDeep.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Text(
              '“Kal 10 baje Rahul ke saath meeting hai, remind kar dena.”',
              style: NText.caption.copyWith(
                fontSize: 13,
                color: Colors.white,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const AnimatedWaveMascot(size: 108),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: NColors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(18),
              ),
              boxShadow: [
                BoxShadow(
                  color: NColors.brandDeep.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: RichText(
              text: TextSpan(
                style: NText.caption.copyWith(color: NColors.ink),
                children: const [
                  TextSpan(
                    text: 'Done. ',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(text: 'I’ll remind you at '),
                  TextSpan(
                    text: '9:50 AM',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: NColors.brand,
                    ),
                  ),
                  TextSpan(text: ' tomorrow.'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Slide2Art extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          'assets/illustrations/ill_meeting_bg.svg',
          width: 140,
          height: 125,
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: NColors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 18,
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: NColors.meetingBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.videocam_rounded,
                      color: NColors.meeting,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Meeting in 10 min', style: NText.h3),
                        Text('Rahul · 10:00 AM', style: NText.caption),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: NColors.brand,
                        borderRadius: BorderRadius.circular(NRadius.chip),
                      ),
                      child: Center(
                        child: Text(
                          'I’m getting ready',
                          style: NText.caption.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: NColors.canvas,
                      borderRadius: BorderRadius.circular(NRadius.chip),
                    ),
                    child: Text(
                      '5 min',
                      style: NText.caption.copyWith(
                        color: NColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Slide3Art extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final items = [
      ('🔌', 'Charger', true),
      ('👛', 'Wallet', true),
      ('💳', 'Key card', true),
      ('🎧', 'Headphones', false),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 36, left: 10, right: 10),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: NColors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: NColors.brandDeep.withValues(alpha: 0.16),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: NColors.hotelBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.hotel_rounded,
                            size: 12,
                            color: NColors.hotel,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'CHECKOUT 11:00',
                            style: NText.eyebrow.copyWith(
                              color: NColors.hotel,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '3/4',
                      style: NText.label.copyWith(
                        fontSize: 12,
                        color: NColors.labs,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < items.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Text(items[i].$1, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            items[i].$2,
                            style: NText.label.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: items[i].$3 ? NColors.muted : NColors.ink,
                              decoration: items[i].$3
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        Icon(
                          items[i].$3
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          size: 22,
                          color: items[i].$3 ? NColors.labs : NColors.line,
                        ),
                      ],
                    ),
                  ),
                  if (i < items.length - 1)
                    const Divider(height: 1, color: NColors.line),
                ],
              ],
            ),
          ),
          Positioned(
            right: -18,
            top: -66,
            child: SvgPicture.asset(
              'assets/illustrations/ill_suitcase.svg',
              width: 92,
              height: 92,
            ),
          ),
        ],
      ),
    );
  }
}
