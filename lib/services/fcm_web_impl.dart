// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:js_util' as js_util;
import 'dart:html' as html;

Future<String?> getWebFcmToken(String vapidKey) async {
  final promise = js_util.callMethod(html.window, 'bodhGetFcmToken', [vapidKey]);
  final token = await js_util.promiseToFuture<String?>(promise);
  return token;
}
