import 'package:flutter/material.dart';

import '../../core/theme/bee2bix_theme.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key, required this.onGetStarted});

  final VoidCallback onGetStarted;

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _heroSlide;
  late final Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
    );
    _heroSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    ));
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
    ));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroMaxHeight = (screenHeight * 0.40).clamp(240.0, 360.0);

    return Scaffold(
      backgroundColor: BeeColors.white,
      body: Stack(
        children: [
          // Soft ambient hero mesh backdrop matching Bee2Bix Marketing-Web
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    BeeColors.white,
                    BeeColors.lightGrey.withValues(alpha: 0.65),
                    BeeColors.white,
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
            ),
          ),
          // Warm Honey Gold radial glow top-right
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    BeeColors.honey.withValues(alpha: 0.22),
                    BeeColors.honey.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Deep Navy soft radial accent bottom-left
          Positioned(
            bottom: -90,
            left: -80,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    BeeColors.navy.withValues(alpha: 0.10),
                    BeeColors.navy.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Brand Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/bee2bix-logo.png',
                        height: 38,
                        fit: BoxFit.contain,
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: BeeColors.navy,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: BeeColors.honey,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'SHOP PORTAL',
                              style: BeeTypography.heading(
                                size: 10.5,
                                weight: FontWeight.w800,
                                color: BeeColors.white,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable body for small screens, spacious on tall screens
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Creative Framed Hero Showcase
                        FadeTransition(
                          opacity: _fadeIn,
                          child: SlideTransition(
                            position: _heroSlide,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: BeeColors.white,
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: BeeColors.border,
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: BeeColors.navy.withValues(alpha: 0.12),
                                        blurRadius: 34,
                                        offset: const Offset(0, 18),
                                      ),
                                      BoxShadow(
                                        color: BeeColors.honey.withValues(alpha: 0.14),
                                        blurRadius: 20,
                                        offset: const Offset(0, -4),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: heroMaxHeight,
                                      ),
                                      child: Image.asset(
                                        'assets/images/landing-hero.png',
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                                // Subtle bottom-right live status chip
                                Positioned(
                                  right: 12,
                                  bottom: -12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: BeeColors.navy,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: BeeColors.honey,
                                        width: 1.4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: BeeColors.navy.withValues(alpha: 0.22),
                                          blurRadius: 12,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.bolt_rounded,
                                          size: 14,
                                          color: BeeColors.honey,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Live B2B Wholesale & POS',
                                          style: BeeTypography.body(
                                            size: 11,
                                            weight: FontWeight.w600,
                                            color: BeeColors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Headline + Description + Feature Highlights
                        FadeTransition(
                          opacity: _fadeIn,
                          child: SlideTransition(
                            position: _contentSlide,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: BeeColors.honeySoft,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: BeeColors.honey.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Text(
                                    'SMART RETAIL SHOP COMPANION',
                                    style: BeeTypography.heading(
                                      size: 10.5,
                                      weight: FontWeight.w800,
                                      color: BeeColors.honeyDark,
                                      letterSpacing: 0.9,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                RichText(
                                  text: TextSpan(
                                    style: BeeTypography.heading(
                                      size: 30,
                                      weight: FontWeight.w800,
                                      color: BeeColors.navy,
                                      height: 1.12,
                                    ),
                                    children: [
                                      const TextSpan(text: 'Order Wholesale.\n'),
                                      TextSpan(
                                        text: 'Run Your Shop ',
                                        style: BeeTypography.heading(
                                          size: 30,
                                          weight: FontWeight.w800,
                                          color: BeeColors.navy,
                                          height: 1.12,
                                        ),
                                      ),
                                      TextSpan(
                                        text: 'Smarter.',
                                        style: BeeTypography.heading(
                                          size: 30,
                                          weight: FontWeight.w800,
                                          color: BeeColors.honeyDark,
                                          height: 1.12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Browse live distributor catalogs, place 1-click re-orders, auto-sync FIFO shelf stock, bill counter customers with POS, and track credit & bank slips right from your phone.',
                                  style: BeeTypography.body(
                                    size: 13.5,
                                    color: BeeColors.textSecondary,
                                    height: 1.55,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: const [
                                    _FeaturePill(
                                      icon: Icons.storefront_rounded,
                                      label: 'Wholesale Catalog',
                                    ),
                                    _FeaturePill(
                                      icon: Icons.inventory_2_rounded,
                                      label: 'Auto FIFO Stock',
                                    ),
                                    _FeaturePill(
                                      icon: Icons.point_of_sale_rounded,
                                      label: 'Counter POS',
                                    ),
                                    _FeaturePill(
                                      icon: Icons.verified_user_rounded,
                                      label: 'OTP & Credit',
                                    ),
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

                // Sticky Bottom Get Started CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: ElevatedButton(
                          onPressed: widget.onGetStarted,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: BeeColors.navy,
                            foregroundColor: BeeColors.white,
                            elevation: 6,
                            shadowColor: BeeColors.navy.withValues(alpha: 0.35),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const SizedBox(width: 34),
                              Text(
                                'Get Started',
                                style: BeeTypography.heading(
                                  size: 17.5,
                                  weight: FontWeight.w800,
                                  color: BeeColors.white,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(
                                  color: BeeColors.honey,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: BeeColors.navyDark,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Powered by Bee2Bix B2B Wholesale Platform',
                        style: BeeTypography.body(
                          size: 11.5,
                          color: BeeColors.textMuted,
                        ),
                      ),
                    ],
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

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: BeeColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BeeColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: BeeColors.navy),
          const SizedBox(width: 6),
          Text(
            label,
            style: BeeTypography.body(
              size: 12,
              weight: FontWeight.w600,
              color: BeeColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}
