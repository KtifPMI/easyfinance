class StoryItem {
  final int id;
  final int sort;
  final String imageUrl;
  final String? thumbnailUrl;
  final String eyebrow;
  final String title;
  final String body;
  final String ctaText;
  final String ctaType;
  final String? ctaUrl;
  final String? ctaScreen;
  final String buttonColor;
  final String buttonTextColor;
  final String? scrimColor;
  final double? scrimOpacity;
  final String imageAlt;

  StoryItem({
    required this.id,
    required this.sort,
    required this.imageUrl,
    this.thumbnailUrl,
    this.eyebrow = '',
    this.title = '',
    this.body = '',
    this.ctaText = '',
    this.ctaType = 'url',
    this.ctaUrl,
    this.ctaScreen,
    this.buttonColor = '#FFFFFF',
    this.buttonTextColor = '#0C573C',
    this.scrimColor,
    this.scrimOpacity,
    this.imageAlt = '',
  });

  factory StoryItem.fromJson(Map<String, dynamic> j) {
    return StoryItem(
      id: int.tryParse('${j['id']}') ?? 0,
      sort: int.tryParse('${j['sort']}') ?? 0,
      imageUrl: '${j['image_url'] ?? ''}',
      thumbnailUrl: j['thumbnail_url']?.toString(),
      eyebrow: '${j['eyebrow'] ?? ''}',
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      ctaText: '${j['cta_text'] ?? ''}',
      ctaType: '${j['cta_type'] ?? 'url'}',
      ctaUrl: j['cta_url']?.toString(),
      ctaScreen: j['cta_screen']?.toString(),
      buttonColor: '${j['button_color'] ?? '#FFFFFF'}',
      buttonTextColor: '${j['button_text_color'] ?? '#0C573C'}',
      scrimColor: j['scrim_color']?.toString(),
      scrimOpacity: j['scrim_opacity'] == null ? null : double.tryParse('${j['scrim_opacity']}'),
      imageAlt: '${j['image_alt'] ?? ''}',
    );
  }
}
