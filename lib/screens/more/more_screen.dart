import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../components/common/app_card.dart';
import '../../store/finance_store.dart';
import '../../components/common/screen_hint.dart';
import '../../components/common/screen_scaffold.dart';
import '../../business/business_directory_screen.dart';
import '../../business/business_mode.dart';
import '../../business/business_team_screen.dart';
import '../../theme/theme.dart';
import '../accounts/accounts_screen.dart';
import '../debug/debug_screen.dart';
import '../recommendations/recommendations_screen.dart';
import '../settings/settings_screen.dart';
import '../ai_assistant/ai_assistant_screen.dart';
import '../templates/templates_screen.dart';
import '../categories/categories_screen.dart';
import '../tags/tags_screen.dart';
import '../settings/support_screen.dart';

class MoreScreen extends StatelessWidget {
  final bool showBackButton;
  const MoreScreen({super.key, this.showBackButton = true});

  @override
  Widget build(BuildContext context) {
    final businessMode = context.watch<BusinessMode>().enabled;
    final isMultiUser = context.watch<BusinessMode>().isMultiUser;
    final currentUser = context.watch<FinanceStore>().currentUser;

    final items = <(IconData, String, Widget)>[
      (Icons.account_balance, context.tr('more.easybank'), const AccountsScreen()),
      if (businessMode) ...[
        (Icons.folder_open_outlined, context.tr('business.directory'), const BusinessDirectoryScreen()),
      ],
      if (businessMode && !isMultiUser)
        (Icons.groups_outlined, context.tr('business.team'), const BusinessTeamScreen()),
      (Icons.lightbulb_outline, context.tr('more.recommendations'), const RecommendationsScreen()),
      (Icons.smart_toy_outlined, context.tr('more.ai_assistant'), const AiAssistantScreen()),
      (Icons.description_outlined, context.tr('templates.title'), const TemplatesScreen()),
      (Icons.category_outlined, context.tr('more.categories'), const CategoriesScreen()),
      (Icons.label_outline, context.tr('more.tags'), const TagsScreen()),
      (Icons.settings_outlined, context.tr('more.settings'), const SettingsScreen()),
      if (kDebugMode) (Icons.bug_report_outlined, context.tr('more.debug'), const DebugScreen()),
      (Icons.help_outline, context.tr('more.support'), const SupportScreen()),
    ];

    return ScreenScaffold(
      title: context.tr('more.title'),
      showBackButton: showBackButton,
      child: Column(
        children: [
          if (isMultiUser)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.person_outline, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${context.tr('business.team.invited_by')}: '
                        '${currentUser?.login ?? ''}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondaryFor(context),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          businessMode
              ? ScreenHint(
                  hintId: 'business_more',
                  text: context.tr('business.hint.more'))
              : ScreenHint(hintId: 'more', text: context.tr('hints.more')),
          ...items.map((item) {
          final (icon, title, screen) = item;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.primary, size: 24),
                    const SizedBox(width: 16),
                    Expanded(child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textFor(context)))),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, color: AppColors.textSecondaryFor(context)),
                  ],
                ),
              ),
            ),
          );
          }),
        ],
      ),
    );
  }
}
