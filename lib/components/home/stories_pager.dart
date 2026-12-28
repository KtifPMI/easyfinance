import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../main.dart' show appNavigatorKey;
import '../../navigation/app_router.dart';
import '../../models/story_item.dart';
import '../../services/api_client.dart';
import '../../services/stories_service.dart';

/// Горизонтальный пейджер новостных историй вместо карточки баланса.
/// Листание по кругу, крестик статичный поверх PageView,
/// кнопка слева, перезагрузка при смене языка.
class StoriesPager extends StatefulWidget {
  final Widget fallback;
  final ApiClient apiClient;

  const StoriesPager({
    super.key,
    required this.fallback,
    required this.apiClient,
  });

  @override
  State<StoriesPager> createState() => _StoriesPagerState();
}

class _StoriesPagerState extends State<StoriesPager> {
  static const int _virtualPages = 100000;
  static const int _middlePage = 50000;

  late final StoriesService _service = StoriesService(widget.apiClient);
  final _pageCtrl = PageController(initialPage: _middlePage);
  List<StoryItem> _items = const [];
  bool _loaded = false;
  bool _dismissed = false;
  int _index = 0;
  String? _loadedLocale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).languageCode;
    if (_loadedLocale != locale) {
      _loadedLocale = locale;
      _load(locale);
    }
  }

  Future<void> _load(String locale) async {
    final items = await _service.getStories(locale);
    if (!mounted || _loadedLocale != locale) return;
    setState(() {
      _items = items;
      _loaded = true;
      _index = 0;
    });
    if (items.isNotEmpty) {
      if (items.length > 1) _pageCtrl.jumpToPage(_middlePage);
      _service.view(items.first.id, locale);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Color _color(String hex, Color fallback) {
    final s = hex.replaceAll('#', '');
    if (s.length != 6) return fallback;
    final v = int.tryParse('FF$s', radix: 16);
    return v == null ? fallback : Color(v);
  }

  static const Map<String, String> _screenRoutes = {
    'main': AppRouter.main,
    'operations': AppRouter.operations,
    'plan': AppRouter.plan,
    'calendar': AppRouter.calendar,
    'reports': AppRouter.reports,
    'accounts': AppRouter.accounts,
    'settings': AppRouter.settings,
    'recommendations': AppRouter.recommendations,
    'ai_assistant': AppRouter.aiAssistant,
    'add_operation': AppRouter.addOperation,
    'scan_receipt': AppRouter.scanReceipt,
    'add_planned_payment': AppRouter.addPlannedPayment,
  };

  Future<void> _open(StoryItem item, String locale) async {
    _service.click(item.id, locale);
    if (item.ctaType == 'screen') {
      final route = _screenRoutes[item.ctaScreen];
      if (route == null || appNavigatorKey.currentState == null) return;
      if (AppRouter.tabIndexes.containsKey(route)) {
        appNavigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
      } else {
        appNavigatorKey.currentState!.pushNamed(route);
      }
      return;
    }
    final uri = Uri.tryParse(item.ctaUrl ?? '');
    if (uri != null && uri.hasScheme && uri.scheme == 'https' &&
        (uri.host == 'easyfinance.ru' || uri.host == 'www.easyfinance.ru')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || (_loaded && _items.isEmpty)) return widget.fallback;
    if (!_loaded) return const SizedBox(height: 210);

    final locale = Localizations.localeOf(context).languageCode;
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final cycle = _items.length > 1;

    return LayoutBuilder(builder: (context, constraints) {
      final maxW = landscape ? 320.0 : constraints.maxWidth;
      final h = maxW / 1.5;
      return Center(
        child: SizedBox(
          width: maxW,
          child: Column(
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: h,
                    child: PageView.builder(
                      controller: _pageCtrl,
                      itemCount: cycle ? _virtualPages : _items.length,
                      onPageChanged: (i) {
                        final idx = cycle ? i % _items.length : i;
                        setState(() => _index = idx);
                        _service.view(_items[idx].id, locale);
                      },
                      itemBuilder: (_, i) => _card(_items[cycle ? i % _items.length : i], locale),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 14,
                    child: GestureDetector(
                      onTap: () => setState(() => _dismissed = true),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                        child: const Icon(Icons.close, color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _items.length; i++) ...[
                    Container(
                      width: i == _index ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == _index ? const Color(0xFF157A5B) : const Color(0x33000000),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _card(StoryItem item, String locale) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: const Color(0xFF0E5C45),
              child: Image.network(
                item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF157A5B)),
              ),
            ),
            if (item.scrimOpacity != null && item.scrimOpacity! > 0)
              ColoredBox(
                color: _color(item.scrimColor ?? '#000000', Colors.black)
                    .withValues(alpha: item.scrimOpacity!.clamp(0.0, 1.0)),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: GestureDetector(
                    onTap: () => _open(item, locale),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                      decoration: BoxDecoration(
                        color: _color(item.buttonColor, Colors.white),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        item.ctaText.isEmpty ? 'Подробнее' : item.ctaText,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _color(item.buttonTextColor, const Color(0xFF0C573C)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
