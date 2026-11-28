import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/evidence_image_viewer.dart';

/// Shared thumbnails for the original report photos in Review and Progress.
class MunicipalEvidenceGallery extends StatelessWidget {
  const MunicipalEvidenceGallery({super.key, required this.photoUrls});

  final List<String> photoUrls;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GridView.builder(
      padding: EdgeInsets.zero,
      primary: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
      ),
      itemCount: photoUrls.length,
      itemBuilder: (context, index) => Semantics(
        button: true,
        label: 'Open evidence photo ${index + 1}',
        child: InkWell(
          onTap: () => EvidenceImageViewer.openGallery(
            context,
            photoUrls,
            initialIndex: index,
          ),
          child: ClipRRect(
            borderRadius: AppComponentRadius.inputField,
            child: Image.network(
              photoUrls[index],
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: colorScheme.surfaceContainer,
                child: Icon(
                  AppIcons.imageUnavailable,
                  size: AppIconSize.lg,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
