import 'dart:typed_data';

enum DocumentKind { markdown, pdf }

DocumentKind? detectDocumentKind(String pathOrName) {
  final lower = pathOrName.trim().toLowerCase();
  if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
    return DocumentKind.markdown;
  }
  if (lower.endsWith('.pdf')) {
    return DocumentKind.pdf;
  }
  return null;
}

class OpenedDocument {
  const OpenedDocument({
    required this.name,
    required this.kind,
    this.localPath,
    this.bytes,
    this.markdownText,
  });

  final String name;
  final DocumentKind kind;
  final String? localPath;
  final Uint8List? bytes;
  final String? markdownText;
}
