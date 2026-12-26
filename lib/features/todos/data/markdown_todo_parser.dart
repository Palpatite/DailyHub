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

class MarkdownTodoParser {
  const MarkdownTodoParser._();

  static final RegExp _taskPattern =
      RegExp(r'^(\s*[-*+]\s+)\[([ xX])\](?:\s+(.*))?$');

  static String _eolOf(String content) =>
      content.contains('\r\n') ? '\r\n' : '\n';

  static List<String> _splitLines(String content, String eol) {
    if (content.isEmpty) return <String>[];
    final normalized = eol == '\r\n' ? content.replaceAll('\r\n', '\n') : content;
    return normalized.split('\n');
  }

  static List<MarkdownTodoItem> parse(String content) {
    if (content.isEmpty) return const [];
    final eol = _eolOf(content);
    final lines = _splitLines(content, eol);
    final items = <MarkdownTodoItem>[];
    for (var i = 0; i < lines.length; i++) {
      final match = _taskPattern.firstMatch(lines[i]);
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

  static String toggleLine(String content, int lineIndex) {
    final eol = _eolOf(content);
    final lines = _splitLines(content, eol);
    if (lineIndex < 0 || lineIndex >= lines.length) return content;
    final match = _taskPattern.firstMatch(lines[lineIndex]);
    if (match == null) return content;
    final prefix = match.group(1)!;
    final wasDone = match.group(2) == 'x' || match.group(2) == 'X';
    final text = match.group(3) ?? '';
    final mark = wasDone ? ' ' : 'x';
    lines[lineIndex] = text.isEmpty ? '$prefix[$mark]' : '$prefix[$mark] $text';
    return lines.join(eol);
  }

  static String appendTodo(String content, String text) {
    final cleaned = text.trim().replaceAll(RegExp(r'[\r\n]+'), ' ');
    if (cleaned.isEmpty) return content;
    final eol = _eolOf(content);
    final newLine = '- [ ] $cleaned';
    if (content.isEmpty) return '$newLine$eol';
    if (content.endsWith(eol)) {
      return '$content$newLine$eol';
    }
    return '$content$eol$newLine$eol';
  }

  static String deleteLine(String content, int lineIndex) {
    final eol = _eolOf(content);
    final hasTrailing = content.endsWith(eol);
    final lines = _splitLines(content, eol);
    if (lineIndex < 0 || lineIndex >= lines.length) return content;
    // If trailing newline created a trailing empty string element, keep it intact.
    if (hasTrailing && lineIndex == lines.length - 1 && lines.last.isEmpty) {
      return content;
    }
    lines.removeAt(lineIndex);
    if (lines.isEmpty) return '';
    return lines.join(eol);
  }
}
