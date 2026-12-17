import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// One active publication. For the test release it is defined in code.
/// Later the same fields can come from an admin table/API.
class PromoAd {
  final String id;
  final bool enabled;
  final String eyebrowKey;
  final String titleKey;
  final String bodyKey;
  final String targetUrl;

  const PromoAd({
    required this.id,
    required this.enabled,
    required this.eyebrowKey,
    required this.titleKey,
    required this.bodyKey,
    required this.targetUrl,
  });

  Uri? get safeUri {
    final uri = Uri.tryParse(targetUrl);
    if (uri == null || !uri.hasScheme || uri.scheme.toLowerCase() != 'https') return null;
    final host = uri.host.toLowerCase();
    if (host != 'easyfinance.ru' && host != 'www.easyfinance.ru') return null;
    if (uri.userInfo.isNotEmpty) return null;
    return uri;
  }
}

/// Temporarily disabled. The old hard-coded banner is kept for quick rollback.
/// Set [enabled] to true to bring it back.
const PromoAd testPromoAd = PromoAd(
  id: 'ideas_portal_2026_12_l',
  enabled: false,
  eyebrowKey: 'promo.idea.eyebrow',
  titleKey: 'promo.idea.title',
  bodyKey: 'promo.idea.body',
  targetUrl: 'https://easyfinance.ru/idei.html#popup:idea',
);

class PromoStorage {
  static const _prefix = 'easyfinance_promo_dismissed_';
  static final Map<String, bool> _cache = {};

  static String _key(String profileId, String adId) => '${PromoStorage._prefix}$profileId:$adId';

  static Future<void> prewarm() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_prefix)) _cache[key] = prefs.getBool(key) ?? false;
    }
  }

  static bool isDismissed(String profileId, String adId) => _cache[_key(profileId, adId)] ?? false;

  static Future<void> dismiss(String profileId, String adId) async {
    final key = _key(profileId, adId);
    _cache[key] = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, true);
  }
}

/// Illustration rebuilt from the mock's CSS. All dimensions are in `em`
/// where 1em = 0.25cqw of the card, exactly like banner.css.
class PromoArt extends StatelessWidget {
  final double width;

  const PromoArt({super.key, required this.width});

  @override
  Widget build(BuildContext context) {
    final height = width * (186 / 168);
    double e(double em) => em * width / 168;

    Widget skewed(Widget child, {double sx = 0, double sy = 0}) {
      return Transform(
        transform: Matrix4.identity()..setEntry(0, 1, sx)..setEntry(1, 0, sy),
        alignment: Alignment.center,
        child: child,
      );
    }

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ef-shadow: larger soft ellipse so the blur is not clipped
          Positioned(
            left: e(6),
            bottom: -e(4),
            child: Transform.rotate(
              angle: 0.087,
              child: Container(
                width: e(176),
                height: e(54),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.5,
                    colors: [Color(0xBB975616), Color(0x99B47018), Color(0x00D99722)],
                    stops: const [0, 0.35, 0.78],
                  ),
                ),
              ),
            ),
          ),
          // ef-box (rotated -8deg)
          Positioned(
            left: e(4),
            top: e(0),
            child: Transform.rotate(
              angle: -0.1396,
              alignment: Alignment(0.53, 0.69),
              child: SizedBox(
                width: e(157),
                height: e(169),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // ef-box-body
                    Positioned(
                      left: e(14),
                      top: e(82),
                      child: Container(
                        width: e(123),
                        height: e(84),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(e(10)),
                            topRight: Radius.circular(e(10)),
                            bottomLeft: Radius.circular(e(17)),
                            bottomRight: Radius.circular(e(17)),
                          ),
                          boxShadow: [
                            BoxShadow(color: Color(0x61Eaffe9), offset: Offset(e(1), e(2)), blurRadius: e(3)),
                            BoxShadow(color: Color(0x75064C2A), offset: Offset(0, -e(7)), blurRadius: e(9)),
                            BoxShadow(color: Color(0x34795704), offset: Offset(0, e(6)), blurRadius: e(8)),
                          ],
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0x7D00401D), Color(0x0004552D), Color(0xFF13984D), Color(0xFF40D476)],
                            stops: [0, 0.37, 0.72, 1],
                          ),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // ef-box-body:before
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(e(13)),
                                    topRight: Radius.circular(e(11)),
                                    bottomLeft: Radius.circular(e(16)),
                                    bottomRight: Radius.circular(e(16)),
                                  ),
                                  gradient: const RadialGradient(
                                    center: Alignment(0.13, 0.14),
                                    radius: 1.1,
                                    colors: [Color(0xFF80F78A), Color(0xFF39D66E), Color(0xFF08B25C), Color(0xFF079F50)],
                                    stops: [0, 0.36, 0.75, 1],
                                  ),
                                ),
                              ),
                            ),
                            // ef-bars
                            Positioned(
                              left: e(14),
                              bottom: e(19),
                              child: Row(
                                children: [
                                  for (final h in [19.0, 36.0, 26.0])
                                    Container(
                                      width: e(10),
                                      height: e(h),
                                      margin: EdgeInsets.symmetric(horizontal: e(2.5)),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(e(6)),
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [Color(0xFFFCFFDF), Color(0xFFE0FFAB), Color(0xFFC2FF92)],
                                          stops: [0.14, 0.75, 1],
                                        ),
                                        boxShadow: [
                                          BoxShadow(color: Color(0x9E036F3D), offset: Offset(e(1), e(1.7)), blurRadius: e(1)),
                                          BoxShadow(color: Color(0x3B036B37), offset: Offset(e(2), e(3)), blurRadius: e(3)),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // ef-rim
                    Positioned(
                      left: e(8),
                      top: e(65),
                      child: Container(
                        width: e(136),
                        height: e(34),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(e(11)),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2CBB5D), Color(0xFF62EF88), Color(0xFF28C86F), Color(0xFF0FBD5E), Color(0xFF05854C), Color(0xFF00673B)],
                            stops: [0, 0.06, 0.32, 0.65, 0.77, 1],
                          ),
                          boxShadow: [
                            BoxShadow(color: Color(0x810E593E), offset: Offset(0, e(4)), blurRadius: e(4)),
                            BoxShadow(color: Color(0xABB8FD90), offset: Offset(e(1), e(1)), blurRadius: e(1.5)),
                            BoxShadow(color: Color(0x57005839), offset: Offset(0, -e(2)), blurRadius: e(1.8)),
                          ],
                        ),
                      ),
                    ),
                    // ef-lid
                    Positioned(
                      left: e(8),
                      top: e(57),
                      child: skewed(
                        Container(
                          width: e(136),
                          height: e(30),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(e(11)),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFA4FC8B), Color(0xFF5FEA7A), Color(0xFF19BE60)],
                              stops: [0.01, 0.39, 0.86],
                            ),
                            boxShadow: [
                              BoxShadow(color: Color(0xF2DDFFA5), offset: Offset(e(1), e(1.3)), blurRadius: e(2)),
                              BoxShadow(color: Color(0xBBB6FF8C), offset: Offset(0, e(0.7)), blurRadius: e(1)),
                            ],
                          ),
                        ),
                        sx: -0.192,
                      ),
                    ),
                    // ef-slot-paper: clipped sheet, partially inserted into the urn
                    Positioned(
                      left: e(21),
                      top: -e(17),
                      child: ClipRect(
                        child: SizedBox(
                          width: e(107),
                          height: e(92),
                          child: Stack(
                            clipBehavior: Clip.antiAlias,
                            children: [
                              Positioned(
                                left: e(16),
                                top: e(14),
                                child: Transform.rotate(
                                  angle: 0.297,
                                  child: Container(
                                    width: e(73),
                                    height: e(104),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(e(8)),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [Color(0xFFFFFFFF), Color(0xFFFFFEFA), Color(0xFFEDF6EC), Color(0xFFD2E8D0)],
                                        stops: [0.06, 0.42, 0.7, 0.93],
                                      ),
                                      boxShadow: [
                                        BoxShadow(color: Color(0xFFFFFFFF), offset: Offset(0, e(1.5)), blurRadius: e(2)),
                                        BoxShadow(color: Color(0xFFC6D6BA), offset: Offset(e(1.8), e(1.8)), blurRadius: e(1)),
                                        BoxShadow(color: Color(0x281D5F18), offset: Offset(e(3), e(4)), blurRadius: e(5)),
                                      ],
                                    ),
                                    child: Stack(
                                      clipBehavior: Clip.antiAlias,
                                      children: [
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          height: e(47),
                                          child: Container(
                                            decoration: const LinearGradient(
                                              begin: Alignment.bottomRight,
                                              end: Alignment.topLeft,
                                              colors: [Color(0x9C226235), Color(0x4F93E7AE), Color(0x0093E7AE)],
                                              stops: [0.31, 0.57, 0.86],
                                            ).intoDecoration(),
                                          ),
                                        ),
                                        Positioned(
                                          left: e(14),
                                          top: e(12),
                                          child: Container(
                                            width: e(45),
                                            height: e(45),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: const RadialGradient(
                                                center: Alignment(0.3, 0.16),
                                                colors: [Color(0xFF62E478), Color(0xFF22BF60), Color(0xFF089553)],
                                                stops: [0, 0.45, 1],
                                              ),
                                              boxShadow: [
                                                BoxShadow(color: Color(0xFFACFA93), offset: Offset(0, e(1)), blurRadius: e(2)),
                                                BoxShadow(color: Color(0xFF0C8B49), offset: Offset(0, -e(2)), blurRadius: e(2)),
                                                BoxShadow(color: Color(0x45075126), offset: Offset(0, e(2)), blurRadius: e(2)),
                                              ],
                                            ),
                                            child: Center(
                                              child: Text(
                                                '✓',
                                                style: TextStyle(fontSize: e(31), fontWeight: FontWeight.w700, color: Colors.white),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // ef-slot
                    Positioned(
                      left: e(24),
                      top: e(67),
                      child: skewed(
                        Container(
                          width: e(102),
                          height: e(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(e(7)),
                            gradient: const LinearGradient(colors: [Color(0xFF035635), Color(0xFF008447)]),
                            boxShadow: [
                              BoxShadow(color: Color(0xAA013E26), offset: Offset(0, e(3)), blurRadius: e(2)),
                              BoxShadow(color: Color(0x99BAFB93), offset: Offset(0, e(1.7)), blurRadius: e(1.2)),
                            ],
                          ),
                        ),
                        sx: -0.192,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // stars
          Positioned(
            left: e(0.42),
            top: e(0.82),
            child: Text('✦', style: TextStyle(fontSize: e(33), color: const Color(0xFFFFFEF0))),
          ),
          Positioned(
            right: e(0.43),
            top: -e(0.32),
            child: Text('✦', style: TextStyle(fontSize: e(20), color: const Color(0xFFE29515))),
          ),
          Positioned(
            left: e(0.07),
            bottom: e(1.11),
            child: Text('✦', style: TextStyle(fontSize: e(19), color: const Color(0xFFFFF8CE))),
          ),
          // seeds
          Positioned(
            right: e(7),
            bottom: e(62),
            child: Container(
              width: e(15),
              height: e(15),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(0.28, 0.22),
                  colors: [Color(0xFFFFFFBB), Color(0xFFFFC122), Color(0xFFF99010)],
                  stops: [0, 0.47, 0.8],
                ),
                boxShadow: [BoxShadow(color: Color(0x52F09522), offset: Offset(1, 3), blurRadius: 5)],
              ),
            ),
          ),
          Positioned(
            left: e(35),
            top: e(5),
            child: Container(
              width: e(8),
              height: e(8),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(0.28, 0.22),
                  colors: [Color(0xFFFFFFBB), Color(0xFFFFC122), Color(0xFFF99010)],
                  stops: [0, 0.47, 0.8],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _GradientDecoration on Gradient {
  BoxDecoration intoDecoration() => BoxDecoration(gradient: this);
}

class PromoBanner extends StatefulWidget {
  final PromoAd ad;
  final VoidCallback onDismiss;

  const PromoBanner({super.key, required this.ad, required this.onDismiss});

  @override
  State<PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends State<PromoBanner> {
  bool _launching = false;

  Future<void> _openLink() async {
    if (_launching) return;
    _launching = true;
    try {
      final uri = widget.ad.safeUri;
      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Balance must stay reachable even if the browser cannot be opened.
    } finally {
      if (mounted) {
        _launching = false;
        widget.onDismiss();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = w * 434 / 611;

        final kickerSize = (0.0354 * w) < 12 ? 12.0 : 0.0354 * w;
        final closeSize = (0.0354 * w) < 13 ? 13.0 : 0.0354 * w;
        final closeTop = 0.0765 * w - ((0.06 * w) < 22 ? 22.0 : 0.06 * w);
        final closeHeight = (0.12 * w) < 44 ? 44.0 : 0.12 * w;
        final headingSize = 0.0707 * w;
        final copySize = 0.0398 * w;
        final ctaHeight = (0.1225 * w) < 44 ? 44.0 : 0.1225 * w;
        final ctaSize = (0.041 * w) < 15 ? 15.0 : 0.041 * w;

        return ClipRRect(
          borderRadius: BorderRadius.circular(0.04478 * w),
          child: SizedBox(
            width: double.infinity,
            height: h,
            child: Stack(
              children: [
                // Background: radial highlight + 110deg linear gradient.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: const Alignment(-0.6, -0.8),
                        end: const Alignment(0.9, 1.0),
                        colors: const [Color(0xFFFFF7D7), Color(0xFFFFF0AC), Color(0xFFFFE279)],
                        stops: const [0.03, 0.49, 1],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.74, 0.8),
                        radius: 0.9,
                        colors: const [Color(0xFFFFCF41), Color(0x00FFDB5B)],
                        stops: const [0, 0.57],
                      ),
                    ),
                  ),
                ),
                // ef-orbit decorative rings
                Positioned(
                  right: -0.18 * w,
                  bottom: -0.13 * w,
                  child: Container(
                    width: 0.60 * w,
                    height: 0.60 * w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0x6BFFF9CF), Color(0x00FFF5B9)], stops: [0, 0.54]),
                      boxShadow: [
                        BoxShadow(color: const Color(0x1CFFF9DB), spreadRadius: 0.04 * w),
                        BoxShadow(color: const Color(0x21FFF9DB), spreadRadius: 0.086 * w),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: -0.12 * w,
                  bottom: -0.07 * w,
                  child: Container(
                    width: 0.49 * w,
                    height: 0.49 * w,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0x00FFDF62), Color(0x5EFFA71F)], stops: [0.2, 1]),
                    ),
                  ),
                ),
                // kicker
                Positioned(
                  left: 0.05 * w,
                  top: 0.0525 * w,
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 0.048 * w, color: const Color(0xFF187138)),
                      SizedBox(width: 0.0155 * w),
                      Text(
                        context.tr(widget.ad.eyebrowKey),
                        style: TextStyle(fontSize: kickerSize, fontWeight: FontWeight.w700, color: const Color(0xFF416129)),
                      ),
                    ],
                  ),
                ),
                // close
                Positioned(
                  right: 0.026 * w,
                  top: closeTop,
                  child: SizedBox(
                    height: closeHeight,
                    child: TextButton(
                      onPressed: widget.onDismiss,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.fromLTRB(0.02 * w, 0, 0.018 * w, 0),
                        minimumSize: Size(0, closeHeight),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.tr('promo.idea.close'),
                            style: TextStyle(fontSize: closeSize, fontWeight: FontWeight.w400, color: const Color(0xFF4C5028)),
                          ),
                          SizedBox(width: 0.011 * w),
                          Icon(Icons.close, size: 0.0465 * w, color: const Color(0xFF4C5028)),
                        ],
                      ),
                    ),
                  ),
                ),
                // heading
                Positioned(
                  left: 0.049 * w,
                  top: 0.139 * w,
                  child: SizedBox(
                    width: 0.52 * w,
                    child: Text(
                      context.tr(widget.ad.titleKey),
                      style: TextStyle(
                        fontSize: headingSize,
                        height: 1.025,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.0024 * w,
                        color: const Color(0xFF123629),
                      ),
                      maxLines: 3,
                    ),
                  ),
                ),
                // copy
                Positioned(
                  left: 0.051 * w,
                  top: 0.313 * w,
                  child: SizedBox(
                    width: 0.52 * w,
                    child: Text(
                      context.tr(widget.ad.bodyKey),
                      style: TextStyle(
                        fontSize: copySize,
                        height: 1.28,
                        letterSpacing: -0.0006 * w,
                        color: const Color(0xFF344433),
                      ),
                      maxLines: 3,
                    ),
                  ),
                ),
                // art
                Positioned(
                  right: -0.005 * w,
                  bottom: 0.024 * w,
                  child: IgnorePointer(child: PromoArt(width: 0.42 * w)),
                ),
                // CTA
                Positioned(
                  left: 0.051 * w,
                  bottom: 0.0515 * w,
                  child: SizedBox(
                    height: ctaHeight,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF126E35),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(horizontal: 0.06 * w),
                        minimumSize: Size(0.405 * w, ctaHeight),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(0.033 * w)),
                        elevation: 0,
                        shadowColor: Colors.transparent,
                      ),
                      onPressed: _openLink,
                      child: Text(
                        context.tr('promo.idea.button'),
                        style: TextStyle(fontSize: ctaSize, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
