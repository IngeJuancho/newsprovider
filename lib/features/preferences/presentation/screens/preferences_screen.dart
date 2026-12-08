import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:newsprovider/core/network/company_lookup_service.dart';
import 'package:newsprovider/core/services/seen_articles_service.dart';
import 'package:newsprovider/core/theme/app_colors.dart';
import 'package:newsprovider/core/theme/app_typography.dart';
import 'package:newsprovider/core/utils/country_flag_service.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';
import 'package:newsprovider/features/preferences/domain/models/user_preferences.dart';
import 'package:newsprovider/features/preferences/presentation/providers/preferences_provider.dart';

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final CompanyLookupService _companyLookupService = CompanyLookupService();

  Future<void> _addCountryFromData(CountryData country) async {
    final tag = EntityTag(
      id: country.code.toLowerCase(),
      name: country.name,
      type: EntityType.country,
      icon: country.flag,
    );
    await ref.read(preferencesProvider.notifier).addCountry(tag);
    ref.invalidate(feedArticlesProvider);
    _showFeedback('${country.flag} ${country.name} agregado a tu feed');
  }

  Future<void> _addCustomCountry(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;

    final found = CountryFlagService.find(name);
    if (found != null) {
      await _addCountryFromData(found);
      return;
    }

    final flag = name.length == 2 ? CountryFlagService.flagFromCode(name) : '🌍';
    final tag = EntityTag(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name[0].toUpperCase() + (name.length > 1 ? name.substring(1) : ''),
      type: EntityType.country,
      icon: flag,
    );
    await ref.read(preferencesProvider.notifier).addCountry(tag);
    ref.invalidate(feedArticlesProvider);
    _showFeedback('${tag.icon ?? "🌍"} ${tag.name} agregado a tu feed');
  }

  Future<void> _addCompanyFromResult(CompanyLookupResult result) async {
    final tag = result.toEntityTag();
    await ref.read(preferencesProvider.notifier).addCompany(tag);
    ref.invalidate(feedArticlesProvider);
    _showFeedback('${tag.name} (${tag.symbol ?? ""}) agregada');
  }

  Future<void> _addCustomCompany(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;

    final offline = _companyLookupService.searchOffline(name);
    if (offline.isNotEmpty) {
      await _addCompanyFromResult(offline.first);
      return;
    }

    final symbol = name.length <= 5 ? name.toUpperCase() : null;
    final tag = EntityTag(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name[0].toUpperCase() + (name.length > 1 ? name.substring(1) : ''),
      symbol: symbol,
      type: EntityType.company,
      marketChangePercent: 0.0,
    );
    await ref.read(preferencesProvider.notifier).addCompany(tag);
    ref.invalidate(feedArticlesProvider);
    _showFeedback('${tag.name} agregada a tus empresas seguidas');
  }

  void _showFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final notifier = ref.read(preferencesProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Preferencias'),
          bottom: TabBar(
            labelColor: AppColors.accentFor(isDark),
            unselectedLabelColor:
                isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            indicatorColor: AppColors.accentFor(isDark),
            indicatorWeight: 2.5,
            labelStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            unselectedLabelStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            tabs: const [
              Tab(height: 48, text: 'Intereses'),
              Tab(height: 48, text: 'Apariencia'),
              Tab(height: 48, text: 'Motor ML'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildInterestsTab(context, preferences, notifier, isDark),
            _buildAppearanceTab(context, preferences, notifier, isDark),
            _buildMlTab(context, isDark),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: Intereses (solo elementos activos + BottomSheet para agregar)
  // ---------------------------------------------------------------------------
  Widget _buildInterestsTab(
    BuildContext context,
    UserPreferences preferences,
    PreferencesNotifier notifier,
    bool isDark,
  ) {
    final activeCountries = preferences.allCountries
        .where((c) => preferences.selectedCountryIds.contains(c.id))
        .toList();
    final activeCompanies = preferences.allCompanies
        .where((c) => preferences.followedCompanyIds.contains(c.id))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        _PreferenceSectionCard(
          isDark: isDark,
          icon: Icons.public_rounded,
          title: 'Países (${activeCountries.length})',
          actionLabel: '+ Agregar',
          actionSemanticLabel: 'Agregar país de interés',
          onAction: () => _openCountryPickerSheet(context, preferences),
          child: activeCountries.isEmpty
              ? _buildEmptyHint(
                  'Sin países seleccionados. Toca "+ Agregar" para elegir.',
                  isDark,
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: activeCountries.map((country) {
                    final isCustom =
                        preferences.customCountries.any((c) => c.id == country.id);
                    return InputChip(
                      avatar: Text(
                        country.icon ?? '🌍',
                        style: const TextStyle(fontSize: 14),
                      ),
                      label: Text(country.name),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                      backgroundColor: isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFF8FAFC),
                      side: BorderSide(
                        color: AppColors.primaryBlue.withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      deleteIcon: const Icon(Icons.close, size: 18),
                      deleteButtonTooltipMessage: 'Eliminar ${country.name}',
                      onDeleted: () async {
                        if (isCustom) {
                          await notifier.removeCustomCountry(country.id);
                        } else {
                          await notifier.toggleCountry(country.id);
                        }
                        ref.invalidate(feedArticlesProvider);
                      },
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 14),
        _PreferenceSectionCard(
          isDark: isDark,
          icon: Icons.trending_up_rounded,
          title: 'Empresas y Tickers (${activeCompanies.length})',
          actionLabel: '+ Agregar',
          actionSemanticLabel: 'Seguir empresa o ticker',
          onAction: () => _openCompanyPickerSheet(context, preferences),
          child: activeCompanies.isEmpty
              ? _buildEmptyHint(
                  'Sin empresas seguidas. Toca "+ Agregar" para buscar.',
                  isDark,
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: activeCompanies.map((company) {
                    final isCustom =
                        preferences.customCompanies.any((c) => c.id == company.id);
                    return InputChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (company.symbol != null) ...[
                            Text(
                              company.symbol!,
                              style: AppTypography.tickerStyle(
                                isDark: isDark,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.accentFor(isDark),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            company.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFF8FAFC),
                      side: BorderSide(
                        color: AppColors.primaryBlue.withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      deleteIcon: const Icon(Icons.close, size: 18),
                      deleteButtonTooltipMessage: 'Dejar de seguir ${company.name}',
                      onDeleted: () async {
                        if (isCustom) {
                          await notifier.removeCustomCompany(company.id);
                        } else {
                          await notifier.toggleCompany(company.id);
                        }
                        ref.invalidate(feedArticlesProvider);
                      },
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 14),
        _PreferenceSectionCard(
          isDark: isDark,
          icon: Icons.category_outlined,
          title: 'Categorías (${preferences.selectedCategoryIds.length})',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserPreferences.availableCategories.map((cat) {
              final isSelected =
                  preferences.selectedCategoryIds.contains(cat.id);
              return _buildCompactFilterChip(
                label: cat.name,
                iconText: cat.icon ?? '📌',
                isSelected: isSelected,
                isDark: isDark,
                onTap: () async {
                  await notifier.toggleCategory(cat.id);
                  ref.invalidate(feedArticlesProvider);
                },
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        _PreferenceSectionCard(
          isDark: isDark,
          icon: Icons.account_balance_outlined,
          title:
              'Organismos (${preferences.followedOrganizationIds.length})',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserPreferences.availableOrganizations.map((org) {
              final isSelected =
                  preferences.followedOrganizationIds.contains(org.id);
              return _buildCompactFilterChip(
                label: org.name,
                iconText: org.icon ?? '🏛️',
                isSelected: isSelected,
                isDark: isDark,
                onTap: () async {
                  await notifier.toggleOrganization(org.id);
                  ref.invalidate(feedArticlesProvider);
                },
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: Apariencia e Idioma (filas compactas estilo Settings)
  // ---------------------------------------------------------------------------
  Widget _buildAppearanceTab(
    BuildContext context,
    UserPreferences preferences,
    PreferencesNotifier notifier,
    bool isDark,
  ) {
    final currentLangLabel =
        UserPreferences.supportedLanguages[preferences.preferredLanguage] ??
            preferences.preferredLanguage.toUpperCase();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        Material(
          color: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.palette_outlined,
                          size: 20,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Tema visual',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'system',
                            label: Text('Sistema'),
                            icon: Icon(Icons.phone_android_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: 'light',
                            label: Text('Claro'),
                            icon: Icon(Icons.light_mode_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: 'dark',
                            label: Text('Oscuro'),
                            icon: Icon(Icons.dark_mode_rounded, size: 16),
                          ),
                        ],
                        selected: {preferences.themeMode},
                        onSelectionChanged: (selection) {
                          if (selection.isNotEmpty) {
                            notifier.setThemeMode(selection.first);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(
                  Icons.translate_rounded,
                  size: 20,
                  color: AppColors.primaryBlue,
                ),
                title: const Text(
                  'Idioma de lectura',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Ofrece traducir noticias en otro idioma',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      currentLangLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentFor(isDark),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                  ],
                ),
                onTap: () => _openLanguagePickerSheet(context, preferences),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: Motor ML (Perfil aprendido + control de historial)
  // ---------------------------------------------------------------------------
  Widget _buildMlTab(BuildContext context, bool isDark) {
    final profileAsync = ref.watch(mlProfileSummaryProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        _PreferenceSectionCard(
          isDark: isDark,
          icon: Icons.psychology_outlined,
          title: 'Aprendizaje del Algoritmo',
          child: profileAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Consultando perfil ML...',
                style: TextStyle(fontSize: 12),
              ),
            ),
            error: (_, _) => const Text(
              'Perfil ML disponible al conectarse a internet',
              style: TextStyle(fontSize: 12),
            ),
            data: (summary) {
              if (summary == null) {
                return const Text(
                  'Sin métricas remotas todavía',
                  style: TextStyle(fontSize: 12),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MlMetricTile(
                          isDark: isDark,
                          label: 'Señales positivas',
                          value: '${summary.totalPositiveEvents}',
                          icon: Icons.thumb_up_alt_outlined,
                          color: AppColors.marketGainFor(isDark),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MlMetricTile(
                          isDark: isDark,
                          label: 'Señales negativas',
                          value: '${summary.totalNegativeEvents}',
                          icon: Icons.thumb_down_alt_outlined,
                          color: AppColors.marketLossFor(isDark),
                        ),
                      ),
                    ],
                  ),
                  if (summary.topTopics.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Temas principales aprendidos',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: summary.topTopics
                          .map(
                            (topic) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primaryBlue.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                topic,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentFor(isDark),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: const Icon(
              Icons.history_toggle_off_rounded,
              size: 20,
              color: AppColors.primaryBlue,
            ),
            title: const Text(
              'Restablecer noticias vistas',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Vuelve a mostrar arriba las noticias que ya leíste',
              style: TextStyle(
                fontSize: 12,
                color:
                    isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
            onTap: () async {
              await ref.read(seenArticlesServiceProvider).clear();
              ref.invalidate(feedArticlesProvider);
              _showFeedback('Historial de noticias vistas restablecido');
            },
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Icon(
              Icons.cleaning_services_outlined,
              size: 20,
              color: AppColors.accentFor(isDark),
            ),
            title: const Text(
              'Limpiar caché local',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Libera memoria de imágenes y recarga el feed desde la nube',
              style: TextStyle(
                fontSize: 12,
                color:
                    isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
            onTap: () async {
              PaintingBinding.instance.imageCache.clear();
              PaintingBinding.instance.imageCache.clearLiveImages();
              await ref.read(serverlessFeedDataSourceProvider).clearOfflineCache();
              ref.invalidate(feedArticlesProvider);
              _showFeedback('Caché local limpiado');
            },
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'GlobalPulse / NewsProvider • v1.0.0',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BottomSheets limpios para agregar Países, Empresas o elegir Idioma
  // ---------------------------------------------------------------------------
  void _openCountryPickerSheet(
    BuildContext context,
    UserPreferences preferences,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController();
    var query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final currentPrefs = ref.watch(preferencesProvider);
            final results = query.trim().isEmpty
                ? CountryFlagService.worldCountries
                    .where(
                      (c) => !currentPrefs.selectedCountryIds
                          .contains(c.code.toLowerCase()),
                    )
                    .take(15)
                    .toList()
                : CountryFlagService.search(query).take(15).toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(sheetCtx).bottom + 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: ((MediaQuery.sizeOf(sheetCtx).height -
                              MediaQuery.viewInsetsOf(sheetCtx).bottom) *
                          0.82)
                      .clamp(220.0, 520.0),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Agregar país de interés',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      onChanged: (val) => setSheetState(() => query = val),
                      onSubmitted: (val) async {
                        if (val.trim().isEmpty) return;
                        Navigator.pop(sheetCtx);
                        await _addCustomCountry(val);
                      },
                      decoration: InputDecoration(
                        labelText: 'País o código ISO',
                        hintText: 'ej. Colombia, Japón, España...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: results.isEmpty && query.trim().isNotEmpty
                          ? Center(
                              child: FilledButton.icon(
                                onPressed: () async {
                                  final q = query;
                                  Navigator.pop(sheetCtx);
                                  await _addCustomCountry(q);
                                },
                                icon: const Icon(Icons.add),
                                label: Text('Agregar "$query"'),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: results.length,
                              itemBuilder: (_, idx) {
                                final country = results[idx];
                                final alreadySelected = currentPrefs
                                    .selectedCountryIds
                                    .contains(country.code.toLowerCase());
                                return ListTile(
                                  selected: alreadySelected,
                                  leading: Text(
                                    country.flag,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                  title: Text(country.name),
                                  subtitle: Text(country.code),
                                  trailing: Icon(
                                    alreadySelected
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                    color: AppColors.accentFor(isDark),
                                  ),
                                  onTap: () async {
                                    if (!alreadySelected) {
                                      await _addCountryFromData(country);
                                    }
                                    if (sheetCtx.mounted) {
                                      Navigator.pop(sheetCtx);
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  void _openCompanyPickerSheet(
    BuildContext context,
    UserPreferences preferences,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController();
    var query = '';
    var isLoading = false;
    Timer? debounce;
    var suggestions = _companyLookupService.searchOffline('');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final currentPrefs = ref.watch(preferencesProvider);
            final displayList = query.trim().isEmpty
                ? currentPrefs.allCompanies
                    .where((c) => !currentPrefs.followedCompanyIds.contains(c.id))
                    .map(
                      (c) => CompanyLookupResult(
                        symbol: c.symbol ?? c.id.toUpperCase(),
                        name: c.name,
                      ),
                    )
                    .toList()
                : suggestions;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(sheetCtx).bottom + 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: ((MediaQuery.sizeOf(sheetCtx).height -
                              MediaQuery.viewInsetsOf(sheetCtx).bottom) *
                          0.82)
                      .clamp(220.0, 520.0),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Seguir empresa o ticker',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isLoading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      onChanged: (val) {
                        debounce?.cancel();
                        final trimmed = val.trim();
                        setSheetState(() {
                          query = val;
                          suggestions =
                              _companyLookupService.searchOffline(trimmed);
                          isLoading = trimmed.length >= 2;
                        });
                        if (trimmed.length >= 2) {
                          debounce = Timer(
                            const Duration(milliseconds: 350),
                            () async {
                              final live =
                                  await _companyLookupService.searchLive(trimmed);
                              if (!sheetCtx.mounted) return;
                              setSheetState(() {
                                suggestions = live;
                                isLoading = false;
                              });
                            },
                          );
                        }
                      },
                      onSubmitted: (val) async {
                        if (val.trim().isEmpty) return;
                        Navigator.pop(sheetCtx);
                        await _addCustomCompany(val);
                      },
                      decoration: InputDecoration(
                        labelText: 'Empresa o ticker',
                        hintText: 'ej. Ferrari, NVDA, TSMC...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: displayList.isEmpty && query.trim().isNotEmpty
                          ? Center(
                              child: FilledButton.icon(
                                onPressed: () async {
                                  final q = query;
                                  Navigator.pop(sheetCtx);
                                  await _addCustomCompany(q);
                                },
                                icon: const Icon(Icons.add),
                                label: Text('Seguir "$query"'),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: displayList.length,
                              itemBuilder: (_, idx) {
                                final company = displayList[idx];
                                final alreadyFollowed = currentPrefs
                                    .followedCompanyIds
                                    .any(
                                  (id) =>
                                      id.toLowerCase() ==
                                          company.symbol.toLowerCase() ||
                                      id.toLowerCase() ==
                                          company.toEntityTag().id,
                                );
                                return ListTile(
                                  selected: alreadyFollowed,
                                  leading: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryBlue
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      company.symbol,
                                      style: AppTypography.tickerStyle(
                                        isDark: isDark,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accentFor(isDark),
                                      ),
                                    ),
                                  ),
                                  title: Text(company.name),
                                  subtitle: company.exchange != null
                                      ? Text(company.exchange!)
                                      : null,
                                  trailing: Icon(
                                    alreadyFollowed
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                    color: AppColors.accentFor(isDark),
                                  ),
                                  onTap: () async {
                                    if (!alreadyFollowed) {
                                      await _addCompanyFromResult(company);
                                    }
                                    if (sheetCtx.mounted) {
                                      Navigator.pop(sheetCtx);
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      debounce?.cancel();
      controller.dispose();
    });
  }

  void _openLanguagePickerSheet(
    BuildContext context,
    UserPreferences preferences,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Idioma de lectura preferido',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                ...UserPreferences.supportedLanguages.entries.map((entry) {
                  final selected = preferences.preferredLanguage == entry.key;
                  return ListTile(
                    selected: selected,
                    title: Text(entry.value),
                    trailing: selected
                        ? Icon(Icons.check, color: AppColors.accentFor(isDark))
                        : null,
                    onTap: () async {
                      await ref
                          .read(preferencesProvider.notifier)
                          .setPreferredLanguage(entry.key);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactFilterChip({
    required String label,
    required String iconText,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return FilterChip(
      selected: isSelected,
      showCheckmark: false,
      avatar: Text(iconText, style: const TextStyle(fontSize: 14)),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected
            ? Colors.white
            : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
      ),
      backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
      selectedColor: AppColors.primaryBlue,
      side: BorderSide(
        color: isSelected
            ? AppColors.primaryBlue
            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildEmptyHint(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      ),
    );
  }
}

class _PreferenceSectionCard extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final String title;
  final String? actionLabel;
  final String? actionSemanticLabel;
  final VoidCallback? onAction;
  final Widget child;

  const _PreferenceSectionCard({
    required this.isDark,
    required this.icon,
    required this.title,
    this.actionLabel,
    this.actionSemanticLabel,
    this.onAction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.accentFor(isDark)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                Semantics(
                  button: true,
                  label: actionSemanticLabel ?? actionLabel,
                  excludeSemantics: true,
                  child: TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      actionLabel!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentFor(isDark),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MlMetricTile extends StatelessWidget {
  final bool isDark;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MlMetricTile({
    required this.isDark,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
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
