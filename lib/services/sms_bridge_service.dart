import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/router_models.dart';

/// Built-in SMS Forwarding Engine replacing Docker `zte-sms-bridge`.
/// Dispatches incoming MC801A1 SMS messages to Telegram, Bark (iOS),
/// ServerChan, PushPlus, DingTalk, Feishu, WeCom, or Custom Webhooks.
class SmsBridgeService {
  final http.Client _http = http.Client();

  bool matchesFilter(SmsMessageItem sms, SmsBridgeChannel channel) {
    final filter = channel.keywordFilter.trim();
    if (filter.isEmpty) return true;
    final terms = filter
        .split(RegExp(r'[,，\s]+'))
        .where((s) => s.isNotEmpty)
        .map((s) => s.toLowerCase());
    final haystack = '${sms.number} ${sms.content}'.toLowerCase();
    return terms.any(haystack.contains);
  }

  Future<BridgeDeliveryLog> forwardSms(
    SmsMessageItem sms,
    SmsBridgeChannel channel,
  ) async {
    final title = 'MC801A1 短信 · ${sms.number}';
    final body = '${sms.content}\n\n时间: ${sms.date}';
    final preview = sms.content.length > 42
        ? '${sms.content.substring(0, 42)}…'
        : sms.content;

    try {
      http.Response res;
      switch (channel.type) {
        case 'telegram':
          final url = Uri.parse(
            'https://api.telegram.org/bot${channel.endpoint.trim()}/sendMessage',
          );
          res = await _http
              .post(
                url,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'chat_id': channel.target.trim(),
                  'text': '📩 $title\n\n$body',
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;

        case 'bark':
          final base = channel.endpoint.trim().replaceAll(RegExp(r'/$'), '');
          final key = channel.target.trim();
          final url = Uri.parse(key.isEmpty ? '$base/push' : '$base/$key');
          res = await _http
              .post(
                url,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'title': title,
                  'body': sms.content,
                  'group': 'ZTE-MC801A1',
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;

        case 'serverchan':
          final key = channel.target.trim().isNotEmpty
              ? channel.target.trim()
              : channel.endpoint.trim();
          final url = Uri.parse('https://sctapi.ftqq.com/$key.send');
          res = await _http
              .post(url, body: {'title': title, 'desp': body})
              .timeout(const Duration(seconds: 10));
          break;

        case 'pushplus':
          final url = Uri.parse('https://www.pushplus.plus/send');
          res = await _http
              .post(
                url,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'token': channel.target.trim().isNotEmpty
                      ? channel.target.trim()
                      : channel.endpoint.trim(),
                  'title': title,
                  'content': body,
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;

        case 'dingtalk':
        case 'wecom':
          res = await _http
              .post(
                Uri.parse(channel.endpoint.trim()),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'msgtype': 'text',
                  'text': {'content': '$title\n$body'},
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;

        case 'feishu':
          res = await _http
              .post(
                Uri.parse(channel.endpoint.trim()),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'msg_type': 'text',
                  'content': {'text': '$title\n$body'},
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;

        case 'webhook':
        default:
          res = await _http
              .post(
                Uri.parse(channel.endpoint.trim()),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'source': 'zte-mc801a1-glass',
                  'id': sms.id,
                  'number': sms.number,
                  'content': sms.content,
                  'date': sms.date,
                }),
              )
              .timeout(const Duration(seconds: 10));
          break;
      }

      final ok = res.statusCode >= 200 && res.statusCode < 300;
      return BridgeDeliveryLog(
        timestamp: DateTime.now(),
        channelName: channel.name,
        smsNumber: sms.number,
        preview: preview,
        success: ok,
        detail: ok ? 'HTTP ${res.statusCode} 已送达' : 'HTTP ${res.statusCode}: ${res.body}',
      );
    } catch (e) {
      return BridgeDeliveryLog(
        timestamp: DateTime.now(),
        channelName: channel.name,
        smsNumber: sms.number,
        preview: preview,
        success: false,
        detail: '发送失败: $e',
      );
    }
  }
}
