import 'package:http/http.dart' as http;
import 'dart:convert';

class OrderService {
  static const String baseUrl =
      "https://orderease-backend-1.onrender.com";

  /// 🚀 Send order completed notification
  static Future<void> sendOrderNotification(
      String userId,
      String orderId,
      ) async {
    final url = Uri.parse("$baseUrl/order-completed");

    try {
      print("📤 Sending request to: $url");
      print("📦 Body: userId=$userId, orderId=$orderId");

      final response = await http
          .post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
        body: jsonEncode({
          "userId": userId,
          "orderId": orderId,
        }),
      )
          .timeout(const Duration(seconds: 15));

      print("📊 STATUS CODE: ${response.statusCode}");
      print("📩 RESPONSE BODY: ${response.body}");

      // ✅ SUCCESS
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        print("✅ SUCCESS MESSAGE: ${data['message'] ?? response.body}");
      }

      // ❌ CLIENT ERROR
      else if (response.statusCode == 400) {
        print("⚠️ BAD REQUEST");
      }

      // ❌ NOT FOUND
      else if (response.statusCode == 404) {
        print("⚠️ USER / TOKEN NOT FOUND");
      }

      // ❌ SERVER ERROR
      else if (response.statusCode >= 500) {
        print("🔥 SERVER ERROR");
      }

      // ❌ OTHER STATUS
      else {
        print("❌ UNKNOWN ERROR");
      }
    } catch (e) {
      print("❌ NETWORK / TIMEOUT ERROR: $e");
    }
  }
}