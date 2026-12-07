import 'package:flutter/material.dart';
import '../../domain/models/entity_tag.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class EntityBadge extends StatelessWidget {
  final EntityTag tag;
  final VoidCallback? onTap;

  const EntityBadge({
    super.key,
    required this.tag,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content;
    switch (tag.type) {
      case EntityType.company:
        content = _buildCompanyBadge(context, isDark);
        break;
      case EntityType.country:
        content = _buildCountryBadge(context, isDark);
        break;
      case EntityType.organization:
        content = _buildOrgBadge(context, isDark);
        break;
      case EntityType.category:
        content = _buildCategoryBadge(context, isDark);
        break;
    }

    if (onTap == null) return content;

    return Semantics(
      button: true,
      label: '${tag.name} filtro',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: content,
      ),
    );
  }

  Widget _buildCompanyBadge(BuildContext context, bool isDark) {
    final hasChange = tag.hasMarketChange;
    final isPos = tag.isPositiveChange;
    final changeColor =
        isPos ? AppColors.marketGainFor(isDark) : AppColors.marketLossFor(isDark);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              tag.symbol ?? tag.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tickerStyle(
                isDark: isDark,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (hasChange) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: changeColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${isPos ? '+' : ''}${tag.marketChangePercent!.toStringAsFixed(2)}%',
                style: AppTypography.tickerStyle(
                  isDark: isDark,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: changeColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCountryBadge(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.tagCountryBg.withValues(alpha: 0.4) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? AppColors.primaryBlue.withValues(alpha: 0.3) : AppColors.primaryBlue.withValues(alpha: 0.2),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tag.icon != null) ...[
            Text(tag.icon!, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              tag.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF93C5FD) : AppColors.primaryBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrgBadge(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.tagOrgBg.withValues(alpha: 0.5) : const Color(0xFFFAF5FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF6B21A8).withValues(alpha: 0.3) : const Color(0xFFC084FC).withValues(alpha: 0.3),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tag.icon != null) ...[
            Text(tag.icon!, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              tag.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBadge(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 0.8,
        ),
      ),
      child: Text(
        tag.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
        ),
      ),
    );
  }
}
