import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/image_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/rx_image.dart';

/// Refined prescription document strip — flat hairline container with crisp
/// thumbnail previews and quiet inline actions.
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                "$parentName's Prescription",
                style: AppTypography.subtitle,
              ),
            ),
            if (hasRx)
              InkWell(
                onTap: onShowAddSheet,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FLucideIcons.plus,
                        size: 14,
                        color: AppColors.forestGreen,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Add page',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forestGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.border),
          ),
          child: hasRx
              ? Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 62,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: pagePaths.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final itemPath = pagePaths[index];
                            final isPdf = ImageService.isPdfPath(itemPath);
                            return InkWell(
                              onTap: () => onViewPage(index),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 52,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: isPdf
                                      ? AppColors.errorBg
                                      : AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: isPdf
                                      ? const Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              FLucideIcons.fileText,
                                              size: 18,
                                              color: AppColors.error,
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'PDF',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.error,
                                              ),
                                            ),
                                          ],
                                        )
                                      : RxImage(
                                          path: itemPath,
                                          width: 52,
                                          height: 62,
                                          fit: BoxFit.cover,
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FButton(
                      variant: .outline,
                      size: .sm,
                      onPress: () => onViewPage(0),
                      prefix: const Icon(FLucideIcons.eye, size: 14),
                      child: Text(
                        pagePaths.length > 1
                            ? 'View (${pagePaths.length})'
                            : 'View',
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload once — linked to all of $parentName’s tablets.',
                      style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FButton(
                          variant: .outline,
                          size: .sm,
                          onPress: onAddFromGallery,
                          prefix: const Icon(FLucideIcons.image, size: 14),
                          child: const Text('Gallery'),
                        ),
                        FButton(
                          size: .sm,
                          onPress: onAddFromCamera,
                          prefix: const Icon(FLucideIcons.camera, size: 14),
                          child: const Text('Camera'),
                        ),
                        FButton(
                          variant: .outline,
                          size: .sm,
                          onPress: onAddPdf,
                          prefix: const Icon(FLucideIcons.fileUp, size: 14),
                          child: const Text('Insert PDF'),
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
