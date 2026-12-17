import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/home_share_service.dart';

import '../../mezmur/data/daily_hymn_reminder_state_provider.dart';
import '../../mezmur/domain/content_models.dart';
import '../../../core/constants/app_languages.dart';
import '../../../core/constants/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../mezmur/data/recent_hymns_provider.dart';
import '../../mezmur/data/daily_hymn_provider.dart';
import '../../mezmur/providers/content_all_hymns_provider.dart';
import '../data/home_display_settings_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _selectLanguageAndGoToCategories(
    BuildContext context,
    WidgetRef ref,
    AppLanguage language,
  ) async {
    await ref.read(languageProvider.notifier).changeLanguage(language);

    if (context.mounted) {
      context.push('/categories');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    final isOromo = language == AppLanguage.oromo;

    final dailyHymnsAsync = ref.watch(dailyHymnsProvider);
    final dailyReminderState = ref.watch(dailyHymnReminderStateProvider);
    final todayKey = DailyHymnSchedule.currentLocalDateKey();
    final allHymnsAsync = ref.watch(contentAllHymnsProvider);

    final homeSettings = ref.watch(homeDisplaySettingsProvider);
    final recentHymnIds = ref.watch(recentHymnsProvider);

    final allHymns = allHymnsAsync.asData?.value ?? <HymnItem>[];

    final recentHymns =
        allHymns.where((hymn) => recentHymnIds.contains(hymn.id)).toList()
          ..sort(
            (a, b) => recentHymnIds
                .indexOf(a.id)
                .compareTo(recentHymnIds.indexOf(b.id)),
          );

    final displayedRecentHymns = recentHymns.take(5).toList();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textColor = colors.onSurface;
    final secondaryTextColor = theme.textTheme.bodyMedium?.color ?? textColor;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                size: 21,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'BetaMezmur',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: textColor,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: isOromo ? 'Filannoo dabalataa' : 'ተጨማሪ አማራጮች',
            icon: Icon(Icons.more_vert_rounded, color: textColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) async {
              switch (value) {
                case 'profile':
                  context.push('/profile');
                  break;
                case 'settings':
                  context.push('/settings');
                  break;
                case 'help':
                  context.push('/help');
                  break;
                case 'about':
                  context.push('/about');
                  break;
                case 'share':
                  final result = await HomeShareService.shareApp(isOromo: isOromo);
                  if (!result.ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(result.message ?? '')),
                    );
                  }
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'profile',
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Text(isOromo ? 'Piroofaayilii' : 'መገለጫ'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    const Icon(
                      Icons.settings_outlined,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Text(isOromo ? 'Qindaa\'ina' : 'ቅንብሮች'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'help',
                child: Row(
                  children: [
                    const Icon(
                      Icons.help_outline_rounded,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Text(isOromo ? 'Gargaarsa fi Yaada' : 'እገዛ እና አስተያየት'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'about',
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Text(isOromo ? 'Waa\'ee BetaMezmur' : 'ስለ BetaMezmur'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'share',
                child: Row(
                  children: [
                    const Icon(
                      Icons.share_outlined,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Text(isOromo ? 'App qoodi' : 'መተግበሪያውን አጋራ'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              Center(
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    size: 48,
                    color: AppColors.primary,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Center(
                child: Text(
                  'BetaMezmur',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),

              const SizedBox(height: 10),

              Center(
                child: Text(
                  isOromo
                      ? 'Faarfannaa Ortodoksii Tewaahidoo Itoophiyaa'
                      : 'የኢትዮጵያ ኦርቶዶክስ ተዋሕዶ መዝሙሮች',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: secondaryTextColor,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 38),

              Row(
                children: [
                  const Icon(
                    Icons.translate_rounded,
                    color: AppColors.primary,
                    size: 23,
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                isOromo
                    ? 'Ramaddiiwwan faarfannaa argachuuf afaan filadhu.'
                    : 'የመዝሙር ምድቦችን ለማየት ቋንቋ ይምረጡ።',
                style: TextStyle(
                  fontSize: 13,
                  color: secondaryTextColor,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 20),

              _buildLanguageCard(
                context: context,
                title: 'አማርኛ',
                subtitle: 'የአማርኛ መዝሙራት',
                icon: Icons.auto_stories_rounded,
                isActive: language == AppLanguage.amharic,
                onTap: () => _selectLanguageAndGoToCategories(
                  context,
                  ref,
                  AppLanguage.amharic,
                ),
              ),

              const SizedBox(height: 16),

              _buildLanguageCard(
                context: context,
                title: 'Afaan Oromoo',
                subtitle: 'Faarfannaa Afaan Oromoo',
                icon: Icons.menu_book_rounded,
                isActive: language == AppLanguage.oromo,
                onTap: () => _selectLanguageAndGoToCategories(
                  context,
                  ref,
                  AppLanguage.oromo,
                ),
              ),

              const SizedBox(height: 24),
              // Daily Hymns: loaded from the backend.
                            if (homeSettings.showDailyHymns)
                dailyHymnsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, stackTrace) => const SizedBox.shrink(),
                  data: (dailyHymns) {
                    if (dailyHymns == null) {
                      return const SizedBox.shrink();
                    }

                    final morningDismissed = dailyReminderState.isDismissed(
                      DailyHymnSlot.morning,
                      todayKey,
                    );
                    final eveningDismissed = dailyReminderState.isDismissed(
                      DailyHymnSlot.evening,
                      todayKey,
                    );

                    if (morningDismissed && eveningDismissed) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: AppColors.primary,
                              size: 23,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isOromo ? 'Faarfannaa Guyyaa' : 'የዕለቱ መዝሙሮች',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (!morningDismissed) ...[
                          _buildDailyHymnCard(
                            context: context,
                            ref: ref,
                            hymn: dailyHymns.morningHymn,
                            slot: DailyHymnSlot.morning,
                            isOromo: isOromo,
                            label: isOromo ? 'Faarfannaa Ganamaa' : 'የጠዋት መዝሙር',
                            time: '6:00 AM',
                            icon: Icons.wb_sunny_rounded,
                          ),
                          if (!eveningDismissed) const SizedBox(height: 12),
                        ],
                        if (!eveningDismissed)
                          _buildDailyHymnCard(
                            context: context,
                            ref: ref,
                            hymn: dailyHymns.eveningHymn,
                            slot: DailyHymnSlot.evening,
                            isOromo: isOromo,
                            label: isOromo ? 'Faarfannaa Galgalaa' : 'የማታ መዝሙር',
                            time: '6:00 PM',
                            icon: Icons.nights_stay_rounded,
                          ),
                        const SizedBox(height: 24),
                      ],
                    );
                  },
                ),

              // Recently read hymns: IDs are local user activity;
              // hymn content itself comes from the live backend.
              if (homeSettings.showRecentHymns &&
                  displayedRecentHymns.isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      color: AppColors.primary,
                      size: 23,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isOromo ? 'Dhiheenya dubbifaman' : 'በቅርቡ የተነበቡ',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...displayedRecentHymns.map((hymn) {
                  final hymnTitle = isOromo
                      ? hymn.oromoTitle
                      : hymn.amharicTitle;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colors.primaryContainer,
                          child: Text(
                            '${hymn.hymnNumber}',
                            style: TextStyle(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          hymnTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        trailing: Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        onTap: () {
                          context.push('/hymn/${hymn.id}');
                        },
                      ),
                    ),
                  );
                }),
              ],

              const SizedBox(height: 24),

              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.primary,
                      size: 17,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isOromo
                          ? 'Afaan filatame: Afaan Oromoo'
                          : 'የተመረጠው ቋንቋ፡ አማርኛ',
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryTextColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),


              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyHymnCard({
    required BuildContext context,
    required WidgetRef ref,
    required HymnItem hymn,
    required DailyHymnSlot slot,
    required bool isOromo,
    required String label,
    required String time,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        visualDensity: const VisualDensity(vertical: -1),
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(icon, color: colors.onPrimaryContainer, size: 21),
        ),
        title: Text(
          isOromo ? hymn.oromoTitle : hymn.amharicTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '$label • ${isOromo ? 'Faarfannaa' : 'መዝሙር'} ${hymn.hymnNumber} • $time',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios_rounded,
          size: 16,
          color: colors.primary,
        ),
        onTap: () async {
          await ref
              .read(dailyHymnReminderStateProvider.notifier)
              .markDismissed(slot: slot);
          if (!context.mounted) return;
          context.push('/hymn/${hymn.id}');
        },
      ),
    );
  }
  Widget _buildLanguageCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final cardColor = isActive ? colors.primaryContainer : colors.surface;

    final cardTextColor = isActive
        ? colors.onPrimaryContainer
        : colors.onSurface;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive ? colors.primary : colors.outline,
          width: isActive ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isActive ? 0.12 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: isActive ? colors.surface : colors.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    icon,
                    color: isActive
                        ? colors.primary
                        : colors.onPrimaryContainer,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: cardTextColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: isActive
                              ? colors.onPrimaryContainer
                              : theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isActive
                      ? Icons.check_circle_rounded
                      : Icons.arrow_forward_ios_rounded,
                  color: colors.primary,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
