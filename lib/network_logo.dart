import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

/// Checks SVG responses before passing them to the picture widget. Some crest
/// servers return an HTML error page with a successful HTTP status.
class NetworkLogo extends StatefulWidget {
  final String? url;
  final Widget fallback;
  final http.Client? client;

  const NetworkLogo({super.key, this.url, required this.fallback, this.client});

  @override
  State<NetworkLogo> createState() => _NetworkLogoState();
}

class _NetworkLogoState extends State<NetworkLogo> {
  Future<String?>? svg;

  @override
  void initState() {
    super.initState();
    prepare();
  }

  @override
  void didUpdateWidget(NetworkLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.client != widget.client) {
      prepare();
    }
  }

  void prepare() {
    final uri = Uri.tryParse(widget.url ?? '');
    svg = uri != null && uri.path.toLowerCase().endsWith('.svg')
        ? loadSvg(uri)
        : null;
  }

  Future<String?> loadSvg(Uri uri) async {
    if (uri.scheme != 'https' || uri.host.isEmpty) return null;
    final client = widget.client ?? http.Client();
    try {
      final response = await client
          .get(uri)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final source = utf8.decode(response.bodyBytes);
      final root = source
          .replaceFirst(RegExp(r'^\uFEFF'), '')
          .trimLeft()
          .replaceFirst(RegExp(r'^<\?xml[\s\S]*?\?>\s*'), '')
          .replaceFirst(RegExp(r'^(?:<!--[\s\S]*?-->\s*)+'), '')
          .replaceFirst(
            RegExp(r'^<!DOCTYPE[\s\S]*?>\s*', caseSensitive: false),
            '',
          );
      if (!RegExp(r'^<svg(?:\s|>)', caseSensitive: false).hasMatch(root)) {
        return null;
      }
      // Compilation errors are handled here, before the widget's asynchronous
      // picture loader can emit an unhandled parser exception.
      await SvgStringLoader(source).loadBytes(null);
      return source;
    } catch (_) {
      return null;
    } finally {
      if (widget.client == null) client.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(widget.url ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return widget.fallback;
    }
    if (svg != null) {
      return FutureBuilder<String?>(
        future: svg,
        builder: (context, snapshot) => snapshot.data == null
            ? widget.fallback
            : SvgPicture.string(
                snapshot.data!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => widget.fallback,
              ),
      );
    }
    return Image.network(
      widget.url!,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => widget.fallback,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : widget.fallback,
    );
  }
}
