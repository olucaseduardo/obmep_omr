import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Exact SVG icon assets downloaded from the 14 Figma design frames.
/// Every asset is stored locally in `assets/icons/` with zero remote Figma URLs.
class AppIcons {
  AppIcons._();

  // Brand logo mark
  static const String brandLogo20 = 'assets/icons/icon_04_10b325fadc11.svg';
  static const String brandLogo22 = 'assets/icons/icon_17_7eb4e4a48fb9.svg';
  static const String brandLogo18 = 'assets/icons/icon_19_aac007b70160.svg';

  // Login screen icons
  static const String eyeVisibility = 'assets/icons/icon_01_05fc6aaf2e94.svg';
  static const String checkboxTick = 'assets/icons/icon_02_09cba25a0f91.svg';
  static const String lgpdShieldRed = 'assets/icons/icon_03_c242e2460c55.svg';
  static const String lgpdShieldGreen = 'assets/icons/icon_18_a909c89ba231.svg';

  // Sidebar / Bottom navigation icons (active green & inactive neutral)
  static const String navHomeActive = 'assets/icons/icon_05_a4da15a2c31e.svg';
  static const String navHomeInactive = 'assets/icons/icon_29_9a2b4b85dfa2.svg';
  static const String navHomeMobileActive = 'assets/icons/icon_24_424af7a9807c.svg';
  static const String navHomeMobileInactive = 'assets/icons/icon_41_743fc69bd9e1.svg';

  static const String navExamsActive = 'assets/icons/icon_30_dda2becad248.svg';
  static const String navExamsInactive = 'assets/icons/icon_06_0d6ac63946d8.svg';

  static const String navUploadActive = 'assets/icons/icon_73_edb80ae254d9.svg';
  static const String navUploadInactive = 'assets/icons/icon_07_4222dc48b100.svg';
  static const String navUploadMobileActive = 'assets/icons/icon_83_3f62b0639f39.svg';
  static const String navUploadMobileInactive = 'assets/icons/icon_25_2a9759bfa320.svg';

  static const String navReviewActive = 'assets/icons/icon_48_758de90b5eca.svg';
  static const String navReviewInactive = 'assets/icons/icon_08_48784988272b.svg';
  static const String navReviewMobileInactive = 'assets/icons/icon_26_ca473913217c.svg';

  static const String navRankingActive = 'assets/icons/icon_60_9f7937dd8a19.svg';
  static const String navRankingInactive = 'assets/icons/icon_09_032205dc8a3f.svg';
  static const String navRankingMobileActive = 'assets/icons/icon_67_ce5ca38a5e70.svg';
  static const String navRankingMobileInactive = 'assets/icons/icon_27_f66e59335572.svg';

  // Common action & status icons
  static const String logout = 'assets/icons/icon_10_9bbbc3140681.svg';
  static const String plus = 'assets/icons/icon_11_d775ac8566f8.svg';
  static const String uploadDocWhite = 'assets/icons/icon_12_da6749cab246.svg';
  static const String checkCircleGreen = 'assets/icons/icon_13_16fca8736ccb.svg';
  static const String warningTriangleAmber = 'assets/icons/icon_14_74551088f319.svg';
  static const String warningTriangleSmall = 'assets/icons/icon_51_eadbf272126d.svg';
  static const String qrCodeRed = 'assets/icons/icon_15_0aae018339fc.svg';
  static const String qrCodeGreen = 'assets/icons/icon_23_3aee2c7b5f7e.svg';
  static const String qrCodeCard = 'assets/icons/icon_37_34a9fb5beaaa.svg';
  static const String search = 'assets/icons/icon_16_3a4ac42aed37.svg';
  static const String checkWhite = 'assets/icons/icon_35_82b418ea3c29.svg';
  static const String chevronDown = 'assets/icons/icon_36_72b5d5cf2099.svg';
  static const String arrowBack = 'assets/icons/icon_38_dde63930e2e7.svg';
  static const String arrowBackGreen = 'assets/icons/icon_70_3e304d1e5ea6.svg';
  static const String trophyGreen = 'assets/icons/icon_61_d57cb81eb74f.svg';

  // System state icons
  static const String emptyInbox = 'assets/icons/icon_75_ffb41e491ac3.svg';
  static const String errorCircle = 'assets/icons/icon_76_047c3505d9c6.svg';
  static const String successCircle = 'assets/icons/icon_77_1002862722c5.svg';
}

/// Renders a downloaded Figma SVG asset preserving its native aspect ratio.
class FigmaIcon extends StatelessWidget {
  const FigmaIcon(
    this.assetPath, {
    super.key,
    required this.size,
    this.color,
  });

  final String assetPath;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      colorFilter: color != null
          ? ColorFilter.mode(color!, BlendMode.srcIn)
          : null,
    );
  }
}
