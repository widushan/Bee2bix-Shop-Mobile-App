import 'package:flutter/material.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../widgets/bee2bix_widgets.dart';

class MoreHubTab extends StatelessWidget {
  const MoreHubTab({
    super.key,
    required this.authController,
    required this.onOpenOrders,
    required this.onOpenPayments,
    required this.onOpenPaymentsSummary,
    required this.onOpenReturns,
    required this.onOpenAccounts,
    required this.onOpenProfile,
  });

  final AuthController authController;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenPayments;
  final VoidCallback onOpenPaymentsSummary;
  final VoidCallback onOpenReturns;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final user = authController.user;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Shop Identity Banner Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [BeeColors.navyDark, BeeColors.navy, BeeColors.navyLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: BeeColors.honey.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              BeeNetworkAvatar(
                imageUrl: user?.shopLogoUrl,
                fallbackText: user?.displayShopName ?? 'SH',
                size: 54,
                radius: 14,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayShopName ?? 'Shop Portal',
                      style: BeeTypography.heading(size: 17, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? '',
                      style: BeeTypography.body(size: 12, color: BeeColors.lightGrey),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: BeeColors.honey,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'SHOP OWNER',
                        style: BeeTypography.heading(
                          size: 10,
                          color: BeeColors.navyDark,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenProfile,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.edit_rounded, size: 18),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        Text(
          'ORDERS & CREDIT',
          style: BeeTypography.heading(
            size: 11.5,
            color: BeeColors.textMuted,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        BeeCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _HubRow(
                icon: Icons.local_shipping_rounded,
                iconBg: BeeColors.skySoft,
                iconColor: BeeColors.sky,
                title: 'My Wholesale Orders',
                subtitle: 'Track deliveries, OTP codes, mark received & re-order',
                onTap: onOpenOrders,
              ),
              const Divider(height: 1, indent: 60),
              _HubRow(
                icon: Icons.receipt_long_rounded,
                iconBg: BeeColors.emeraldSoft,
                iconColor: BeeColors.emerald,
                title: 'Payments & Bank Slips',
                subtitle: 'Upload deposit slips & monitor credit balances',
                onTap: onOpenPayments,
              ),
              const Divider(height: 1, indent: 60),
              _HubRow(
                icon: Icons.analytics_rounded,
                iconBg: BeeColors.honeySoft,
                iconColor: BeeColors.honeyDark,
                title: 'Order Payments Summary',
                subtitle: 'All / distributor-wise & time-period settlement analysis',
                onTap: onOpenPaymentsSummary,
              ),
              const Divider(height: 1, indent: 60),
              _HubRow(
                icon: Icons.assignment_return_rounded,
                iconBg: BeeColors.roseSoft,
                iconColor: BeeColors.rose,
                title: 'Returns & Claims',
                subtitle: 'Submit damaged or expired wholesale stock returns',
                onTap: onOpenReturns,
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        Text(
          'FINANCE & ACCOUNT',
          style: BeeTypography.heading(
            size: 11.5,
            color: BeeColors.textMuted,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        BeeCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _HubRow(
                icon: Icons.account_balance_wallet_rounded,
                iconBg: BeeColors.emeraldSoft,
                iconColor: BeeColors.emerald,
                title: 'Shop Accounts, P&L & Credits',
                subtitle: 'Daily profit & loss, expenses & customer credit dues',
                onTap: onOpenAccounts,
              ),
              const Divider(height: 1, indent: 60),
              _HubRow(
                icon: Icons.person_outline_rounded,
                iconBg: BeeColors.lightGrey,
                iconColor: BeeColors.navy,
                title: 'My Profile & Password',
                subtitle: 'Update shop logo, contact info, address & password',
                onTap: onOpenProfile,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton.icon(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign Out?'),
                  content: const Text('Are you sure you want to sign out of your Bee2Bix Shop Portal?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: BeeColors.rose),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Sign Out'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await authController.logout();
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: BeeColors.rose,
              side: BorderSide(color: BeeColors.rose.withValues(alpha: 0.35)),
              backgroundColor: BeeColors.roseSoft.withValues(alpha: 0.5),
            ),
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: const Text('Sign Out'),
          ),
        ),
      ],
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title, style: BeeTypography.heading(size: 14.5)),
      subtitle: Text(
        subtitle,
        style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: BeeColors.textMuted),
      onTap: onTap,
    );
  }
}
