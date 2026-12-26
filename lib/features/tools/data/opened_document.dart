enum DocumentKind { markdown, pdf }

class OpenedDocument {
  const OpenedDocument({
    required this.path,
    required this.name,
    required this.kind,
  });

  final String path;
  final String name;
  final DocumentKind kind;

  static DocumentKind? detectKind(String pathOrName) {
    final lower = pathOrName.trim().toLowerCase();
    if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
      return DocumentKind.markdown;
    }
    if (lower.endsWith('.pdf')) {
      return DocumentKind.pdf;
    }
    return null;
  }
}
