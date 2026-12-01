// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

void replaceBrowserUrl(String url) {
  html.window.history.replaceState(null, '', url);
}

void openUrlInNewTab(String url) {
  html.window.open(url, '_blank');
}

void openRouteInNewTab(String path) {
  try {
    final currentUri = Uri.parse(html.window.location.href);
    final baseUrl = currentUri.toString().split('#').first;
    final newUrl = '$baseUrl#$path';

    final isMac =
        html.window.navigator.platform?.toUpperCase().contains('MAC') ?? false;

    final anchor = html.AnchorElement(href: newUrl)
      ..target = '_blank'
      ..style.display = 'none';

    html.document.body?.append(anchor);

    final mouseEvent = html.MouseEvent(
      'click',
      canBubble: true,
      cancelable: true,
      view: html.window,
      ctrlKey: !isMac,
      metaKey: isMac,
    );

    anchor.dispatchEvent(mouseEvent);
    anchor.remove();

    if (isMac) {
      html.window.open(newUrl, '_blank');
    }
  } catch (e) {
    html.window.open('#$path', '_blank');
  }
}
