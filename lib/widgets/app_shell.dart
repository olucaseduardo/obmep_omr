import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

/// Responsive application shell matching both Desktop (persistent 256px sidebar)
/// and Mobile (top header + 4-item bottom navigation bar) Figma designs.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.currentRoute,
    required this.desktopBody,
    required this.mobileBody,
    required this.mobileTopBar,
    this.brandSubtitle = 'IFMA • Caxias 2026',
    this.showBrandRedDot = true,
  });

  final AppRoute currentRoute;
  final Widget desktopBody;
  final Widget mobileBody;
  final Widget mobileTopBar;
  final String brandSubtitle;
  final bool showBrandRedDot;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<AppController>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= AppTheme.desktopBreakpoint;
        if (isDesktop) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DesktopSidebar(
                  currentRoute: currentRoute,
                  brandSubtitle: brandSubtitle,
                  showBrandRedDot: showBrandRedDot,
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onRefresh: controller.refreshData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 28,
                      ),
                      child: desktopBody,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                mobileTopBar,
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onRefresh: controller.refreshData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      child: mobileBody,
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _MobileBottomNav(currentRoute: currentRoute),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.currentRoute,
    required this.brandSubtitle,
    required this.showBrandRedDot,
  });

  final AppRoute currentRoute;
  final String brandSubtitle;
  final bool showBrandRedDot;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final user = controller.currentUser;
    final pendingCount = controller.totalAmbiguousCount;

    final effectiveNav = currentRoute == AppRoute.studentResult
        ? AppRoute.ranking
        : currentRoute;

    return Container(
      width: AppTheme.sidebarWidth,
      decoration: const BoxDecoration(
        color: AppColors.sidebar,
        border: Border(right: BorderSide(color: AppColors.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Brand Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                OmmcBrandMark(
                  size: 36,
                  iconSize: 20,
                  showRedDot: showBrandRedDot,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OMMC Gabaritos',
                        style: AppTypography.display(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkPrimary,
                        ),
                      ),
                      Text(
                        brandSubtitle,
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Main Navigation Items
          _SidebarItem(
            label: 'Visão geral',
            activeIcon: AppIcons.navHomeActive,
            inactiveIcon: AppIcons.navHomeInactive,
            selected: effectiveNav == AppRoute.home,
            onTap: () => controller.navigateTo(AppRoute.home),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            label: 'Provas e gabaritos',
            activeIcon: AppIcons.navExamsActive,
            inactiveIcon: AppIcons.navExamsInactive,
            selected: effectiveNav == AppRoute.exams,
            onTap: () => controller.navigateTo(AppRoute.exams),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            label: 'Enviar fotos',
            activeIcon: AppIcons.navUploadActive,
            inactiveIcon: AppIcons.navUploadInactive,
            selected: effectiveNav == AppRoute.uploadStates,
            onTap: () => controller.navigateTo(AppRoute.uploadStates),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            label: 'Revisão',
            activeIcon: AppIcons.navReviewActive,
            inactiveIcon: AppIcons.navReviewInactive,
            selected: effectiveNav == AppRoute.review,
            badgeCount: pendingCount,
            onTap: () => controller.navigateTo(AppRoute.review),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            label: 'Ranking geral',
            activeIcon: AppIcons.navRankingActive,
            inactiveIcon: AppIcons.navRankingInactive,
            selected: effectiveNav == AppRoute.ranking,
            onTap: () => controller.navigateTo(AppRoute.ranking),
          ),

          const Spacer(),

          // Footer User Info & Logout
          Container(
            padding: const EdgeInsets.only(top: 17),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      OmmcAvatar(initials: user?.initials ?? 'OM', size: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Comissão OMMC',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkPrimary,
                                letterSpacing: 0.2,
                              ),
                            ),
                            Text(
                              user?.role ?? 'Comissão OMMC',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  child: InkWell(
                    onTap: () => controller.signOut(),
                    borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const FigmaIcon(AppIcons.logout, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Sair da conta',
                            style: AppTypography.body(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.inkSecondary,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount,
  });

  final String label;
  final String activeIcon;
  final String inactiveIcon;
  final bool selected;
  final VoidCallback onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              FigmaIcon(selected ? activeIcon : inactiveIcon, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.primary : AppColors.inkSecondary,
                  ),
                ),
              ),
              if (badgeCount != null && badgeCount! > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: AppTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({required this.currentRoute});

  final AppRoute currentRoute;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final hasPending = controller.totalAmbiguousCount > 0;

    final effectiveNav = currentRoute == AppRoute.studentResult
        ? AppRoute.ranking
        : currentRoute;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              _BottomNavItem(
                label: 'Início',
                activeIcon: AppIcons.navHomeMobileActive,
                inactiveIcon: AppIcons.navHomeMobileInactive,
                selected: effectiveNav == AppRoute.home,
                onTap: () => controller.navigateTo(AppRoute.home),
              ),
              _BottomNavItem(
                label: 'Enviar',
                activeIcon: AppIcons.navUploadMobileActive,
                inactiveIcon: AppIcons.navUploadMobileInactive,
                selected: effectiveNav == AppRoute.uploadStates,
                onTap: () => controller.navigateTo(AppRoute.uploadStates),
              ),
              _BottomNavItem(
                label: 'Revisão',
                activeIcon: AppIcons.navReviewActive,
                inactiveIcon: AppIcons.navReviewMobileInactive,
                selected: effectiveNav == AppRoute.review,
                showRedDot: hasPending,
                onTap: () => controller.navigateTo(AppRoute.review),
              ),
              _BottomNavItem(
                label: 'Ranking',
                activeIcon: AppIcons.navRankingMobileActive,
                inactiveIcon: AppIcons.navRankingMobileInactive,
                selected: effectiveNav == AppRoute.ranking,
                onTap: () => controller.navigateTo(AppRoute.ranking),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.selected,
    required this.onTap,
    this.showRedDot = false,
  });

  final String label;
  final String activeIcon;
  final String inactiveIcon;
  final bool selected;
  final VoidCallback onTap;
  final bool showRedDot;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                FigmaIcon(selected ? activeIcon : inactiveIcon, size: 20),
                if (showRedDot)
                  Positioned(
                    top: -3,
                    right: -12,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.errorBright,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTypography.body(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? AppColors.primary : AppColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable mobile top bar matching all 6 authenticated mobile Figma headers.
class MobileTopHeader extends StatelessWidget {
  const MobileTopHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.showLogo = false,
    this.onBack,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final bool showLogo;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final user = controller.currentUser;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.sidebar,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          if (showLogo) ...[
            const OmmcBrandMark(size: 32, iconSize: 18, showRedDot: true),
            const SizedBox(width: 10),
          ] else if (onBack != null) ...[
            InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(999),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: FigmaIcon(AppIcons.arrowBack, size: 20),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.body(
                    fontSize: 11,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          trailing ??
              OmmcAvatar(
                initials: user?.initials ?? 'OM',
                size: 32,
                onTap: () => _showAccountSheet(context, controller),
              ),
        ],
      ),
    );
  }

  void _showAccountSheet(BuildContext context, AppController controller) {
    final user = controller.currentUser;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                OmmcAvatar(initials: user?.initials ?? 'OM', size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Comissão OMMC',
                        style: AppTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${user?.email ?? ''} • ${user?.role ?? 'Comissão OMMC'}',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const FigmaIcon(AppIcons.navExamsInactive, size: 20),
              title: Text(
                'Provas e gabaritos oficiais',
                style: AppTypography.body(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(ctx);
                controller.navigateTo(AppRoute.exams);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const FigmaIcon(AppIcons.logout, size: 20),
              title: Text(
                'Sair da conta',
                style: AppTypography.body(
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                controller.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}
