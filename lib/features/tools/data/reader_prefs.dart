import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/tools/data/opened_document.dart';

class ReaderPrefs {
  const ReaderPrefs._();

  static const _recentKey = 'readerRecentDocs';
  static const _pdfPagesKey = 'readerPdfPages';
  static const _mdFontKey = 'readerMarkdownFontSize';
  static const _maxRecent = 6;
  static const _maxPages = 40;
  static const double defaultMarkdownFont = 15.5;

  static List<OpenedDocument> recentDocuments() {
    try {
      final raw = LocalStore.setting<List<dynamic>>(_recentKey, const []);
      final out = <OpenedDocument>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final path = item['path'] as String?;
        final name = item['name'] as String?;
        final kindStr = item['kind'] as String?;
        if (path == null || path.isEmpty || name == null || name.isEmpty) {
          continue;
        }
        final kind = kindStr == 'pdf'
            ? DocumentKind.pdf
            : (kindStr == 'markdown'
                ? DocumentKind.markdown
                : OpenedDocument.detectKind(name));
        if (kind == null) continue;
        out.add(OpenedDocument(path: path, name: name, kind: kind));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static Future<void> recordRecent(OpenedDocument doc) async {
    try {
      final list = recentDocuments()
          .where((d) => d.path != doc.path)
          .toList();
      list.insert(0, doc);
      if (list.length > _maxRecent) {
        list.removeRange(_maxRecent, list.length);
      }
      await LocalStore.writeSetting(_recentKey, [
        for (final d in list)
          {'path': d.path, 'name': d.name, 'kind': d.kind.name},
      ]);
    } catch (_) {}
  }

  static Future<void> clearRecent() async {
    try {
      await LocalStore.writeSetting(_recentKey, const <Map<String, String>>[]);
    } catch (_) {}
  }

  static int pdfPage(String path) {
    try {
      final map = LocalStore.settingMap(_pdfPagesKey);
      final v = map[path];
      if (v is int && v >= 1) return v;
    } catch (_) {}
    return 1;
  }

  static Future<void> savePdfPage(String path, int page) async {
    if (path.isEmpty || page < 1) return;
    try {
      final map = LocalStore.settingMap(_pdfPagesKey);
      map.remove(path);
      map[path] = page;
      while (map.length > _maxPages) {
        map.remove(map.keys.first);
      }
      await LocalStore.writeSetting(_pdfPagesKey, map);
    } catch (_) {}
  }

  static double markdownFontSize() {
    try {
      final v = LocalStore.setting<num>(_mdFontKey, defaultMarkdownFont);
      return v.toDouble().clamp(13.0, 22.0);
    } catch (_) {
      return defaultMarkdownFont;
    }
  }

  static Future<void> saveMarkdownFontSize(double size) async {
    try {
      await LocalStore.writeSetting(_mdFontKey, size.clamp(13.0, 22.0));
    } catch (_) {}
  }
}
