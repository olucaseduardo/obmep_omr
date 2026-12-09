import 'package:flutter/material.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';

class OmmcCard extends StatelessWidget {
  const OmmcCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.borderWidth = 1.0,
    this.radius = AppTheme.cardRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      padding: padding,
      child: child,
    );
  }
}

class OmmcBrandMark extends StatelessWidget {
  const OmmcBrandMark({
    super.key,
    this.size = 36,
    this.iconSize = 20,
    this.showRedDot = false,
    this.elevated = false,
    this.borderRadius,
  });

  final double size;
  final double iconSize;
  final bool showRedDot;
  final bool elevated;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (size * 0.24).clamp(6.0, 20.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: elevated ? AppTheme.logoShadow : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          AppTheme.brandLogoAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.primary,
            alignment: Alignment.center,
            child: FigmaIcon(AppIcons.brandLogo20, size: iconSize),
          ),
        ),
      ),
    );
  }
}

class OmmcAvatar extends StatelessWidget {
  const OmmcAvatar({
    super.key,
    required this.initials,
    this.size = 32,
    this.onTap,
  });

  final String initials;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.avatarBg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: AppTypography.body(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.avatarText,
          letterSpacing: 0.2,
        ),
      ),
    );
    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: child,
    );
  }
}

class OmmcPrimaryButton extends StatelessWidget {
  const OmmcPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.iconAsset,
    this.iconSize = 18,
    this.backgroundColor = AppColors.primary,
    this.expanded = false,
    this.loading = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    this.fontSize = 14,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? iconAsset;
  final double iconSize;
  final Color backgroundColor;
  final bool expanded;
  final bool loading;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: onPressed == null ? AppColors.border : backgroundColor,
      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
      child: InkWell(
        onTap: loading ? null : onPressed,
        borderRadius: BorderRadius.circular(AppTheme.pillRadius),
        child: Padding(
          padding: padding,
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
              ] else if (iconAsset != null) ...[
                FigmaIcon(iconAsset!, size: iconSize),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class OmmcOutlineButton extends StatelessWidget {
  const OmmcOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.iconAsset,
    this.iconSize = 18,
    this.expanded = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
    this.fontSize = 14,
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.textColor = AppColors.inkPrimary,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? iconAsset;
  final double iconSize;
  final bool expanded;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor,
      shape: StadiumBorder(side: BorderSide(color: borderColor, width: 1)),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: padding,
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (iconAsset != null) ...[
                FigmaIcon(iconAsset!, size: iconSize),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class OmmcFilterPill extends StatelessWidget {
  const OmmcFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: padding,
          child: Text(
            label,
            style: AppTypography.body(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.inkPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

enum BadgeTone { success, warning, error, neutral, primarySoft }

class OmmcStatusBadge extends StatelessWidget {
  const OmmcStatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.showDot = false,
    this.leadingIconAsset,
    this.monospace = false,
  });

  final String label;
  final BadgeTone tone;
  final bool showDot;
  final String? leadingIconAsset;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      BadgeTone.success => (AppColors.successSoft, AppColors.success),
      BadgeTone.warning => (AppColors.warningSoft, AppColors.warning),
      BadgeTone.error => (AppColors.errorSoft, AppColors.error),
      BadgeTone.neutral => (AppColors.surfaceVariant, AppColors.inkSecondary),
      BadgeTone.primarySoft => (AppColors.primarySoft, AppColors.primary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          if (leadingIconAsset != null) ...[
            FigmaIcon(leadingIconAsset!, size: 14),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: monospace
                  ? AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    )
                  : AppTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: fg,
                      letterSpacing: 0.2,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class OmmcProgressBar extends StatelessWidget {
  const OmmcProgressBar({
    super.key,
    required this.value,
    this.height = 7,
  });

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: AppColors.divider,
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
      ),
    );
  }
}

class OmmcSearchField extends StatelessWidget {
  const OmmcSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.width,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final field = SizedBox(
      width: width,
      height: 40,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: AppTypography.body(fontSize: 13, color: AppColors.inkPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: AppTypography.body(fontSize: 13, color: AppColors.inkMuted),
          prefixIcon: Padding(
            padding: const EdgeInsets.all(11),
            child: const FigmaIcon(AppIcons.search, size: 16),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
    );
    return field;
  }
}
