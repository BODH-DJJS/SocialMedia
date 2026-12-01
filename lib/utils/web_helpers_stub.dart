import 'package:url_launcher/url_launcher.dart';

void replaceBrowserUrl(String url) {
  // No-op on non-web platforms
}

Future<void> openUrlInNewTab(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

void openRouteInNewTab(String path) {
  // No-op on non-web platforms
}
