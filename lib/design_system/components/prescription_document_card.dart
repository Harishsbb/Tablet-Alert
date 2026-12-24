import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/image_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/rx_image.dart';

/// Compact, sage-tinted prescription document strip that stays distinct from
/// white content rows and never crowds the viewport when empty.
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
                "$parentName's Prescription".toUpperCase(),
                style: AppTypography.eyebrow,
              ),
            ),
            if (hasRx)
              InkWell(
                onTap: onShowAddSheet,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FLucideIcons.plus,
                        size: 13.5,
                        color: AppColors.forestGreen,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Add page',
                        style: TextStyle(
                          fontSize: 12,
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: hasRx
              ? Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 58,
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
                                width: 48,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: isPdf
                                      ? AppColors.errorBg
                                      : AppColors.surface,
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
                                              size: 16,
                                              color: AppColors.error,
                                            ),
                                            SizedBox(height: 1),
                                            Text(
                                              'PDF',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.error,
                                              ),
                                            ),
                                          ],
                                        )
                                      : RxImage(
                                          path: itemPath,
                                          width: 48,
                                          height: 58,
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
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(
                            FLucideIcons.fileText,
                            size: 16,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Upload once — linked to all of $parentName’s tablets',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _RxActionChip(
                            icon: FLucideIcons.image,
                            label: 'Gallery',
                            onTap: onAddFromGallery,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _RxActionChip(
                            icon: FLucideIcons.camera,
                            label: 'Camera',
                            primary: true,
                            onTap: onAddFromCamera,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _RxActionChip(
                            icon: FLucideIcons.fileUp,
                            label: 'Insert PDF',
                            onTap: onAddPdf,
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

class _RxActionChip extends StatelessWidget {
  const _RxActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? AppColors.forestGreen : AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: primary ? AppColors.forestGreen : AppColors.border,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: primary
                      ? AppColors.electricLime
                      : AppColors.forestGreen,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary
                        ? AppColors.textOnDark
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
