import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/core/utils/date_formatter.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/app_shell.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';
import 'package:ommc_gabaritos/widgets/yolo_debug_tester.dart';

/// Implements Figma nodes:
/// - Desktop: 1:2770 ("Estados da Aplicação — OMMC")
/// - Mobile:  1:2914 ("Estados da Aplicação Mobile — OMMC")
///
/// Interactive batch upload, QR association, and YOLO26n status monitor persisted in Firestore.
class UploadStatesScreen extends StatefulWidget {
  const UploadStatesScreen({super.key});

  @override
  State<UploadStatesScreen> createState() => _UploadStatesScreenState();
}

class _UploadStatesScreenState extends State<UploadStatesScreen> {
  Future<void> _showNewBatchDialog(AppController controller) async {
    final schoolCtrl = TextEditingController();
    final cardsCtrl = TextEditingController(text: '20');
    final picker = ImagePicker();
    var selectedLevel = 1;
    var selectedFiles = <XFile>[];
    var analyzing = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            side: const BorderSide(color: AppColors.border),
          ),
          title: Text(
            'Enviar novo lote de gabaritos',
            style: AppTypography.display(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selecione as fotos do lote para análise local via YOLO26n (best_custom.tflite) ou registre a quantidade manualmente. Os dados são salvos no Cloud Firestore.',
                  style: AppTypography.body(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: schoolCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Escola',
                    hintText: 'Nome da escola participante',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: selectedLevel,
                  decoration: const InputDecoration(labelText: 'Nível da prova'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Nível 1 (6º e 7º anos)')),
                    DropdownMenuItem(value: 2, child: Text('Nível 2 (8º e 9º anos)')),
                    DropdownMenuItem(value: 3, child: Text('Nível 3 (Ensino Médio)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedLevel = v);
                  },
                ),
                const SizedBox(height: 12),
                OmmcOutlineButton(
                  label: selectedFiles.isEmpty
                      ? 'Selecionar fotos para análise YOLO26n'
                      : '${selectedFiles.length} foto(s) selecionada(s) para TFLite',
                  expanded: true,
                  fontSize: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onPressed: analyzing
                      ? null
                      : () async {
                          final picked = await picker.pickMultiImage();
                          if (picked.isNotEmpty) {
                            setDialogState(() {
                              selectedFiles = picked;
                              cardsCtrl.text = '${picked.length}';
                            });
                          }
                        },
                ),
                if (selectedFiles.isEmpty) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: cardsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quantidade de cartões-resposta',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            OmmcOutlineButton(
              label: 'Cancelar',
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              onPressed: analyzing ? null : () => Navigator.pop(ctx),
            ),
            OmmcPrimaryButton(
              label: selectedFiles.isEmpty
                  ? 'Processar e salvar'
                  : 'Analisar com YOLO26n',
              loading: analyzing,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              onPressed: analyzing
                  ? null
                  : () async {
                      final school = schoolCtrl.text.trim().isEmpty
                          ? 'Escola não informada'
                          : schoolCtrl.text.trim();
                      if (selectedFiles.isNotEmpty) {
                        setDialogState(() => analyzing = true);
                        final byteList = <Uint8List>[];
                        for (final f in selectedFiles) {
                          byteList.add(await f.readAsBytes());
                        }
                        final res = await controller.analyzeAndSubmitBatch(
                          school: school,
                          level: selectedLevel,
                          images: byteList,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        final rpt = res.report;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: res.error != null
                                ? AppColors.error
                                : AppColors.primary,
                            content: Text(
                              res.error ??
                                  'Lote analisado via YOLO26n (${rpt?.validSheets ?? 0}/${rpt?.totalImages ?? 0} válidas em ${rpt?.totalInferenceMs ?? 0} ms) e salvo no Firestore!',
                            ),
                          ),
                        );
                        return;
                      }

                      final cards = int.tryParse(cardsCtrl.text.trim()) ?? 45;
                      final error = await controller.submitNewBatch(
                        school: school,
                        level: selectedLevel,
                        cardsCount: cards.clamp(1, 500),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor:
                              error != null ? AppColors.error : AppColors.primary,
                          content: Text(
                            error ??
                                'Novo lote enviado e salvo no Cloud Firestore com sucesso!',
                          ),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
    schoolCtrl.dispose();
    cardsCtrl.dispose();
  }

  Future<void> _showAssociateQrDialog(
    AppController controller,
    BatchModel? errorBatch,
  ) async {
    if (errorBatch == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Não há lotes com erro de QR Code pendentes.'),
        ),
      );
      return;
    }

    final studentCtrl = TextEditingController();
    final qrCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text(
          'Associar aluno manualmente',
          style: AppTypography.display(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vincule manualmente os cartões com erro de leitura do lote ${errorBatch.code}.',
                style: AppTypography.body(
                  fontSize: 12,
                  color: AppColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: studentCtrl,
                decoration: const InputDecoration(labelText: 'Nome do estudante'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qrCtrl,
                decoration: const InputDecoration(labelText: 'Código QR do estudante'),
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
            label: 'Confirmar vínculo',
            backgroundColor: AppColors.error,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            onPressed: () async {
              final error = await controller.associateQrBatch(
                batchId: errorBatch.id,
                studentName: studentCtrl.text.trim(),
                qrCode: qrCtrl.text.trim(),
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor:
                      error != null ? AppColors.error : AppColors.primary,
                  content: Text(
                    error ?? 'Cartões do lote ${errorBatch.code} vinculados e salvos!',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
    studentCtrl.dispose();
    qrCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    return AppShell(
      currentRoute: AppRoute.uploadStates,
      mobileTopBar: const MobileTopHeader(
        title: 'Estados do sistema',
        subtitle: 'IFMA • OMMC 2026',
        showLogo: true,
      ),
      desktopBody: _buildDesktop(controller),
      mobileBody: _buildMobile(controller),
    );
  }

  Widget _buildDesktop(AppController controller) {
    final progress = controller.processingTotal > 0
        ? controller.processingDone / controller.processingTotal
        : 0.0;
    final errorBatch = controller.batches
        .where((b) => b.status == BatchStatus.qrIlegivel)
        .firstOrNull;
    final completedBatch = controller.batches
        .where((b) => b.status == BatchStatus.corrigido)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Estados da aplicação',
          style: AppTypography.display(fontSize: 28),
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        // Top Row: Loading + Empty
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Loading State
              Expanded(
                child: OmmcCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Carregando / Processamento YOLO26n',
                              style: AppTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const OmmcStatusBadge(
                            label: 'Loading',
                            tone: BadgeTone.primarySoft,
                            monospace: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              controller.processingBatchCode.isEmpty
                                  ? 'Aguardando envio de lote...'
                                  : 'Analisando lote ${controller.processingBatchCode}...',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                fontSize: 13,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${controller.processingDone} / ${controller.processingTotal} cartões',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OmmcProgressBar(value: progress),
                      const SizedBox(height: 18),
                      const _SkeletonBar(height: 36),
                      const SizedBox(height: 10),
                      const _SkeletonBar(height: 36),
                      const Spacer(),
                      const SizedBox(height: 18),
                      Text(
                        'Exibido durante o envio de fotos, leitura de QR Code e classificação das 20 questões.',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),

              // 2. Empty State
              Expanded(
                child: OmmcCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Estado vazio (sem pendências)',
                              style: AppTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const OmmcStatusBadge(
                            label: 'Empty',
                            tone: BadgeTone.neutral,
                            monospace: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 26,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.sidebar,
                          borderRadius:
                              BorderRadius.circular(AppTheme.cardRadius),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: AppColors.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const FigmaIcon(
                                AppIcons.emptyInbox,
                                size: 22,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Nenhuma marcação ambígua pendente',
                              textAlign: TextAlign.center,
                              style: AppTypography.display(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Todos os gabaritos enviados até agora já foram auditados.',
                              textAlign: TextAlign.center,
                              style: AppTypography.body(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            OmmcPrimaryButton(
                              label: 'Enviar novo lote',
                              fontSize: 12,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 9,
                              ),
                              onPressed: () => _showNewBatchDialog(controller),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Aplicado em filas zeradas, buscas sem resultado e provas recém-criadas.',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Bottom Row: Error + Success
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 3. Error State
              Expanded(
                child: OmmcCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Erro de leitura / Autenticação',
                              style: AppTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const OmmcStatusBadge(
                            label: 'Error',
                            tone: BadgeTone.error,
                            monospace: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius:
                              BorderRadius.circular(AppTheme.cardRadius),
                          border: Border.all(color: AppColors.error),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: FigmaIcon(
                                    AppIcons.errorCircle,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        errorBatch != null
                                            ? 'QR Code ilegível em ${errorBatch.qrErrorsCount} cartões'
                                            : 'Nenhum erro de QR Code pendente',
                                        style: AppTypography.display(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.errorDark,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        errorBatch != null
                                            ? 'Não foi possível vincular automaticamente os cartões do lote ${errorBatch.code} (${errorBatch.school}).'
                                            : 'Todos os lotes enviados tiveram identificação lida normalmente ou ainda não há lotes com erro.',
                                        style: AppTypography.body(
                                          fontSize: 12,
                                          color: AppColors.errorDark,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OmmcPrimaryButton(
                                  label: 'Associar aluno manualmente',
                                  backgroundColor: AppColors.error,
                                  fontSize: 12,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  onPressed: () => _showAssociateQrDialog(
                                    controller,
                                    errorBatch,
                                  ),
                                ),
                                OmmcOutlineButton(
                                  label: 'Reenviar foto',
                                  fontSize: 12,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 9,
                                  ),
                                  borderColor: Colors.transparent,
                                  onPressed: () =>
                                      _showNewBatchDialog(controller),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 16),
                      Text(
                        'Sempre oferece ação imediata de recuperação (associar aluno, reenviar foto ou tentar novamente).',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),

              // 4. Success State
              Expanded(
                child: OmmcCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Confirmação de correção concluída',
                              style: AppTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const OmmcStatusBadge(
                            label: 'Success',
                            tone: BadgeTone.success,
                            monospace: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius:
                              BorderRadius.circular(AppTheme.cardRadius),
                          border: Border.all(color: AppColors.success),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: FigmaIcon(
                                    AppIcons.successCircle,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        completedBatch != null
                                            ? 'Lote ${completedBatch.code} corrigido e publicado'
                                            : 'Nenhum lote concluído ainda',
                                        style: AppTypography.display(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        completedBatch != null
                                            ? '${completedBatch.cardsCount} cartões de ${completedBatch.school} processados'
                                                '${completedBatch.createdAt != null ? ' em ${AppDateFormatter.full(completedBatch.createdAt)}' : ''}'
                                                ' e notas atualizadas no ranking.'
                                            : 'Envie seu primeiro lote de fotos para acompanhar a conclusão e publicação das notas.',
                                        style: AppTypography.body(
                                          fontSize: 12,
                                          color: AppColors.primaryDark,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            OmmcPrimaryButton(
                              label: 'Consultar ranking atualizado',
                              backgroundColor: AppColors.success,
                              fontSize: 12,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              onPressed: () =>
                                  controller.navigateTo(AppRoute.ranking),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 16),
                      Text(
                        'Confirma salvamento de gabarito oficial, conclusão de revisão e publicação de notas.',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (kDebugMode) ...[
          const SizedBox(height: 20),
          const YoloDebugTesterCard(),
        ],
      ],
    );
  }

  Widget _buildMobile(AppController controller) {
    final progress = controller.processingTotal > 0
        ? controller.processingDone / controller.processingTotal
        : 0.0;
    final errorBatch = controller.batches
        .where((b) => b.status == BatchStatus.qrIlegivel)
        .firstOrNull;
    final completedBatch = controller.batches
        .where((b) => b.status == BatchStatus.corrigido)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Loading Card
        OmmcCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Carregando YOLO26n',
                      style: AppTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const OmmcStatusBadge(
                    label: 'Loading',
                    tone: BadgeTone.primarySoft,
                    monospace: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      controller.processingBatchCode.isEmpty
                          ? 'Nenhum lote em andamento'
                          : 'Lote ${controller.processingBatchCode}',
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        fontSize: 13,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${controller.processingDone} / ${controller.processingTotal}',
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OmmcProgressBar(value: progress),
              const SizedBox(height: 12),
              const _SkeletonBar(height: 36),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Empty Card
        OmmcCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const FigmaIcon(AppIcons.emptyInbox, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhuma rasura pendente',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Todos os gabaritos enviados já foram auditados.',
                textAlign: TextAlign.center,
                style: AppTypography.body(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 14),
              OmmcPrimaryButton(
                label: 'Enviar novo lote',
                fontSize: 13,
                onPressed: () => _showNewBatchDialog(controller),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Error Card
        OmmcCard(
          padding: const EdgeInsets.all(16),
          backgroundColor: AppColors.errorSoft,
          borderColor: AppColors.error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: FigmaIcon(AppIcons.errorCircle, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          errorBatch != null
                              ? 'QR Code ilegível (${errorBatch.code})'
                              : 'Sem erros de QR Code',
                          style: AppTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.errorDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          errorBatch != null
                              ? '${errorBatch.qrErrorsCount} cartões do lote ${errorBatch.code} precisam de vínculo manual.'
                              : 'Nenhum cartão pendente de vínculo manual no momento.',
                          style: AppTypography.body(
                            fontSize: 13,
                            color: AppColors.errorDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              OmmcPrimaryButton(
                label: 'Associar aluno manualmente',
                backgroundColor: AppColors.error,
                expanded: true,
                onPressed: () =>
                    _showAssociateQrDialog(controller, errorBatch),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Success Card
        OmmcCard(
          padding: const EdgeInsets.all(16),
          backgroundColor: AppColors.successSoft,
          borderColor: AppColors.success,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: FigmaIcon(AppIcons.successCircle, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          completedBatch != null
                              ? 'Lote ${completedBatch.code} corrigido'
                              : 'Nenhum lote corrigido ainda',
                          style: AppTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          completedBatch != null
                              ? '${completedBatch.cardsCount} cartões apurados'
                                  '${completedBatch.createdAt != null ? ' em ${AppDateFormatter.full(completedBatch.createdAt)}' : ''}'
                                  ' e notas atualizadas no ranking.'
                              : 'Envie um lote para publicar as notas no ranking.',
                          style: AppTypography.body(
                            fontSize: 13,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              OmmcPrimaryButton(
                label: 'Ver ranking atualizado',
                backgroundColor: AppColors.success,
                expanded: true,
                onPressed: () => controller.navigateTo(AppRoute.ranking),
              ),
            ],
          ),
        ),
        if (kDebugMode) ...[
          const SizedBox(height: 14),
          const YoloDebugTesterCard(),
        ],
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
    );
  }
}
