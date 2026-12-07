import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/feed_providers.dart';
import '../../../preferences/presentation/providers/preferences_provider.dart';
import '../../../../core/theme/app_colors.dart';

class FeedCategoryChips extends ConsumerWidget {
  const FeedCategoryChips({super.key});

  static const List<Map<String, String>> baseCategories = [
    {'id': 'all', 'label': 'Todo el Feed', 'icon': '✨'},
    {'id': 'markets', 'label': 'Bolsa y Mercados', 'icon': '📈'},
    {'id': 'tech', 'label': 'Tecnología e IA', 'icon': '⚡'},
    {'id': 'geopolitics', 'label': 'Geopolítica', 'icon': '🌍'},
    {'id': 'economy', 'label': 'Macroeconomía', 'icon': '📊'},
    {'id': 'energy', 'label': 'Energía y Crudo', 'icon': '🔋'},
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedFilter = ref.watch(selectedCategoryFilterProvider);
    final preferences = ref.watch(preferencesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Dynamically compile active filter chips:
    // 1. "Todo"
    // 2. Active followed countries
    // 3. Active followed companies
    // 4. Base Categories
    final chips = <Map<String, String>>[
      {'id': 'all', 'label': 'Todo el Feed', 'icon': '✨'},
    ];

    // Followed countries
    for (final country in preferences.allCountries) {
      if (preferences.selectedCountryIds.contains(country.id)) {
        chips.add({
          'id': country.id,
          'label': country.name,
          'icon': country.icon ?? '🌍',
        });
      }
    }

    // Followed companies
    for (final company in preferences.allCompanies) {
      if (preferences.followedCompanyIds.contains(company.id)) {
        chips.add({
          'id': company.id,
          'label': company.symbol ?? company.name,
          'icon': '📈',
        });
      }
    }

    // Categories
    for (final cat in baseCategories.skip(1)) {
      chips.add(cat);
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (int index = 0; index < chips.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              Builder(
                builder: (context) {
                  final item = chips[index];
                  final isSelected = selectedFilter == item['id'];
                  return FilterChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    showCheckmark: false,
                    selected: isSelected,
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(item['icon']!, style: const TextStyle(fontSize: 12)),
                        const SizedBox(width: 6),
                        Text(
                          item['label']!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary),
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                    selectedColor: AppColors.primaryBlue,
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.primaryBlue
                          : (isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder),
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      if (isSelected && item['id'] != 'all') {
                        ref
                            .read(selectedCategoryFilterProvider.notifier)
                            .setCategory('all');
                      } else {
                        ref
                            .read(selectedCategoryFilterProvider.notifier)
                            .setCategory(item['id']!);
                      }
                    },
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
