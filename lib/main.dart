import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'pages/login_page.dart';
import 'pages/signup_page.dart';

/// 🔔 BACKGROUND HANDLER
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  print("🔔 Background message received");
}

/// 🌐 GLOBAL TOKEN
String? globalFCMToken;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    setupFCM();
  }

  /// 🚀 FCM SETUP (FIXED & SAFE)
  Future<void> setupFCM() async {
    try {
      // 1️⃣ Request permission
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // 2️⃣ Foreground display
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 3️⃣ Get token (SAFE RETRY)
      String? token = await FirebaseMessaging.instance.getToken();

      if (token == null) {
        print("⚠️ First token null, retrying...");
        await Future.delayed(const Duration(seconds: 3));
        token = await FirebaseMessaging.instance.getToken();
      }

      globalFCMToken = token;

      print("🔥 FCM TOKEN: $globalFCMToken");

      // 4️⃣ Save token AFTER login (FIXED)
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user == null) return;

        String? freshToken = await FirebaseMessaging.instance.getToken();

        if (freshToken != null) {
          globalFCMToken = freshToken;

          await FirebaseFirestore.instance
              .collection("users")
              .doc(user.uid)
              .set({
            "fcmToken": freshToken,
          }, SetOptions(merge: true));

          print("✅ Token saved for user: ${user.uid}");
        } else {
          print("❌ Token still null after retry");
        }
      });

      // 5️⃣ Token refresh
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        globalFCMToken = newToken;

        User? user = FirebaseAuth.instance.currentUser;

        if (user != null) {
          await FirebaseFirestore.instance
              .collection("users")
              .doc(user.uid)
              .set({
            "fcmToken": newToken,
          }, SetOptions(merge: true));

          print("♻️ Token refreshed & updated");
        }
      });

      // 6️⃣ Foreground messages
      FirebaseMessaging.onMessage.listen((message) {
        print("📩 Foreground message received");

        final title = message.notification?.title ?? "Order Update";
        final body = message.notification?.body ?? "";

        print("Title: $title");
        print("Body: $body");
      });

      // 7️⃣ Notification tap (background)
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        print("🚀 Notification tapped");
      });

      // 8️⃣ App opened from terminated state
      RemoteMessage? initialMessage =
      await FirebaseMessaging.instance.getInitialMessage();

      if (initialMessage != null) {
        print("🟢 App opened via notification");
      }
    } catch (e) {
      print("❌ FCM SETUP ERROR: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OrderEase',
      theme: ThemeData(
        primarySwatch: Colors.orange,
        useMaterial3: true,
      ),
      home: const LoginPage(),
      routes: {
        '/login': (context) => const LoginPage(),
        '/signup': (context) => const SignupPage(),
      },
    );
  }
}