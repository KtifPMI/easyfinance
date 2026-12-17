import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../components/common/app_card.dart';
import '../../components/common/screen_scaffold.dart';
import '../../components/common/screen_hint.dart';
import '../../theme/theme.dart';
import '../../utils/format.dart';
import 'data/orgs_api_repository.dart';

/// «Команда» (ТЗ 5.5, этап 1 — read-only).
///
/// Реальные владелец + дочерние пользователи приходят из `orgs.members.get`
/// (на сайте это вкладка «Пользователи» в профиле). Приглашения, роли и
/// отдельный вход участников пока не реализованы — поэтому мок-списка,
/// выдуманных ролей и кнопки «Пригласить» здесь нет.
class BusinessTeamScreen extends StatefulWidget {
  const BusinessTeamScreen({super.key});

  @override
  State<BusinessTeamScreen> createState() => _BusinessTeamScreenState();
}

class _BusinessTeamScreenState extends State<BusinessTeamScreen> {
  bool _loading = true;
  String? _errorCode;
  String? _errorText;
  TeamResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorCode = null;
      _errorText = null;
    });
    try {
      final result = await context.read<OrgsApiRepository>().getMembers();
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on OrgsException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCode = e.code;
        _errorText = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCode = 'offline';
        _errorText = e.toString();
        _loading = false;
      });
    }
  }

  String _errorMessage(BuildContext context) {
    final code = _errorCode ?? '';
    if (code == 'business_access_required') return context.tr('business.team.no_access');
    if (code == 'offline') return context.tr('business.error.offline');
    // Метод ещё не задеплоен: сервер отвечает invalid_field_method (code 40).
    if (code == 'invalid_field_method' || code == '40' || code == 'undefined_method') {
      return context.tr('business.team.server_pending');
    }
    return context.tr('business.team.load_error');
  }

  String _memberError(BuildContext context, String code, String fallback) {
    switch (code) {
      case 'member_login_invalid':
        return context.tr('business.team.err_login');
      case 'member_login_exists':
        return context.tr('business.team.err_login_exists');
      case 'member_name_invalid':
        return context.tr('business.team.err_name');
      case 'member_password_invalid':
        return context.tr('business.team.err_password');
      case 'member_not_found':
        return context.tr('business.team.err_not_found');
      case 'member_limit_reached':
        return context.tr('business.team.limit_reached');
      case 'business_access_required':
        return context.tr('business.team.no_access');
      default:
        return fallback.isNotEmpty
            ? fallback
            : context.tr('business.team.action_error');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  bool get _canInvite {
    final result = _result;
    if (result == null || !result.available) return false;
    final max = result.maxMembers;
    return max == null || result.count < max;
  }

  /// Форма добавления/изменения участника. Логин редактируется только при создании.
  Future<void> _showMemberSheet({TeamMember? member}) async {
    final loginCtrl = TextEditingController(text: member?.login ?? '');
    final nameCtrl = TextEditingController(text: member?.name ?? '');
    final passCtrl = TextEditingController();
    final repo = context.read<OrgsApiRepository>();
    bool busy = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: StatefulBuilder(
          builder: (ctx, setSheet) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(member == null
                      ? 'business.team.add_title'
                      : 'business.team.edit_title'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textFor(context)),
                ),
                const SizedBox(height: 16),
                if (member == null) ...[
                  TextField(
                    controller: loginCtrl,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: context.tr('business.team.login'),
                      hintText: context.tr('business.team.login_hint'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: context.tr('business.team.field_name'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.tr('business.team.password'),
                    hintText: context.tr(member == null
                        ? 'business.team.password_rule'
                        : 'business.team.password_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.expense)),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => Navigator.pop(ctx),
                        child: Text(context.tr('common.cancel')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setSheet(() {
                                  busy = true;
                                  error = null;
                                });
                                try {
                                  if (member == null) {
                                    await repo.createMember(
                                      login: loginCtrl.text.trim(),
                                      name: nameCtrl.text.trim(),
                                      password: passCtrl.text,
                                    );
                                  } else {
                                    await repo.updateMember(
                                      member.memberId ?? member.id,
                                      name: nameCtrl.text.trim(),
                                      password: passCtrl.text.isEmpty
                                          ? null
                                          : passCtrl.text,
                                    );
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _load();
                                  if (!mounted) return;
                                  _snack(context.tr(member == null
                                      ? 'business.team.created'
                                      : 'business.team.saved'));
                                } on OrgsException catch (e) {
                                  if (ctx.mounted) {
                                    setSheet(() {
                                      busy = false;
                                      error = _memberError(context, e.code, e.message);
                                    });
                                  }
                                }
                              },
                        child: Text(context.tr('business.team.save')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Оптимистичное переключение: при ошибке перечитываем список с сервера.
  Future<void> _toggle(TeamMember member) async {
    final id = member.memberId ?? member.id;
    final next = !member.isActive;
    final current = _result;
    if (current == null) return;
    setState(() {
      _result = TeamResult(
        members: [
          for (final m in current.members)
            if ((m.memberId ?? m.id) == id)
              m.copyWith(isActive: next)
            else
              m,
        ],
        count: current.count,
        maxMembers: current.maxMembers,
        available: current.available,
        tariffId: current.tariffId,
      );
    });
    try {
      await context.read<OrgsApiRepository>().setActive(id, next);
      await _load();
    } on OrgsException catch (e) {
      await _load();
      if (!mounted) return;
      _snack(_memberError(context, e.code, e.message));
    }
  }

  Future<void> _delete(TeamMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('business.team.delete')),
        content: Text(context.tr('business.team.delete_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('business.team.delete'),
                style: const TextStyle(color: AppColors.expense)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context
          .read<OrgsApiRepository>()
          .deleteMember(member.memberId ?? member.id);
      await _load();
      if (!mounted) return;
      _snack(context.tr('business.team.deleted'));
    } on OrgsException catch (e) {
      if (!mounted) return;
      _snack(_memberError(context, e.code, e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: context.tr('business.team'),
      scrollable: false,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'business_team_invite',
        onPressed: _canInvite
            ? () => _showMemberSheet()
            : () => _snack(context.tr('business.team.limit_reached')),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(context.tr('business.invite')),
        backgroundColor: _canInvite
            ? Theme.of(context).colorScheme.primary
            : AppColors.textSecondaryFor(context).withValues(alpha: 0.35),
        foregroundColor: _canInvite
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      ),
      actions: [
        IconButton(
          tooltip: context.tr('business.team.refresh'),
          icon: const Icon(Icons.refresh),
          onPressed: _loading ? null : _load,
        ),
      ],
      child: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 96 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          ScreenHint(
              hintId: 'business_team',
              text: context.tr('business.hint.team')),
          const SizedBox(height: 12),
          _intro(context),
          const SizedBox(height: 16),
          if (_loading)
            _loadingCard()
          else if (_errorCode != null)
            _errorCard(context)
          else
            ..._content(context),
        ],
      ),
    );
  }

  Widget _intro(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_person_outlined, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('business.team.intro'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textFor(context))),
                const SizedBox(height: 4),
                Text(context.tr('business.team.intro_caption'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondaryFor(context), height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadingCard() {
    return const AppCard(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _errorCard(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 18, color: AppColors.expense),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_errorMessage(context),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textFor(context))),
              ),
            ],
          ),
          if (_errorText != null && _errorText!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_errorText!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondaryFor(context))),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(context.tr('business.team.retry')),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final result = _result ?? const TeamResult();
    final limit = result.maxMembers;
    final counter = limit == null
        ? '${context.tr('business.team.count')}: ${result.count} · ${context.tr('business.team.unlimited')}'
        : '${context.tr('business.team.count')}: ${result.count} / $limit';
    final others = result.members.where((m) => !m.isOwner).toList();

    return <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(context.tr('business.members'),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textFor(context))),
          ),
          Text(counter,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondaryFor(context))),
        ],
      ),
      const SizedBox(height: 8),
      if (!result.available)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: AppColors.expense),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.tr('business.team.limit_reached'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondaryFor(context))),
                ),
              ],
            ),
          ),
        ),
      for (final member in result.members) _memberCard(context, member),
      if (others.isEmpty)
        AppCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(context.tr('business.team.empty'),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.textSecondaryFor(context))),
          ),
        ),
      const SizedBox(height: 12),
      _note(context),
    ];
  }

  Widget _memberCard(BuildContext context, TeamMember member) {
    final name = member.name.trim().isNotEmpty ? member.name.trim() : member.login;
    final secondary = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: AppColors.textSecondaryFor(context));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  child: Text(_initials(name),
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textFor(context))),
                      const SizedBox(height: 2),
                      Text('${context.tr('business.team.login')}: ${member.login}',
                          style: secondary),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _badge(
                    context,
                    member.isOwner
                        ? 'business.team.owner'
                        : 'business.team.member',
                    member.isOwner
                        ? AppColors.primary
                        : AppColors.textSecondaryFor(context)),
                _badge(
                    context,
                    member.isActive
                        ? 'business.team.active'
                        : 'business.team.inactive',
                    member.isActive ? AppColors.primary : AppColors.expense),
              ],
            ),
            if (member.createdAt != null) ...[
              const SizedBox(height: 10),
              Text('${context.tr('business.team.added')}: ${_dateLabel(member.createdAt!)}',
                  style: secondary),
            ],
            if (member.updatedAt != null) ...[
              const SizedBox(height: 2),
              Text('${context.tr('business.team.updated')}: ${_dateLabel(member.updatedAt!)}',
                  style: secondary),
            ],
            if (!member.isOwner) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  IconButton(
                    tooltip: context.tr('business.team.edit_title'),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    color: AppColors.textSecondaryFor(context),
                    onPressed: () => _showMemberSheet(member: member),
                  ),
                  IconButton(
                    tooltip: context.tr(member.isActive
                        ? 'business.team.inactive'
                        : 'business.team.active'),
                    icon: Icon(
                        member.isActive
                            ? Icons.toggle_on
                            : Icons.toggle_off_outlined,
                        size: 22),
                    color: member.isActive
                        ? AppColors.primary
                        : AppColors.textSecondaryFor(context),
                    onPressed: () => _toggle(member),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: context.tr('business.team.delete'),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    color: AppColors.expense,
                    onPressed: () => _delete(member),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _badge(BuildContext context, String key, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(context.tr(key),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _note(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline,
              size: 18, color: AppColors.textSecondaryFor(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.tr('business.team.note'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondaryFor(context), height: 1.4)),
          ),
        ],
      ),
    );
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.substring(0, 1).toUpperCase();
    if (parts.length == 1) return first;
    return first + parts.last.substring(0, 1).toUpperCase();
  }

  /// Сервер отдаёт `Y-m-d H:i:s`; DateTime.parse требует `T`.
  static String _dateLabel(String raw) =>
      formatDateLong(raw.replaceFirst(' ', 'T'));
}
