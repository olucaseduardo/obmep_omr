import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

/// Modernized OMMC Gabaritos Login Screen (Desktop Split-Screen Hero & Mobile
/// Curved Brand Header), backed by Firebase Authentication (email/password).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _initializedDefaults = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedDefaults) {
      final isDesktop =
          MediaQuery.sizeOf(context).width >= AppTheme.desktopBreakpoint;
      final controller = context.read<AppController>();
      _emailController.text = controller.lastEmail.isNotEmpty
          ? controller.lastEmail
          : (isDesktop
              ? 'camila.araujo@caxias.ma.gov.br'
              : 'camila.araujo@ifma.edu.br');
      _initializedDefaults = true;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    final controller = context.read<AppController>();
    await controller.signIn(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  Future<void> _showForgotPasswordDialog() async {
    final resetEmailCtrl = TextEditingController(text: _emailController.text);
    final controller = context.read<AppController>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: Text(
          'Recuperar senha',
          style: AppTypography.display(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enviaremos um link do Firebase Authentication para redefinir sua senha.',
              style: AppTypography.body(fontSize: 13, color: AppColors.inkSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: resetEmailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail institucional',
                prefixIcon: Icon(Icons.mail_outline_rounded, size: 18),
              ),
            ),
          ],
        ),
        actions: [
          OmmcOutlineButton(
            label: 'Cancelar',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            onPressed: () => Navigator.pop(ctx),
          ),
          OmmcPrimaryButton(
            label: 'Enviar link',
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            onPressed: () async {
              final err = await controller.sendPasswordReset(resetEmailCtrl.text);
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: err == null ? AppColors.primary : AppColors.error,
                  content: Text(
                    err ??
                        'Link de redefinição enviado para ${resetEmailCtrl.text.trim()}.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
    resetEmailCtrl.dispose();
  }

  Future<void> _showCreateAccountDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final controller = context.read<AppController>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer<AppController>(
        builder: (ctx, ctrl, _) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.borderSubtle),
          ),
          title: Text(
            'Cadastrar conta institucional',
            style: AppTypography.display(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ctrl.authError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(AppTheme.inputRadius),
                      border: Border.all(color: AppColors.error),
                    ),
                    child: Text(
                      ctrl.authError!,
                      style: AppTypography.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.errorDark,
                      ),
                    ),
                  ),
                ],
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome completo',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail institucional',
                    prefixIcon: Icon(Icons.mail_outline_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Senha (mín. 6 caracteres)',
                    prefixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            OmmcOutlineButton(
              label: 'Cancelar',
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              onPressed: () => Navigator.pop(ctx),
            ),
            OmmcPrimaryButton(
              label: 'Criar conta',
              loading: ctrl.isLoadingAuth,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              onPressed: () async {
                final ok = await controller.registerAccount(
                  name: nameCtrl.text,
                  email: emailCtrl.text,
                  password: passCtrl.text,
                );
                if (!ctx.mounted) return;
                if (ok) {
                  Navigator.pop(ctx);
                }
              },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= AppTheme.desktopBreakpoint;
          if (isDesktop) {
            return _buildDesktopSplitLayout(controller);
          }
          return _buildMobileHeroLayout(controller, constraints.maxHeight);
        },
      ),
    );
  }

  Widget _buildDesktopSplitLayout(AppController controller) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left Brand Showcase Panel
        Expanded(
          flex: 5,
          child: Container(
            decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const CustomPaint(painter: _BrandGridBackdropPainter()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 44, 48, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Brand Lockup
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const OmmcBrandMark(
                              size: 46,
                              borderRadius: 12,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'OMMC Gabaritos',
                                style: AppTypography.display(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'IFMA • Campus Caxias • Edição 2026',
                                style: AppTypography.mono(
                                  fontSize: 11,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const Spacer(),

                      // Editorial Headline
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.20),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFF4ADE80),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'CORREÇÃO ASSISTIDA POR IA • YOLO26N + OMR',
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Correção inteligente\npara a Olimpíada de\nMatemática.',
                        style: AppTypography.display(
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.12,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Envie lotes de cartões-resposta, audite marcações ambíguas em segundos e acompanhe a classificação oficial em tempo real.',
                        style: AppTypography.body(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.84),
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Frosted Feature Cards
                      const _HeroFeatureTile(
                        icon: Icons.document_scanner_rounded,
                        title: 'Visão Computacional Embarcada',
                        subtitle:
                            'Detecção de gabarito, identificação e assinatura com TFLite.',
                      ),
                      const SizedBox(height: 10),
                      const _HeroFeatureTile(
                        icon: Icons.grid_on_rounded,
                        title: 'Leitura OMR de Alta Precisão',
                        subtitle:
                            'Alinhamento automático das 20 questões com alerta de rasuras.',
                      ),
                      const SizedBox(height: 10),
                      const _HeroFeatureTile(
                        icon: Icons.verified_user_outlined,
                        title: 'Nuvem Segura e LGPD',
                        subtitle:
                            'Autenticação institucional e sincronização no Cloud Firestore.',
                      ),

                      const Spacer(),

                      Text(
                        'Secretaria Municipal de Educação de Caxias',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Right Auth Panel
        Expanded(
          flex: 6,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: _buildAuthCard(controller, isDesktop: true),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileHeroLayout(AppController controller, double viewportHeight) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: viewportHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              children: [
                // Curved Emerald Brand Hero
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(32),
                    ),
                  ),
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(32),
                          ),
                          child: CustomPaint(
                            painter: _BrandGridBackdropPainter(),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 52),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: const OmmcBrandMark(
                                  size: 68,
                                  borderRadius: 18,
                                  elevated: true,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'OMMC Gabaritos',
                                style: AppTypography.display(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'IFMA • Caxias',
                                  style: AppTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Floating Elevated Auth Card
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _buildAuthCard(controller, isDesktop: false),
                    ),
                  ),
                ),
              ],
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Text(
                'IFMA Caxias • Correção assistida por YOLO26n',
                textAlign: TextAlign.center,
                style: AppTypography.body(
                  fontSize: 12,
                  color: AppColors.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthCard(AppController controller, {required bool isDesktop}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.heroCardRadius),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: AppTheme.elevatedCardShadow,
      ),
      padding: EdgeInsets.all(isDesktop ? 34 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top institutional eyebrow pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.mintGlow,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'COMISSÃO CORRETORA',
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Entrar na OMMC',
            style: AppTypography.display(
              fontSize: isDesktop ? 28 : 22,
              fontWeight: FontWeight.w700,
              color: AppColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isDesktop
                ? 'Acesse com sua conta institucional para enviar fotos de gabaritos, revisar rasuras e consultar o ranking.'
                : 'Acesse com sua conta institucional para enviar fotos de gabaritos e revisar rasuras.',
            style: AppTypography.body(
              fontSize: 13.5,
              color: AppColors.inkSecondary,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 22),

          // Firebase Auth Error Banner
          if (controller.authError != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.errorSoft,
                borderRadius: BorderRadius.circular(AppTheme.inputRadius),
                border: Border.all(color: AppColors.error),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: AppColors.errorDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.authError!,
                      style: AppTypography.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.errorDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Email Field
          Text(
            'E-mail institucional',
            style: AppTypography.body(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.inkPrimary,
              letterSpacing: 0.15,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            style: AppTypography.body(fontSize: 14, color: AppColors.inkPrimary),
            decoration: const InputDecoration(
              hintText: 'nome.sobrenome@ifma.edu.br',
              prefixIcon: Icon(
                Icons.mail_outline_rounded,
                size: 18,
                color: AppColors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Password Field + Forgot Password
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Senha',
                style: AppTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkPrimary,
                  letterSpacing: 0.15,
                ),
              ),
              InkWell(
                onTap: _showForgotPasswordDialog,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    'Esqueci minha senha',
                    style: AppTypography.body(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleSignIn(),
            style: AppTypography.body(fontSize: 14, color: AppColors.inkPrimary),
            decoration: InputDecoration(
              hintText: '••••••••••••',
              prefixIcon: const Icon(
                Icons.lock_outline_rounded,
                size: 18,
                color: AppColors.inkMuted,
              ),
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: const FigmaIcon(AppIcons.eyeVisibility, size: 18),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Remember Session Checkbox
          InkWell(
            onTap: () =>
                controller.setRememberSession(!controller.rememberSession),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      color: controller.rememberSession
                          ? AppColors.primary
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: controller.rememberSession
                            ? AppColors.primary
                            : AppColors.border,
                        width: 1.3,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: controller.rememberSession
                        ? const FigmaIcon(AppIcons.checkboxTick, size: 13)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isDesktop
                          ? 'Manter sessão conectada neste computador'
                          : 'Manter sessão conectada',
                      style: AppTypography.body(
                        fontSize: 12.5,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Primary Sign-In CTA
          OmmcPrimaryButton(
            label: 'Entrar na plataforma',
            expanded: true,
            loading: controller.isLoadingAuth,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            onPressed: _handleSignIn,
          ),
          const SizedBox(height: 12),

          // Secondary Account Creation CTA
          OmmcOutlineButton(
            label: 'Criar conta da comissão',
            expanded: true,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            borderColor: AppColors.borderSubtle,
            textColor: AppColors.primary,
            onPressed: _showCreateAccountDialog,
          ),
          const SizedBox(height: 20),

          // LGPD Compliance Strip
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.sidebar,
              borderRadius: BorderRadius.circular(AppTheme.inputRadius),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: FigmaIcon(
                    isDesktop
                        ? AppIcons.lgpdShieldRed
                        : AppIcons.lgpdShieldGreen,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isDesktop
                        ? 'Dados de estudantes tratados exclusivamente para correção e apuração da OMMC, em conformidade com a LGPD.'
                        : 'Dados de estudantes protegidos conforme a LGPD para apuração da OMMC.',
                    style: AppTypography.body(
                      fontSize: 11.5,
                      color: AppColors.inkSecondary,
                      height: 1.4,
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

class _HeroFeatureTile extends StatelessWidget {
  const _HeroFeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: AppTypography.body(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.78),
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

/// Paints a subtle institutional mathematical dot-grid and optical viewfinder
/// corner marks across emerald hero backgrounds.
class _BrandGridBackdropPainter extends CustomPainter {
  const _BrandGridBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    const spacing = 28.0;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.3, dotPaint);
      }
    }

    // Soft glowing radial accent orb in top-right
    final orbPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF4ADE80).withValues(alpha: 0.16),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.14),
          radius: size.width * 0.48,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      size.width * 0.48,
      orbPaint,
    );

    // Subtle geometric viewfinder brackets in bottom-right
    final bracketPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final boxSize = size.width * 0.28;
    final left = size.width - boxSize - 24;
    final top = size.height - boxSize - 24;
    const arm = 22.0;

    // Top-left corner
    canvas.drawLine(Offset(left, top + arm), Offset(left, top), bracketPaint);
    canvas.drawLine(Offset(left, top), Offset(left + arm, top), bracketPaint);
    // Bottom-right corner
    final right = left + boxSize;
    final bottom = top + boxSize;
    canvas.drawLine(
      Offset(right - arm, bottom),
      Offset(right, bottom),
      bracketPaint,
    );
    canvas.drawLine(
      Offset(right, bottom - arm),
      Offset(right, bottom),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
