import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart' as pdf;
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_languages.dart';
import '../../../core/constants/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../favorites/data/favorites_provider.dart';
import '../data/hymn_export_service.dart';
import '../data/recent_hymns_provider.dart';
import '../data/reading_preferences_provider.dart';
import '../domain/content_models.dart';
import '../domain/hymn_lyrics_cleaner.dart';
import '../providers/content_reader_provider.dart';
import '../providers/content_favorite_hymns_provider.dart';

class HymnReaderScreen extends ConsumerStatefulWidget {
  final String hymnId;
  final bool openedFromFavorites;

  const HymnReaderScreen({
    super.key,
    required this.hymnId,
    this.openedFromFavorites = false,
  });

  @override
  ConsumerState<HymnReaderScreen> createState() => _HymnReaderScreenState();
}

class _HymnReaderScreenState extends ConsumerState<HymnReaderScreen> {
  late String _activeHymnId;

  final GlobalKey _hymnCardKey = GlobalKey();
  final ScrollController _readerScrollController = ScrollController();

  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _activeHymnId = widget.hymnId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _recordRecentHymn(_activeHymnId);
      }
    });
  }

  void _recordRecentHymn(String hymnId) {
    ref.read(recentHymnsProvider.notifier).addRecentHymn(hymnId);
  }

  @override
  void dispose() {
    _readerScrollController.dispose();
    super.dispose();
  }

  // PREVIOUS / NEXT HYMN NAVIGATION

  void _goToHymn(HymnItem hymn) {
    if (_isExporting) return;

    setState(() {
      _activeHymnId = hymn.id;
    });

    _recordRecentHymn(hymn.id);

    if (_readerScrollController.hasClients) {
      _readerScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _buildHymnNavigation({
    required List<HymnItem> hymns,
    required int currentIndex,
    required bool isOromo,
    required ColorScheme colors,
  }) {
    final hasPrevious = currentIndex > 0;
    final hasNext = currentIndex < hymns.length - 1;

    final previousHymn = hasPrevious ? hymns[currentIndex - 1] : null;
    final nextHymn = hasNext ? hymns[currentIndex + 1] : null;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: hasPrevious ? () => _goToHymn(previousHymn!) : null,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
              label: Text(
                isOromo ? 'Kan Duraa' : 'ቀዳሚ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.primary,
                disabledForegroundColor: colors.onSurfaceVariant.withValues(
                  alpha: 0.4,
                ),
                side: BorderSide(color: colors.primary),
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: hasNext ? () => _goToHymn(nextHymn!) : null,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              label: Text(
                isOromo ? 'Kan Itti Aanu' : 'ቀጣይ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              iconAlignment: IconAlignment.end,
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                disabledBackgroundColor: colors.surfaceContainerHighest,
                disabledForegroundColor: colors.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
                elevation: 0,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // COPY LYRICS

  void _copyLyrics(String title, String lyrics, bool isOromo) {
    Clipboard.setData(ClipboardData(text: '$title\n\n$lyrics'));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isOromo ? 'Waraabbiin faarfannaa garagalfameera' : 'የመዝሙሩ ግጥም ተገልብጧል',
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // SHARE HYMN AS IMAGE

  Future<void> _shareHymnAsImage({
    required HymnItem hymn,
    required bool isOromo,
  }) async {
    if (_isExporting) return;

    setState(() => _isExporting = true);

    try {
      final renderObject = _hymnCardKey.currentContext?.findRenderObject();

      if (renderObject is! RenderRepaintBoundary) {
        throw Exception('Could not capture the hymn card.');
      }

      final ui.Image capturedImage = await renderObject.toImage(pixelRatio: 3);

      ByteData? byteData;

      try {
        byteData = await capturedImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
      } finally {
        capturedImage.dispose();
      }

      if (byteData == null) {
        throw Exception('Could not create the hymn image.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final fileName = 'BetaMezmur_${hymn.hymnNumber}.png';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOromo
                ? 'Suuraa qooduun hin danda\'amne. Irra deebi\'ii yaali.'
                : 'ምስሉን ማጋራት አልተቻለም። እንደገና ይሞክሩ።',
          ),
          duration: const Duration(seconds: 3),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  // FAVORITE

  Future<void> _toggleFavorite(HymnItem hymn) async {
    final wasAdded = await ref
        .read(favoriteHymnsProvider.notifier)
        .toggleFavorite(hymn.id);

    if (!mounted) return;

    final language = ref.read(languageProvider);
    final isOromo = language == AppLanguage.oromo;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasAdded
              ? (isOromo ? 'Favorites irratti dabalameera' : 'ወደ ተወዳጆች ታክሏል')
              : (isOromo ? 'Favorites keessaa haqameera' : 'ከተወዳጆች ተወግዷል'),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // EXPORT DROPDOWN

  Widget _downloadAction({
    required HymnItem hymn,
    required bool isOromo,
    required ColorScheme colors,
  }) {
    return PopupMenuButton<HymnExportFormat>(
      enabled: !_isExporting,
      tooltip: isOromo ? 'Kuusi' : 'አስቀምጥ',
      icon: Icon(
        _isExporting
            ? Icons.hourglass_top_rounded
            : Icons.file_download_outlined,
        size: 19,
        color: colors.primary,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
      color: colors.surfaceContainer,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: PopupMenuPosition.over,
      onSelected: (format) {
        _exportHymn(hymn: hymn, format: format, isOromo: isOromo);
      },
      itemBuilder: (context) => [
        _exportMenuItem(
          format: HymnExportFormat.png,
          label: 'PNG',
          icon: Icons.image_outlined,
          colors: colors,
        ),
        _exportMenuItem(
          format: HymnExportFormat.jpg,
          label: 'JPG',
          icon: Icons.photo_outlined,
          colors: colors,
        ),
        _exportMenuItem(
          format: HymnExportFormat.pdf,
          label: 'PDF',
          icon: Icons.picture_as_pdf_outlined,
          colors: colors,
        ),
      ],
    );
  }

  PopupMenuItem<HymnExportFormat> _exportMenuItem({
    required HymnExportFormat format,
    required String label,
    required IconData icon,
    required ColorScheme colors,
  }) {
    return PopupMenuItem(
      value: format,
      child: Row(
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // EXPORT HYMN

  Future<void> _exportHymn({
    required HymnItem hymn,
    required HymnExportFormat format,
    required bool isOromo,
  }) async {
    if (_isExporting) return;

    setState(() => _isExporting = true);

    try {
      final renderObject = _hymnCardKey.currentContext?.findRenderObject();

      if (renderObject is! RenderRepaintBoundary) {
        throw Exception('Could not capture the hymn card.');
      }

      final ui.Image capturedImage = await renderObject.toImage(pixelRatio: 3);

      ByteData? byteData;

      try {
        byteData = await capturedImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
      } finally {
        capturedImage.dispose();
      }

      if (byteData == null) {
        throw Exception('Could not create the hymn image.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final safeFileName = 'BetaMezmur_${hymn.hymnNumber}';

      late Uint8List exportBytes;

      switch (format) {
        case HymnExportFormat.png:
          exportBytes = pngBytes;
          break;

        case HymnExportFormat.jpg:
          final decodedImage = img.decodeImage(pngBytes);

          if (decodedImage == null) {
            throw Exception('Could not convert the hymn image.');
          }

          exportBytes = Uint8List.fromList(
            img.encodeJpg(decodedImage, quality: 95),
          );
          break;

        case HymnExportFormat.pdf:
          final decodedImage = img.decodeImage(pngBytes);

          if (decodedImage == null) {
            throw Exception('Could not prepare the PDF.');
          }

          final pdfDocument = pw.Document();
          final pdfImage = pw.MemoryImage(pngBytes);

          const double pixelToPoint = 0.75 / 3;

          final pageWidth = decodedImage.width * pixelToPoint;
          final pageHeight = decodedImage.height * pixelToPoint;

          pdfDocument.addPage(
            pw.Page(
              pageFormat: pdf.PdfPageFormat(
                pageWidth,
                pageHeight,
                marginAll: 0,
              ),
              build: (_) => pw.Image(
                pdfImage,
                width: pageWidth,
                height: pageHeight,
                fit: pw.BoxFit.fill,
              ),
            ),
          );

          exportBytes = Uint8List.fromList(await pdfDocument.save());
          break;
      }

      await HymnExportService.save(
        fileName: safeFileName,
        bytes: exportBytes,
        format: format,
      );

      if (!mounted) return;

      final colors = Theme.of(context).colorScheme;
      final formatName = format.name.toUpperCase();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOromo
                ? 'Faarfannaan akka $formatName kuufameera'
                : 'መዝሙሩ በ$formatName ተቀምጧል',
          ),
          duration: const Duration(seconds: 3),
          backgroundColor: colors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOromo
                ? 'Kuusuu hin dandeenye. Irra deebi\'ii yaali.'
                : 'ማስቀመጥ አልተቻለም። እንደገና ይሞክሩ።',
          ),
          duration: const Duration(seconds: 3),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(languageProvider);
    final isOromo = language == AppLanguage.oromo;

    final readingPreferences = ref.watch(readingPreferencesProvider);
    final colors = Theme.of(context).colorScheme;

    final favoriteSet = ref.watch(favoriteHymnsProvider);

    final readerAsync = ref.watch(contentReaderProvider(_activeHymnId));

    final favoriteHymnsAsync = ref.watch(contentFavoriteHymnsProvider);

    return readerAsync.when(
      loading: () => Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, stackTrace) => Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Text(
            isOromo ? 'Mezmurri hin argamne' : 'መዝሙሩ አልተገኘም',
            style: TextStyle(fontSize: 16, color: colors.onSurfaceVariant),
          ),
        ),
      ),
      data: (readerData) {
        final hymn = readerData.hymn;
        final category = readerData.category;

        final isFavorite = favoriteSet.contains(hymn.id);
        final title = isOromo ? hymn.oromoTitle : hymn.amharicTitle;
        final rawLyrics = isOromo ? hymn.oromoLyrics : hymn.amharicLyrics;
        final lyrics = cleanHymnLyrics(rawLyrics);

        final categoryName = category != null
            ? (isOromo ? category.oromoName : category.amharicName)
            : '';

        final favoriteList = favoriteHymnsAsync.value ?? <HymnItem>[];

        final sourceHymns = widget.openedFromFavorites
            ? (favoriteList.any((item) => item.id == hymn.id)
                  ? favoriteList
                  : [...favoriteList, hymn])
            : readerData.categoryHymns;

        // Show only hymns available in the selected language.
        final readerHymns = sourceHymns.where((item) {
          final selectedTitle = isOromo
              ? item.oromoTitle.trim()
              : item.amharicTitle.trim();

          final selectedLyrics = isOromo
              ? item.oromoLyrics.trim()
              : item.amharicLyrics.trim();

          return selectedTitle.isNotEmpty && selectedLyrics.isNotEmpty;
        }).toList();

        final currentIndex = readerHymns.indexWhere(
          (item) => item.id == hymn.id,
        );

        final readerTitle = widget.openedFromFavorites
            ? (isOromo ? 'Faarfannaawwan Jaallataman' : 'የተወደዱ መዝሙሮች')
            : categoryName;

        final drawerIcon = widget.openedFromFavorites
            ? Icons.favorite_rounded
            : (category?.icon ?? Icons.auto_stories_rounded);

        final drawerAccentColor = widget.openedFromFavorites
            ? Colors.red
            : (category?.accentColor ?? AppColors.primary);

        return Scaffold(
          backgroundColor: colors.surface,

          // APP BAR
          appBar: AppBar(
            backgroundColor: colors.surface,
            foregroundColor: colors.onSurface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 1,
            centerTitle: true,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              side: BorderSide(
                color: colors.outline.withValues(alpha: 0.35),
                width: 0.5,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              tooltip: isOromo ? 'Deebi\'i' : 'ተመለስ',
              onPressed: () => context.pop(),
            ),
            title: Text(
              readerTitle,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.2,
              ),
            ),
          ),

          // LEFT-SIDE HYMN LIST DRAWER
          drawer: Drawer(
            backgroundColor: colors.surface,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      border: Border(
                        bottom: BorderSide(color: colors.outline, width: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: drawerAccentColor.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            drawerIcon,
                            color: drawerAccentColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                readerTitle,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: colors.onSurface,
                                ),
                              ),
                              Text(
                                isOromo
                                    ? '${readerHymns.length} Faarfannaawwan'
                                    : '${readerHymns.length} መዝሙራት',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 22),
                          color: colors.onSurfaceVariant,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                    child: Text(
                      isOromo
                          ? 'Faarfannaa filadhuu dubbisi:'
                          : 'መዝሙር ይምረጡና ያንብቡ፡',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      itemCount: readerHymns.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final h = readerHymns[index];
                        final hTitle = isOromo ? h.oromoTitle : h.amharicTitle;
                        final isCurrent = h.id == _activeHymnId;

                        return Container(
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? colors.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: isCurrent
                                ? Border.all(color: colors.primary, width: 1.2)
                                : null,
                          ),
                          child: ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? colors.primary
                                    : colors.surfaceContainerHighest,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isCurrent
                                        ? colors.onPrimary
                                        : colors.onSurface,
                                  ),
                                ),
                              ),
                            ),
                            title: Text(
                              hTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isCurrent
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isCurrent
                                    ? colors.primary
                                    : colors.onSurface,
                              ),
                            ),
                            trailing: isCurrent
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: colors.primary,
                                    size: 18,
                                  )
                                : null,
                            onTap: () {
                              _goToHymn(h);
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // LYRICS BODY
          body: SafeArea(
            child: Column(
              children: [
                // FONT SIZE CONTROLS
                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.outline.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Builder(
                        builder: (ctx) => IconButton(
                          icon: Icon(
                            Icons.format_list_bulleted_rounded,
                            color: colors.primary,
                            size: 22,
                          ),
                          tooltip: widget.openedFromFavorites
                              ? (isOromo
                                    ? 'Faarfannaawwan Jaallataman'
                                    : 'የተወደዱ መዝሙሮች')
                              : (isOromo
                                    ? 'Faarfannaawwan Ramaddii Kanaa'
                                    : 'የዚህ ምድብ ሌሎች መዝሙራት'),
                          onPressed: () => Scaffold.of(ctx).openDrawer(),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.format_size_rounded,
                        size: 20,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),

                      // DECREASE FONT SIZE
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: readingPreferences.fontSize > 10.0
                            ? () {
                                ref
                                    .read(readingPreferencesProvider.notifier)
                                    .updateFontSize(
                                      readingPreferences.fontSize - 2,
                                    );
                              }
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: readingPreferences.fontSize > 10.0
                                ? colors.primaryContainer
                                : colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'A-',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: readingPreferences.fontSize > 10.0
                                  ? colors.primary
                                  : colors.onSurfaceVariant.withValues(
                                      alpha: 0.5,
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${readingPreferences.fontSize.toInt()}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),

                      // INCREASE FONT SIZE
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: readingPreferences.fontSize < 30.0
                            ? () {
                                ref
                                    .read(readingPreferencesProvider.notifier)
                                    .updateFontSize(
                                      readingPreferences.fontSize + 2,
                                    );
                              }
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: readingPreferences.fontSize < 30.0
                                ? colors.primaryContainer
                                : colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'A+',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: readingPreferences.fontSize < 30.0
                                  ? colors.primary
                                  : colors.onSurfaceVariant.withValues(
                                      alpha: 0.5,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // HYMN CARD AND NAVIGATION
                Expanded(
                  child: SingleChildScrollView(
                    controller: _readerScrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: colors.outline.withValues(alpha: 0.25),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow.withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // ACTIONS ON THE HYMN CARD
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isOromo
                                      ? 'Faarfannaa ${hymn.hymnNumber}'
                                      : 'መዝሙር ${hymn.hymnNumber}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              _cardAction(
                                context: context,
                                icon: isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: isFavorite ? Colors.red : colors.primary,
                                tooltip: isFavorite
                                    ? (isOromo
                                          ? 'Jaallatamtoota keessaa haqi'
                                          : 'ከተወዳጆች አስወግድ')
                                    : (isOromo
                                          ? 'Jaallatamtoota irratti dabali'
                                          : 'ወደ ተወዳጆች ጨምር'),
                                onPressed: () => _toggleFavorite(hymn),
                              ),
                              _cardAction(
                                context: context,
                                icon: Icons.copy_rounded,
                                tooltip: isOromo ? 'Garagalchi' : 'ገልብጥ',
                                onPressed: () {
                                  _copyLyrics(title, lyrics, isOromo);
                                },
                              ),
                              _cardAction(
                                context: context,
                                icon: Icons.share_outlined,
                                tooltip: isOromo ? 'Qoodi' : 'አጋራ',
                                onPressed: _isExporting
                                    ? null
                                    : () => _shareHymnAsImage(
                                        hymn: hymn,
                                        isOromo: isOromo,
                                      ),
                              ),
                              _downloadAction(
                                hymn: hymn,
                                isOromo: isOromo,
                                colors: colors,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),

                          // CAPTURED HYMN CONTENT
                          RepaintBoundary(
                            key: _hymnCardKey,
                            child: Container(
                              width: double.infinity,
                              color: colors.surfaceContainerLow,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const SizedBox(height: 5),

                                  // HYMN HEADING
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize:
                                          (readingPreferences.fontSize + 1)
                                              .clamp(15.0, 35.0)
                                              .toDouble(),
                                      fontWeight: FontWeight.bold,
                                      color: colors.onSurface,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 30,
                                        height: 1.5,
                                        color: colors.primaryContainer,
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Icon(
                                          Icons.auto_stories_rounded,
                                          size: 16,
                                          color: AppColors.gold,
                                        ),
                                      ),
                                      Container(
                                        width: 30,
                                        height: 1.5,
                                        color: colors.primaryContainer,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),

                                  // HYMN LYRICS
                                  SelectableText(
                                    lyrics,
                                    textAlign: readingPreferences.textAlignment,
                                    style: TextStyle(
                                      fontSize: readingPreferences.fontSize,
                                      fontWeight: FontWeight.w400,
                                      color: colors.onSurface,
                                      height: readingPreferences.lineSpacing,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 36),
                                  Text(
                                    hymn.authorOrTradition.trim().isEmpty
                                        ? 'BetaMezmur'
                                        : 'BetaMezmur • ${hymn.authorOrTradition}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.onSurfaceVariant,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // PREVIOUS AND NEXT BUTTONS
                          if (currentIndex >= 0)
                            _buildHymnNavigation(
                              hymns: readerHymns,
                              currentIndex: currentIndex,
                              isOromo: isOromo,
                              colors: colors,
                            ),
                        ],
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

  // REUSABLE ACTION BUTTON

  Widget _cardAction({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    final iconColor = color ?? Theme.of(context).colorScheme.onSurfaceVariant;

    return IconButton(
      icon: Icon(icon, size: 19, color: iconColor),
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
      padding: EdgeInsets.zero,
    );
  }
}
