import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/image_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/rx_image.dart';
import 'app_surface_card.dart';

/// Shared per-parent prescription document card with thumbnail strip, PDF
/// indicators, and accessible Add / View actions built with Forui buttons.
class PrescriptionDocumentCard extends StatelessWidget {
  const PrescriptionDocumentCard({
    super.key,
    required this.parentName,
    required this.pagePaths,
    required this.onViewPage,
    required this.onAddFromGallery,
    required this.onAddFromCamera,
    required this.onAddPdf,
    required this.onShowAddSheet,
  });

  final String parentName;
  final List<String> pagePaths;
  final ValueChanged<int> onViewPage;
  final VoidCallback onAddFromGallery;
  final VoidCallback onAddFromCamera;
  final VoidCallback onAddPdf;
  final VoidCallback onShowAddSheet;

  @override
  Widget build(BuildContext context) {
    final hasRx = pagePaths.isNotEmpty;

    return AppSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  FLucideIcons.fileText,
                  size: 19,
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "$parentName's Prescription",
                      style: AppTypography.subtitle,
                    ),
                    Text(
                      hasRx
                          ? '${pagePaths.length} ${pagePaths.length == 1 ? 'page' : 'pages'} saved · Shared across all tablets'
                          : 'Upload once — linked to all of $parentName\'s medicines',
                      style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (hasRx) ...[
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pagePaths.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final itemPath = pagePaths[index];
                  final isPdf = ImageService.isPdfPath(itemPath);
                  return Semantics(
                    button: true,
                    label: isPdf
                        ? 'View PDF prescription ${index + 1}'
                        : 'View prescription page ${index + 1}',
                    child: InkWell(
                      onTap: () => onViewPage(index),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: Stack(
                        children: [
                          if (isPdf)
                            Container(
                              width: 78,
                              height: 92,
                              decoration: BoxDecoration(
                                color: AppColors.errorBg,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusMd,
                                ),
                                border: Border.all(
                                  color: AppColors.error.withValues(alpha: 0.3),
                                ),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    FLucideIcons.fileText,
                                    size: 26,
                                    color: AppColors.error,
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'PDF',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                              child: RxImage(
                                path: itemPath,
                                width: 78,
                                height: 92,
                                fit: BoxFit.cover,
                              ),
                            ),
                          Positioned(
                            left: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.deepGreen.withValues(
                                  alpha: 0.86,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isPdf ? 'PDF ${index + 1}' : 'P${index + 1}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textOnDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                FButton(
                  onPress: () => onViewPage(0),
                  prefix: const Icon(FLucideIcons.eye, size: 16),
                  child: Text(
                    pagePaths.length > 1
                        ? 'View All (${pagePaths.length})'
                        : 'View',
                  ),
                ),
                FButton(
                  variant: .outline,
                  onPress: onShowAddSheet,
                  prefix: const Icon(FLucideIcons.plus, size: 16),
                  child: const Text('Add Page / PDF'),
                ),
              ],
            ),
          ] else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                FButton(
                  variant: .outline,
                  onPress: onAddFromGallery,
                  prefix: const Icon(FLucideIcons.image, size: 16),
                  child: const Text('Gallery'),
                ),
                FButton(
                  onPress: onAddFromCamera,
                  prefix: const Icon(FLucideIcons.camera, size: 16),
                  child: const Text('Camera'),
                ),
                FButton(
                  variant: .outline,
                  onPress: onAddPdf,
                  prefix: const Icon(FLucideIcons.fileUp, size: 16),
                  child: const Text('Insert PDF'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
