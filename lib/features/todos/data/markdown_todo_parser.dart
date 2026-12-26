class MarkdownTodoItem {
  const MarkdownTodoItem({
    required this.lineIndex,
    required this.done,
    required this.text,
    required this.prefix,
  });

  final int lineIndex;
  final bool done;
  final String text;
  final String prefix;
}

class _RawLine {
  const _RawLine(this.text, this.eol);

  final String text;
  final String eol;
}

class MarkdownTodoParser {
  const MarkdownTodoParser._();

  static final RegExp _taskPattern =
      RegExp(r'^(\s*[-*+]\s+)\[([ xX])\](?:\s+(.*))?$');
  static final RegExp _fencePattern = RegExp(r'^\s*(```|~~~)');

  static String _defaultEol(String content) =>
      content.contains('\r\n') ? '\r\n' : '\n';

  static List<_RawLine> _tokenize(String content) {
    if (content.isEmpty) return <_RawLine>[];
    final out = <_RawLine>[];
    var start = 0;
    for (var i = 0; i < content.length; i++) {
      final code = content.codeUnitAt(i);
      if (code == 0x0D /* \r */ &&
          i + 1 < content.length &&
          content.codeUnitAt(i + 1) == 0x0A /* \n */) {
        out.add(_RawLine(content.substring(start, i), '\r\n'));
        i++;
        start = i + 1;
      } else if (code == 0x0A /* \n */) {
        out.add(_RawLine(content.substring(start, i), '\n'));
        start = i + 1;
      }
    }
    if (start < content.length) {
      out.add(_RawLine(content.substring(start), ''));
    }
    return out;
  }

  static String _join(List<_RawLine> lines) {
    final buf = StringBuffer();
    for (final line in lines) {
      buf
        ..write(line.text)
        ..write(line.eol);
    }
    return buf.toString();
  }

  static List<MarkdownTodoItem> parse(String content) {
    if (content.isEmpty) return const [];
    final lines = _tokenize(content);
    final items = <MarkdownTodoItem>[];
    var inFence = false;
    String fenceMarker = '';

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i].text;
      final fence = _fencePattern.firstMatch(raw);
      if (fence != null) {
        final marker = fence.group(1)!;
        if (!inFence) {
          inFence = true;
          fenceMarker = marker;
        } else if (marker == fenceMarker) {
          inFence = false;
          fenceMarker = '';
        }
        continue;
      }
      if (inFence) continue;
      final match = _taskPattern.firstMatch(raw);
      if (match == null) continue;
      final prefix = match.group(1)!;
      final mark = match.group(2)!;
      final text = (match.group(3) ?? '').trim();
      items.add(MarkdownTodoItem(
        lineIndex: i,
        done: mark == 'x' || mark == 'X',
        text: text,
        prefix: prefix,
      ));
    }
    return items;
  }

  /// Resolves the current line index of [target] in fresh [content], tolerating
  /// external line insertions/deletions above it without mutating the wrong line.
  static int? findMatchingLineIndex(String content, MarkdownTodoItem target) {
    final current = parse(content);
    for (final item in current) {
      if (item.lineIndex == target.lineIndex && item.text == target.text) {
        return item.lineIndex;
      }
    }
    for (final item in current) {
      if (item.text == target.text && item.done == target.done) {
        return item.lineIndex;
      }
    }
    for (final item in current) {
      if (item.text == target.text) {
        return item.lineIndex;
      }
    }
    return null;
  }

  static String toggleLine(String content, int lineIndex) {
    final lines = _tokenize(content);
    if (lineIndex < 0 || lineIndex >= lines.length) return content;
    final match = _taskPattern.firstMatch(lines[lineIndex].text);
    if (match == null) return content;
    final prefix = match.group(1)!;
    final wasDone = match.group(2) == 'x' || match.group(2) == 'X';
    final text = match.group(3) ?? '';
    final mark = wasDone ? ' ' : 'x';
    final updatedText =
        text.isEmpty ? '$prefix[$mark]' : '$prefix[$mark] $text';
    lines[lineIndex] = _RawLine(updatedText, lines[lineIndex].eol);
    return _join(lines);
  }

  static String appendTodo(String content, String text) {
    final cleaned = text.trim().replaceAll(RegExp(r'[\r\n]+'), ' ');
    if (cleaned.isEmpty) return content;
    final eol = _defaultEol(content);
    final newLine = '- [ ] $cleaned';
    if (content.isEmpty) return '$newLine$eol';
    if (content.endsWith('\r\n') || content.endsWith('\n')) {
      return '$content$newLine$eol';
    }
    return '$content$eol$newLine$eol';
  }

  static String editLine(String content, int lineIndex, String newText) {
    final cleaned = newText.trim().replaceAll(RegExp(r'[\r\n]+'), ' ');
    if (cleaned.isEmpty) return content;
    final lines = _tokenize(content);
    if (lineIndex < 0 || lineIndex >= lines.length) return content;
    final match = _taskPattern.firstMatch(lines[lineIndex].text);
    if (match == null) return content;
    final prefix = match.group(1)!;
    final mark = match.group(2)!;
    lines[lineIndex] = _RawLine('$prefix[$mark] $cleaned', lines[lineIndex].eol);
    return _join(lines);
  }

  static String deleteLine(String content, int lineIndex) {
    final lines = _tokenize(content);
    if (lineIndex < 0 || lineIndex >= lines.length) return content;
    lines.removeAt(lineIndex);
    return _join(lines);
  }
}
