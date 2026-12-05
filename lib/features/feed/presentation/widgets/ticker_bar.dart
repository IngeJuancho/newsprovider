import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';
import '../providers/feed_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class TickerBar extends ConsumerWidget {
  const TickerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    final activeFilter = ref.watch(selectedCategoryFilterProvider);
    final liveQuotes = ref.watch(liveTickerQuotesProvider).value ?? {};
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Filter companies followed by user (default + custom added)
    final followedCompanies = preferences.allCompanies.where((c) {
      return preferences.followedCompanyIds.contains(c.id);
    }).toList();

    if (followedCompanies.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF1F3F5),
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 0.8,
          ),
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 0.8,
          ),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: followedCompanies.length,
        separatorBuilder: (_, _) => VerticalDivider(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 20,
          indent: 10,
          endIndent: 10,
        ),
        itemBuilder: (context, index) {
          final company = followedCompanies[index];
          final livePct = company.symbol != null
              ? liveQuotes[company.symbol]
              : null;
          final pct = livePct ?? company.marketChangePercent ?? 0.0;
          final isPos = pct >= 0;
          final changeColor = isPos ? AppColors.marketGain : AppColors.marketLoss;
          final isActive = activeFilter == company.id;

          return InkWell(
            onTap: () {
              final notifier = ref.read(selectedCategoryFilterProvider.notifier);
              if (isActive) {
                notifier.setCategory('all');
              } else {
                notifier.setCategory(company.id);
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Filtrando feed por ${company.name} (${company.symbol ?? ""})'),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.primaryBlue.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isActive
                    ? Border.all(color: AppColors.primaryBlue, width: 1)
                    : null,
              ),
              child: Center(
                child: Semantics(
                  label: '${company.name}, ${company.symbol}, ${isPos ? "sube" : "baja"} ${pct.toStringAsFixed(2)}%',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        company.symbol ?? company.id.toUpperCase(),
                        style: AppTypography.tickerStyle(
                          isDark: isDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isActive ? AppColors.primaryBlue : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        isPos ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                        color: changeColor,
                        size: 16,
                      ),
                      Text(
                        '${isPos ? '+' : ''}${pct.toStringAsFixed(2)}%',
                        style: AppTypography.tickerStyle(
                          isDark: isDark,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: changeColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
