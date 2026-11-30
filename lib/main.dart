import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';

// ================= PERMANENT OWNER & BRAND CONFIG =================
const String ADMIN_MOBILE = "7050964146";
const String ADMIN_PASS = "Mdsamiulla@932";
const String DEFAULT_ADMIN_PIN = "MD3613";
const String DEFAULT_YT_URL =
    "https://youtube.com/channel/UCH5h8ark4Ue6FTEf6Ou-iRw?si=HeyLTPcj8X757t5z";
const String DEFAULT_TG_URL = "https://t.me/studyManchofficial";

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  runApp(const StudyManchApp());
}

class StudyManchApp extends StatelessWidget {
  const StudyManchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Studyमंच',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A2540),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0A2540),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
      ),
      home: const SplashGate(),
    );
  }
}

// ================= DEVICE ID HELPER =================
Future<String> getUniqueDeviceId() async {
  final deviceInfo = DeviceInfoPlugin();
  try {
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      return "${info.brand}_${info.model}_${info.id}";
    }
  } catch (_) {}
  return "ANDROID_DEVICE_DEFAULT";
}

// ================= PUSH NOTIFICATION SETUP =================
Future<void> initPushNotifications() async {
  try {
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission(alert: true, badge: true, sound: true);
    await fcm.subscribeToTopic("all_students");
  } catch (_) {}
}

// ================= SPLASH & SESSION GATE =================
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await initPushNotifications();
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    final mobile = prefs.getString('logged_mobile');
    final name = prefs.getString('logged_name');
    final isAdmin = prefs.getBool('is_admin') ?? false;

    if (!mounted) return;
    if (mobile != null && mobile.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: name ?? "छात्र",
            isAdmin: isAdmin,
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2540),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/logo.png', width: 120, height: 120),
            ),
            const SizedBox(height: 18),
            const Text(
              "Studyमंच",
              style: TextStyle(
                color: Colors.amber,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "BPSC TRE • Bihar D.El.Ed • CTET • Live Test Portal",
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: Colors.amber),
          ],
        ),
      ),
    );
  }
}

// ================= LOGIN SCREEN + FORGOT PASSWORD (6-DIGIT OTP) =================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobileCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  Future<void> _login() async {
    final mobile = _mobileCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (mobile.length != 10 || pass.isEmpty) {
      _msg("कृपया 10 अंकों का मोबाइल नंबर और पासवर्ड डालें");
      return;
    }

    setState(() => _loading = true);
    try {
      String activeAdminPass = ADMIN_PASS;
      try {
        final cfgDoc = await FirebaseFirestore.instance
            .collection('settings')
            .doc('app_config')
            .get();
        if (cfgDoc.exists) {
          final cfgPass = (cfgDoc.data()?['adminPass'] ?? '').toString().trim();
          if (cfgPass.isNotEmpty) activeAdminPass = cfgPass;
        }
      } catch (_) {}

      if (mobile == ADMIN_MOBILE && pass == activeAdminPass) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('logged_mobile', mobile);
        await prefs.setString('logged_name', "Md Samiulla");
        await prefs.setBool('is_admin', true);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeDashboard(
              userMobile: mobile,
              userName: "Md Samiulla",
              isAdmin: true,
            ),
          ),
        );
        return;
      }

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(mobile)
          .get();

      if (!doc.exists) {
        _msg("यह नंबर रजिस्टर नहीं है। नीचे 'नया खाता बनाएं' पर टैप करें।");
        return;
      }

      final data = doc.data()!;
      if ((data['isBlocked'] ?? false) == true) {
        _msg("🚫 आपका अकाउंट Admin द्वारा ब्लॉक कर दिया गया है।");
        return;
      }

      if (data['password'] != pass) {
        _msg("गलत पासवर्ड! या नीचे 'Forgot Password' से नया पासवर्ड बनाएं।");
        return;
      }

      final currentDevice = await getUniqueDeviceId();
      final savedDevice = (data['deviceId'] ?? '').toString();
      if (savedDevice.isNotEmpty && savedDevice != currentDevice) {
        _msg(
            "सुरक्षा लॉक: यह अकाउंट दूसरे फोन में लॉगिन है। फोन बदलने पर Admin से संपर्क करें।");
        return;
      }

      if (savedDevice.isEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(mobile)
            .update({'deviceId': currentDevice});
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logged_mobile', mobile);
      await prefs.setString('logged_name', data['name'] ?? 'छात्र');
      await prefs.setBool('is_admin', false);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: data['name'] ?? 'छात्र',
            isAdmin: false,
          ),
        ),
      );
    } catch (e) {
      _msg("लॉगिन त्रुटि: इंटरनेट जांचें ($e)");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2540),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset('assets/logo.png',
                          width: 85, height: 85),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "Studyमंच में स्वागत है",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A2540),
                      ),
                    ),
                    const Text(
                      "लॉगिन करें और अपनी तैयारी शुरू करें",
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _mobileCtrl,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: "10 अंकों का मोबाइल नंबर",
                        prefixIcon: Icon(Icons.phone_android),
                        border: OutlineInputBorder(),
                        counterText: "",
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: "पासवर्ड",
                        prefixIcon: const Icon(Icons.lock),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ForgotPasswordScreen()),
                          );
                        },
                        child: const Text(
                          "Forgot Password?",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0A2540),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2540),
                          foregroundColor: Colors.amber,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Colors.amber)
                            : const Text("लॉगिन करें",
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RegisterScreen()),
                        );
                      },
                      icon: const Icon(Icons.person_add,
                          color: Color(0xFF0A2540)),
                      label: const Text(
                        "नया छात्र? यहाँ नया खाता बनाएं (Register)",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A2540),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ================= FORGOT PASSWORD WITH 6-DIGIT VERIFICATION CODE =================
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _mobileCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  String? _generatedCode;
  bool _codeSent = false;
  bool _busy = false;

  Future<void> _sendVerificationCode() async {
    final mob = _mobileCtrl.text.trim();
    if (mob.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("सही 10 अंकों का रजिस्टर्ड नंबर डालें")),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(mob).get();
      if (!doc.exists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("यह नंबर रजिस्टर नहीं है।")),
          );
        }
        return;
      }

      final code = (100000 + Random().nextInt(900000)).toString();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(mob)
          .update({'resetOtp': code});

      // Also log in help_chats so Admin / Telegram / WhatsApp support can verify instantly
      await FirebaseFirestore.instance.collection('help_chats').add({
        'senderMobile': mob,
        'senderName': doc.data()?['name'] ?? 'Student',
        'message': "🔐 Password Reset OTP Request ($mob): Code $code",
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() {
        _generatedCode = code;
        _codeSent = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("त्रुटि: $e")));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyAndReset() async {
    final mob = _mobileCtrl.text.trim();
    final enteredOtp = _otpCtrl.text.trim();
    final newPass = _newPassCtrl.text.trim();

    if (enteredOtp != _generatedCode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("❌ 6 अंकों का सत्यापन कोड गलत है!")),
      );
      return;
    }
    if (newPass.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("नया पासवर्ड कम से कम 4 अक्षर का रखें")),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(mob).update({
        'password': newPass,
        'resetOtp': '',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("✅ पासवर्ड बदल गया! अब नए पासवर्ड से लॉगिन करें।")),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("त्रुटि: $e")));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openTelegramBot() async {
    try {
      await launchUrl(Uri.parse(DEFAULT_TG_URL),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Forgot Password (OTP सत्यापन)")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "अपना रजिस्टर्ड मोबाइल नंबर दर्ज करें:",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: "10 अंकों का मोबाइल नंबर",
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                    counterText: "",
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: _busy ? null : _sendVerificationCode,
                    icon: const Icon(Icons.verified_user),
                    label: const Text("6-अंकों का सत्यापन कोड भेजें"),
                  ),
                ),
                if (_codeSent) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade800),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "आपका 6-अंकों का सत्यापन कोड: $_generatedCode",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF0A2540),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "आधिकारिक अपडेट व सपोर्ट के लिए नीचे Telegram से भी जुड़ें:",
                          style: TextStyle(fontSize: 12),
                        ),
                        TextButton.icon(
                          onPressed: _openTelegramBot,
                          icon: const Icon(Icons.telegram, color: Colors.blue),
                          label: const Text("Studyमंच Telegram खोलें"),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: "6 अंकों का कोड दर्ज करें *",
                      border: OutlineInputBorder(),
                      counterText: "",
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPassCtrl,
                    decoration: const InputDecoration(
                      labelText: "नया पासवर्ड बनाएं *",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _busy ? null : _verifyAndReset,
                      child: const Text("सत्यापित करें और नया पासवर्ड सेव करें",
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================= STUDENT REGISTRATION SCREEN =================
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _examGoal = "BPSC TRE-4.0";
  bool _saving = false;

  Future<void> _register() async {
    final name = _nameCtrl.text.trim();
    final mobile = _mobileCtrl.text.trim();
    final district = _districtCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (name.isEmpty || mobile.length != 10 || pass.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text("कृपया नाम, 10 अंकों का मोबाइल नंबर और पासवर्ड भरें")),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final docRef =
          FirebaseFirestore.instance.collection('users').doc(mobile);
      final existing = await docRef.get();
      if (existing.exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("यह नंबर पहले से रजिस्टर है। कृपया लॉगिन करें।")),
        );
        return;
      }

      final deviceId = await getUniqueDeviceId();
      await docRef.set({
        'name': name,
        'mobile': mobile,
        'district': district.isEmpty ? 'बिहार' : district,
        'examGoal': _examGoal,
        'password': pass,
        'deviceId': deviceId,
        'isBlocked': false,
        'unlockedFolders': <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logged_mobile', mobile);
      await prefs.setString('logged_name', name);
      await prefs.setBool('is_admin', false);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: name,
            isAdmin: false,
          ),
        ),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("रजिस्ट्रेशन त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("नया छात्र रजिस्ट्रेशन")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: "छात्र का पूरा नाम *",
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: "10 अंकों का मोबाइल नंबर *",
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                    counterText: "",
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _districtCtrl,
                  decoration: const InputDecoration(
                    labelText: "ज़िला / शहर",
                    prefixIcon: Icon(Icons.location_on),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _examGoal,
                  decoration: const InputDecoration(
                    labelText: "तैयारी का लक्ष्य",
                    prefixIcon: Icon(Icons.school),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: "BPSC TRE-4.0", child: Text("BPSC TRE-4.0")),
                    DropdownMenuItem(
                        value: "Bihar D.El.Ed", child: Text("Bihar D.El.Ed")),
                    DropdownMenuItem(value: "CTET", child: Text("CTET")),
                    DropdownMenuItem(
                        value: "Bihar SCERT / BTBC",
                        child: Text("Bihar SCERT / BTBC")),
                    DropdownMenuItem(
                        value: "Other Competitive Exam",
                        child: Text("Other Competitive Exam")),
                  ],
                  onChanged: (v) => setState(() => _examGoal = v!),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _passCtrl,
                  decoration: const InputDecoration(
                    labelText: "नया पासवर्ड बनाएं *",
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: _saving ? null : _register,
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.amber)
                        : const Text("रजिस्टर करें और आगे बढ़ें",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================= HELPER: CHECK FOLDER UNLOCK & EXPIRY =================
bool isFolderUnlockedForUser({
  required bool isAdmin,
  required String folderId,
  required int price,
  required Map<String, dynamic> unlockedFoldersMap,
}) {
  if (isAdmin) return true;
  if (price <= 0) return true;
  final raw = unlockedFoldersMap[folderId];
  if (raw == null) return false;
  if (raw is Timestamp) {
    return raw.toDate().isAfter(DateTime.now());
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw).isAfter(DateTime.now());
  }
  if (raw is String) {
    final dt = DateTime.tryParse(raw);
    if (dt != null) return dt.isAfter(DateTime.now());
  }
  return false;
}

// ================= MAIN DASHBOARD (3 BOTTOM TABS + SINGLE 3-LINE PROFILE DRAWER) =================
class HomeDashboard extends StatefulWidget {
  final String userMobile;
  final String userName;
  final bool isAdmin;

  const HomeDashboard({
    super.key,
    required this.userMobile,
    required this.userName,
    required this.isAdmin,
  });

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int _tabIndex = 0; // 0: Home, 1: My Courses, 2: New Courses
  late String _currentName;
  String _ytUrl = DEFAULT_YT_URL;
  String _tgUrl = DEFAULT_TG_URL;
  String _adminPin = DEFAULT_ADMIN_PIN;
  bool _maintenanceMode = false;
  String _maintenanceMsg = "ऐप में नया कंटेंट अपडेट हो रहा है। कृपया थोड़ी देर बाद खोलें।";
  Map<String, dynamic> _unlockedFolders = {};
  int _secretTapCount = 0;
  Timer? _secretTapTimer;

  @override
  void initState() {
    super.initState();
    _currentName = widget.userName;
    _listenConfig();
    if (!widget.isAdmin) {
      _listenStudentAccount();
    }
    _listenForegroundPush();
  }

  void _listenForegroundPush() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (!mounted) return;
      final title = message.notification?.title ?? "Studyमंच अपडेट";
      final body = message.notification?.body ?? "";
      if (body.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF0A2540),
            duration: const Duration(seconds: 5),
            content: Text("🔔 $title: $body",
                style: const TextStyle(color: Colors.amber)),
          ),
        );
      }
    });
  }

  void _listenConfig() {
    FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .snapshots()
        .listen((snap) {
      if (!mounted || !snap.exists) return;
      final d = snap.data() as Map<String, dynamic>;
      setState(() {
        final yt = (d['ytUrl'] ?? '').toString().trim();
        final tg = (d['tgUrl'] ?? '').toString().trim();
        final pin = (d['adminPin'] ?? '').toString().trim();
        if (yt.isNotEmpty) _ytUrl = yt;
        if (tg.isNotEmpty) _tgUrl = tg;
        if (pin.isNotEmpty) _adminPin = pin;
        _maintenanceMode = (d['maintenanceMode'] ?? false) == true;
        final mMsg = (d['maintenanceMsg'] ?? '').toString().trim();
        if (mMsg.isNotEmpty) _maintenanceMsg = mMsg;
      });
    });
  }

  void _listenStudentAccount() {
    FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userMobile)
        .snapshots()
        .listen((snap) async {
      if (!mounted) return;
      if (!snap.exists) return;
      final d = snap.data() as Map<String, dynamic>;
      if ((d['isBlocked'] ?? false) == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("🚫 आपका अकाउंट Admin द्वारा ब्लॉक कर दिया गया है।")),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
        return;
      }
      setState(() {
        _currentName = (d['name'] ?? _currentName).toString();
        _unlockedFolders =
            Map<String, dynamic>.from(d['unlockedFolders'] ?? {});
      });
    });
  }

  // Strictly ONLY works for Admin account (7050964146) — 5 taps opens Secret PIN box
  void _handleAdminFiveTap() {
    if (!widget.isAdmin) return;
    _secretTapCount++;
    _secretTapTimer?.cancel();
    _secretTapTimer = Timer(const Duration(seconds: 3), () {
      _secretTapCount = 0;
    });
    if (_secretTapCount >= 5) {
      _secretTapCount = 0;
      _showSecretPinDialog();
    }
  }

  void _showSecretPinDialog() {
    if (!widget.isAdmin) return;
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Admin Secret PIN"),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: "गुप्त PIN दर्ज करें",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("रद्द करें"),
          ),
          ElevatedButton(
            onPressed: () {
              final entered = pinCtrl.text.trim();
              Navigator.pop(ctx);
              if (entered == _adminPin || entered == DEFAULT_ADMIN_PIN) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminControlPanel()),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("गलत PIN!")),
                );
              }
            },
            child: const Text("खोलें"),
          ),
        ],
      ),
    );
  }

  Future<void> _openExternal(String rawUrl) async {
    String url = rawUrl.trim();
    if (url.isEmpty) return;
    if (!url.startsWith("http://") && !url.startsWith("https://")) {
      url = "https://$url";
    }
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("लिंक खोलने में समस्या आई")),
      );
    }
  }

  void _openEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _currentName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Edit Profile"),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: "अपना नाम बदलें",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("रद्द करें"),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = nameCtrl.text.trim();
              if (newName.isEmpty) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('logged_name', newName);
              if (!widget.isAdmin) {
                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(widget.userMobile)
                      .update({'name': newName});
                } catch (_) {}
              }
              if (!mounted) return;
              setState(() => _currentName = newName);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("✅ नाम अपडेट हो गया!")),
              );
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_maintenanceMode && !widget.isAdmin) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A2540),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.build_circle, color: Colors.amber, size: 72),
                const SizedBox(height: 16),
                const Text(
                  "Studyमंच अपडेट हो रहा है",
                  style: TextStyle(
                      color: Colors.amber,
                      fontSize: 22,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Text(
                  _maintenanceMsg,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final tabs = [
      HomeTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        unlockedFolders: _unlockedFolders,
        onSwitchTab: (i) => setState(() => _tabIndex = i),
      ),
      MyCoursesTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        unlockedFolders: _unlockedFolders,
        onExploreNew: () => setState(() => _tabIndex = 2),
      ),
      NewCoursesTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        unlockedFolders: _unlockedFolders,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _handleAdminFiveTap,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/logo.png', width: 32, height: 32),
              ),
              const SizedBox(width: 10),
              const Text(
                "Studyमंच",
                style: TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (widget.isAdmin)
            IconButton(
              tooltip: "Admin Panel",
              icon: const Icon(Icons.admin_panel_settings, color: Colors.amber),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminControlPanel()),
              ),
            ),
        ],
      ),
      // Single Unified 3-Line Profile & Settings Drawer (no duplicate profile icons anywhere else)
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: const Color(0xFF0A2540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.amber,
                      child: Text(
                        _currentName.isNotEmpty
                            ? _currentName[0].toUpperCase()
                            : "S",
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A2540),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _currentName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      widget.isAdmin
                          ? "Owner / Admin (${widget.userMobile})"
                          : "Mobile: ${widget.userMobile}",
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit),
                      title: const Text("Edit Profile"),
                      onTap: () {
                        Navigator.pop(context);
                        _openEditProfileDialog();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.receipt_long,
                          color: Color(0xFF0A2540)),
                      title: const Text("Payment Receipts"),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PaymentReceiptsScreen(
                              userMobile: widget.userMobile,
                              isAdmin: widget.isAdmin,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.offline_pin, color: Colors.green),
                      title: const Text("Offline Downloads"),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const OfflineVaultScreen()),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.chat_bubble,
                          color: Colors.deepOrange),
                      title: const Text("Help Chat"),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StudentHelpChatScreen(
                              userMobile: widget.userMobile,
                              userName: _currentName,
                              isAdmin: widget.isAdmin,
                            ),
                          ),
                        );
                      },
                    ),
                    if (widget.isAdmin) ...[
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings,
                            color: Color(0xFF0A2540)),
                        title: const Text(
                          "Admin Control Panel",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const AdminControlPanel()),
                          );
                        },
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.telegram, color: Colors.blue),
                      title: const Text("Telegram"),
                      onTap: () {
                        Navigator.pop(context);
                        _openExternal(_tgUrl);
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.play_circle_fill, color: Colors.red),
                      title: const Text("Youtube"),
                      onTap: () {
                        Navigator.pop(context);
                        _openExternal(_ytUrl);
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: const Text("Logout"),
                      onTap: _logout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: tabs[_tabIndex],
      // Strictly ONLY 3 Bottom Tabs: Home, My Courses, New Courses
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: "Home"),
          NavigationDestination(
              icon: Icon(Icons.library_books), label: "My Courses"),
          NavigationDestination(
              icon: Icon(Icons.storefront), label: "New Courses"),
        ],
      ),
    );
  }
}

// ================= TAB 1: HOME (BANNERS LINKED TO FOLDERS + GS ONLINE STYLE GRID) =================
class HomeTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Map<String, dynamic> unlockedFolders;
  final Function(int) onSwitchTab;

  const HomeTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.unlockedFolders,
    required this.onSwitchTab,
  });

  Widget _buildBannerImage(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return const SizedBox.shrink();
    try {
      if (val.startsWith("data:image")) {
        return Image.memory(
          base64Decode(val.split(",").last),
          width: double.infinity,
          height: 175,
          fit: BoxFit.cover,
        );
      }
      if (val.startsWith("http://") || val.startsWith("https://")) {
        return Image.network(
          val,
          width: double.infinity,
          height: 175,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        );
      }
      return Image.memory(
        base64Decode(val),
        width: double.infinity,
        height: 175,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Future<void> _openLinkedFolder(BuildContext context, String folderId) async {
    if (folderId.trim().isEmpty) {
      onSwitchTab(2);
      return;
    }
    final doc = await FirebaseFirestore.instance
        .collection('main_folders')
        .doc(folderId)
        .get();
    if (!doc.exists || !context.mounted) {
      onSwitchTab(2);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CourseFolderDetailScreen(
          folderId: doc.id,
          folderData: doc.data() as Map<String, dynamic>,
          userMobile: userMobile,
          userName: userName,
          isAdmin: isAdmin,
          unlockedFolders: unlockedFolders,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardColors = [
      const Color(0xFFD83B5E),
      const Color(0xFF6D5548),
      const Color(0xFF28559A),
      const Color(0xFF2B8A6E),
      const Color(0xFF5B3E96),
      const Color(0xFFB85D19),
    ];

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('settings')
          .doc('app_config')
          .snapshots(),
      builder: (context, cfgSnap) {
        final cfg = cfgSnap.data?.data() as Map<String, dynamic>? ?? {};
        final notice = (cfg['notice'] ?? '').toString().trim();
        final banner1 = (cfg['banner1'] ?? '').toString().trim();
        final banner1Folder = (cfg['banner1FolderId'] ?? '').toString().trim();
        final banner2 = (cfg['banner2'] ?? '').toString().trim();
        final banner2Folder = (cfg['banner2FolderId'] ?? '').toString().trim();

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (notice.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign, color: Color(0xFF0A2540)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        notice,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0A2540),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (banner1.isNotEmpty) ...[
              GestureDetector(
                onTap: () => _openLinkedFolder(context, banner1Folder),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildBannerImage(banner1),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (banner2.isNotEmpty) ...[
              GestureDetector(
                onTap: () => _openLinkedFolder(context, banner2Folder),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildBannerImage(banner2),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Courses & Test Folders",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () => onSwitchTab(2),
                  child: const Text("See All"),
                ),
              ],
            ),
            const SizedBox(height: 6),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('main_folders')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        "अभी कोई कोर्स फोल्डर नहीं बना है।\nAdmin Panel से 'Bihar D.El.Ed', 'CTET' या 'BPSC TRE-4' फोल्डर बनाएं।",
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: docs.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.25,
                  ),
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final price = (data['price'] ?? 0) as int;
                    final unlocked = isFolderUnlockedForUser(
                      isAdmin: isAdmin,
                      folderId: docs[i].id,
                      price: price,
                      unlockedFoldersMap: unlockedFolders,
                    );
                    final bg = cardColors[i % cardColors.length];

                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CourseFolderDetailScreen(
                              folderId: docs[i].id,
                              folderData: data,
                              userMobile: userMobile,
                              userName: userName,
                              isAdmin: isAdmin,
                              unlockedFolders: unlockedFolders,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: bg.withOpacity(0.35),
                              blurRadius: 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    data['name'] ?? 'Course',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Icon(
                                  unlocked ? Icons.lock_open : Icons.lock,
                                  color: Colors.amber,
                                  size: 20,
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    unlocked
                                        ? "OPEN"
                                        : (price == 0 ? "FREE" : "₹$price"),
                                    style: const TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.arrow_forward,
                                    color: Colors.white),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        );
      },
    );
  }
}

// ================= TAB 2: MY COURSES (ONLY PURCHASED / COUPON-UNLOCKED FOLDERS) =================
class MyCoursesTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Map<String, dynamic> unlockedFolders;
  final VoidCallback onExploreNew;

  const MyCoursesTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.unlockedFolders,
    required this.onExploreNew,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('main_folders')
          .orderBy('createdAt', descending: false)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final owned = snap.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final price = (data['price'] ?? 0) as int;
          if (isAdmin) return true;
          if (price == 0) return false;
          return isFolderUnlockedForUser(
            isAdmin: false,
            folderId: doc.id,
            price: price,
            unlockedFoldersMap: unlockedFolders,
          );
        }).toList();

        if (owned.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.school_outlined,
                      size: 64, color: Colors.grey),
                  const SizedBox(height: 12),
                  const Text(
                    "आपके My Courses में अभी कोई पेड कोर्स नहीं है।",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "आप जो भी टेस्ट सीरीज़ या कोर्स खरीदेंगे या कूपन से अनलॉक करेंगे, वह यहाँ दिखेगा।",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: onExploreNew,
                    child: const Text("New Courses देखें"),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: owned.length,
          itemBuilder: (context, i) {
            final data = owned[i].data() as Map<String, dynamic>;
            final expRaw = unlockedFolders[owned[i].id];
            String expText = "Active";
            if (expRaw is Timestamp) {
              final dt = expRaw.toDate();
              expText = "Valid till: ${dt.day}/${dt.month}/${dt.year}";
            } else if (expRaw is int) {
              final dt = DateTime.fromMillisecondsSinceEpoch(expRaw);
              expText = "Valid till: ${dt.day}/${dt.month}/${dt.year}";
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.green,
                  child: Icon(Icons.check_circle, color: Colors.white),
                ),
                title: Text(data['name'] ?? 'Course',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(isAdmin ? "Owner Full Access" : expText),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourseFolderDetailScreen(
                          folderId: owned[i].id,
                          folderData: data,
                          userMobile: userMobile,
                          userName: userName,
                          isAdmin: isAdmin,
                          unlockedFolders: unlockedFolders,
                        ),
                      ),
                    );
                  },
                  child: const Text("Open"),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ================= TAB 3: NEW COURSES STORE =================
class NewCoursesTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Map<String, dynamic> unlockedFolders;

  const NewCoursesTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.unlockedFolders,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('main_folders')
          .orderBy('createdAt', descending: false)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
              child: Text("अभी कोई नया कोर्स उपलब्ध नहीं है।"));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final price = (data['price'] ?? 0) as int;
            final mrp = (data['mrp'] ?? 0) as int;
            final validityDays = (data['validityDays'] ?? 90) as int;
            final unlocked = isFolderUnlockedForUser(
              isAdmin: isAdmin,
              folderId: docs[i].id,
              price: price,
              unlockedFoldersMap: unlockedFolders,
            );

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFF0A2540),
                          child: Icon(Icons.folder_special, color: Colors.amber),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data['name'] ?? 'Course Folder',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                "Validity: $validityDays दिन • ऊपर 2 टेस्ट फ्री डेमो",
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            if (mrp > price) ...[
                              Text(
                                "₹$mrp",
                                style: const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              price == 0 ? "FREE" : "₹$price",
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0A2540),
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: unlocked
                                ? Colors.green.shade700
                                : const Color(0xFF0A2540),
                            foregroundColor:
                                unlocked ? Colors.white : Colors.amber,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CourseFolderDetailScreen(
                                  folderId: docs[i].id,
                                  folderData: data,
                                  userMobile: userMobile,
                                  userName: userName,
                                  isAdmin: isAdmin,
                                  unlockedFolders: unlockedFolders,
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                              unlocked ? Icons.lock_open : Icons.shopping_cart),
                          label: Text(unlocked ? "Open Folder" : "View & Buy"),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ================= COURSE FOLDER DETAIL (DESCRIPTION CHART + 2 FREE DEMO + LOCKED ITEMS + RAZORPAY & COUPON) =================
class CourseFolderDetailScreen extends StatelessWidget {
  final String folderId;
  final Map<String, dynamic> folderData;
  final String userMobile;
  final String userName;
  final bool isAdmin;
  final Map<String, dynamic> unlockedFolders;

  const CourseFolderDetailScreen({
    super.key,
    required this.folderId,
    required this.folderData,
    required this.userMobile,
    required this.userName,
    required this.isAdmin,
    required this.unlockedFolders,
  });

  @override
  Widget build(BuildContext context) {
    final name = (folderData['name'] ?? 'Course').toString();
    final description = (folderData['description'] ?? '').toString().trim();
    final pinBanner = (folderData['pinBanner'] ?? '').toString().trim();
    final price = (folderData['price'] ?? 0) as int;
    final validityDays = (folderData['validityDays'] ?? 90) as int;

    return StreamBuilder<DocumentSnapshot>(
      stream: isAdmin
          ? null
          : FirebaseFirestore.instance
              .collection('users')
              .doc(userMobile)
              .snapshots(),
      builder: (context, userSnap) {
        Map<String, dynamic> liveUnlocked = unlockedFolders;
        if (!isAdmin && userSnap.hasData && userSnap.data!.exists) {
          final uData = userSnap.data!.data() as Map<String, dynamic>;
          liveUnlocked =
              Map<String, dynamic>.from(uData['unlockedFolders'] ?? {});
        }

        final unlocked = isFolderUnlockedForUser(
          isAdmin: isAdmin,
          folderId: folderId,
          price: price,
          unlockedFoldersMap: liveUnlocked,
        );

        return Scaffold(
          appBar: AppBar(title: Text(name)),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (pinBanner.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2540),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.vpn_key, color: Colors.amber),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SelectableText(
                          pinBanner,
                          style: const TextStyle(
                            color: Colors.amber,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              // Description Chart Card
              if (description.isNotEmpty)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "📋 कोर्स व टेस्ट विवरण (Description Chart)",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF0A2540)),
                        ),
                        const Divider(),
                        Text(
                          description,
                          style: const TextStyle(fontSize: 14, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ),
              // Purchase Banner if Locked
              if (!unlocked)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A2540), Color(0xFF184A7C)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "🔒 इस फोल्डर के शुरुआती 2 टेस्ट फ्री हैं — पूरा बैच अनलॉक करें (₹$price / $validityDays दिन)",
                        style: const TextStyle(
                            color: Colors.amber,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber,
                            foregroundColor: const Color(0xFF0A2540),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CheckoutRazorpayScreen(
                                  folderId: folderId,
                                  folderName: name,
                                  description: description,
                                  price: price,
                                  validityDays: validityDays,
                                  userMobile: userMobile,
                                  userName: userName,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.lock_open),
                          label: const Text(
                            "Buy Now / Coupon Code लगाएं",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              // Subject Sub-folders inside this Course Folder
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('subject_folders')
                    .where('mainFolderId', isEqualTo: folderId)
                    .snapshots(),
                builder: (context, subSnap) {
                  final subjects = subSnap.data?.docs ?? [];
                  if (subjects.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("विषय फोल्डर (Subjects)",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 6),
                      ...subjects.map((subDoc) {
                        final sd = subDoc.data() as Map<String, dynamic>;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Colors.teal,
                              child: Icon(Icons.topic, color: Colors.white),
                            ),
                            title: Text(sd['name'] ?? 'Subject',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: const Text("टैप करके टेस्ट देखें"),
                            trailing:
                                const Icon(Icons.arrow_forward_ios, size: 16),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SubjectTestsListScreen(
                                    subjectId: subDoc.id,
                                    subjectName: sd['name'] ?? 'Subject',
                                    pinBanner:
                                        (sd['pinBanner'] ?? '').toString(),
                                    isFolderUnlocked: unlocked,
                                    onBuyRequired: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              CheckoutRazorpayScreen(
                                            folderId: folderId,
                                            folderName: name,
                                            description: description,
                                            price: price,
                                            validityDays: validityDays,
                                            userMobile: userMobile,
                                            userName: userName,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 10),
                    ],
                  );
                },
              ),
              // Direct Tests & PDFs inside this Course Folder (Top 2 FREE Demo, Rest Locked)
              const Text("टेस्ट और PDF मटेरियल (प्रथम 2 डेमो फ्री)",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 6),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('folder_items')
                    .where('folderId', isEqualTo: folderId)
                    .snapshots(),
                builder: (context, itemSnap) {
                  if (!itemSnap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = itemSnap.data!.docs;
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text("इस फोल्डर में अभी कोई मटेरियल अपलोड नहीं है।"),
                      ),
                    );
                  }
                  return Column(
                    children: List.generate(items.length, (idx) {
                      final item = items[idx].data() as Map<String, dynamic>;
                      final itemType = (item['itemType'] ?? 'html').toString();
                      final isDemoFree = idx < 2;
                      final canOpen = unlocked || isDemoFree;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: itemType == 'pdf'
                                ? Colors.redAccent
                                : Colors.deepPurple,
                            child: Icon(
                              itemType == 'pdf'
                                  ? Icons.picture_as_pdf
                                  : Icons.html,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            item['title'] ?? 'Item',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            isDemoFree
                                ? "🎁 FREE DEMO #${idx + 1}"
                                : (unlocked
                                    ? "✅ Unlocked"
                                    : "🔒 Locked — खरीदने पर खुलेगा"),
                          ),
                          trailing: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: canOpen
                                  ? const Color(0xFF0A2540)
                                  : Colors.grey.shade700,
                              foregroundColor:
                                  canOpen ? Colors.amber : Colors.white,
                            ),
                            onPressed: () {
                              if (!canOpen) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CheckoutRazorpayScreen(
                                      folderId: folderId,
                                      folderName: name,
                                      description: description,
                                      price: price,
                                      validityDays: validityDays,
                                      userMobile: userMobile,
                                      userName: userName,
                                    ),
                                  ),
                                );
                                return;
                              }
                              if (itemType == 'pdf') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RemoteOrChunkPdfScreen(
                                      itemId: items[idx].id,
                                      title: item['title'] ?? 'PDF',
                                      pdfUrl: (item['pdfUrl'] ?? '').toString(),
                                    ),
                                  ),
                                );
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => InAppHtmlTestScreen(
                                      collectionName: 'folder_items',
                                      testId: items[idx].id,
                                      title: item['title'] ?? 'Test',
                                      inlineHtml: item['htmlContent'],
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: Icon(canOpen ? Icons.play_arrow : Icons.lock,
                                size: 18),
                            label: Text(canOpen ? "Open" : "Unlock"),
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ================= SUBJECT TESTS LIST (TOP 2 DEMO FREE, REST LOCKED) =================
class SubjectTestsListScreen extends StatelessWidget {
  final String subjectId;
  final String subjectName;
  final String pinBanner;
  final bool isFolderUnlocked;
  final VoidCallback onBuyRequired;

  const SubjectTestsListScreen({
    super.key,
    required this.subjectId,
    required this.subjectName,
    required this.pinBanner,
    required this.isFolderUnlocked,
    required this.onBuyRequired,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(subjectName)),
      body: Column(
        children: [
          if (pinBanner.trim().isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A2540),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber),
              ),
              child: SelectableText(
                "🔑 $pinBanner",
                style: const TextStyle(
                    color: Colors.amber, fontWeight: FontWeight.bold),
              ),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chapter_tests')
                  .where('subjectFolderId', isEqualTo: subjectId)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                      child: Text("इस विषय में अभी कोई टेस्ट नहीं है।"));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: docs.length,
                  itemBuilder: (context, idx) {
                    final d = docs[idx].data() as Map<String, dynamic>;
                    final canOpen = isFolderUnlocked || idx < 2;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              canOpen ? Colors.deepPurple : Colors.grey,
                          child: Icon(canOpen ? Icons.html : Icons.lock,
                              color: Colors.white),
                        ),
                        title: Text(d['title'] ?? 'Test',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(idx < 2
                            ? "🎁 FREE DEMO #${idx + 1}"
                            : (canOpen ? "Unlocked" : "🔒 Locked")),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canOpen
                                ? const Color(0xFF0A2540)
                                : Colors.grey.shade700,
                            foregroundColor:
                                canOpen ? Colors.amber : Colors.white,
                          ),
                          onPressed: () {
                            if (!canOpen) {
                              onBuyRequired();
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => InAppHtmlTestScreen(
                                  collectionName: 'chapter_tests',
                                  testId: docs[idx].id,
                                  title: d['title'] ?? 'Test',
                                  inlineHtml: d['htmlContent'],
                                ),
                              ),
                            );
                          },
                          child: Text(canOpen ? "Start" : "Unlock"),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ================= CHECKOUT SCREEN: LONG DESCRIPTION CHART + COUPON + RAZORPAY =================
class CheckoutRazorpayScreen extends StatefulWidget {
  final String folderId;
  final String folderName;
  final String description;
  final int price;
  final int validityDays;
  final String userMobile;
  final String userName;

  const CheckoutRazorpayScreen({
    super.key,
    required this.folderId,
    required this.folderName,
    required this.description,
    required this.price,
    required this.validityDays,
    required this.userMobile,
    required this.userName,
  });

  @override
  State<CheckoutRazorpayScreen> createState() => _CheckoutRazorpayScreenState();
}

class _CheckoutRazorpayScreenState extends State<CheckoutRazorpayScreen> {
  late Razorpay _razorpay;
  final _couponCtrl = TextEditingController();
  late int _payableAmount;
  String? _appliedCouponCode;
  String _razorpayKey = "";
  bool _razorpayEnabled = true;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _payableAmount = widget.price;
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onRazorpaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onRazorpayError);
    _loadRazorpayConfig();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadRazorpayConfig() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('app_config')
          .get();
      if (doc.exists && mounted) {
        final d = doc.data()!;
        setState(() {
          _razorpayKey = (d['razorpayKey'] ?? '').toString().trim();
          _razorpayEnabled = (d['razorpayEnabled'] ?? true) == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _applyCoupon() async {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => _processing = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('coupons')
          .where('code', isEqualTo: code)
          .get();

      if (snap.docs.isEmpty) {
        _msg("❌ यह कूपन कोड अमान्य है।");
        return;
      }

      final cDoc = snap.docs.first;
      final cData = cDoc.data();
      final targetFolder = (cData['folderId'] ?? '').toString();
      if (targetFolder.isNotEmpty && targetFolder != widget.folderId) {
        _msg("❌ यह कूपन कोड इस कोर्स के लिए नहीं है।");
        return;
      }

      final maxUses = (cData['maxUses'] ?? 100) as int;
      final usedCount = (cData['usedCount'] ?? 0) as int;
      if (usedCount >= maxUses) {
        _msg("❌ इस कूपन कोड की सीमा पूरी हो चुकी है।");
        return;
      }

      final discountPercent = (cData['discountPercent'] ?? 100) as int;
      final newAmount =
          (widget.price - ((widget.price * discountPercent) ~/ 100))
              .clamp(0, widget.price);

      setState(() {
        _payableAmount = newAmount;
        _appliedCouponCode = cDoc.id;
      });

      if (newAmount == 0) {
        await cDoc.reference.update({'usedCount': FieldValue.increment(1)});
        await _grantFolderAccess(
          paymentId: "COUPON_$code",
          paidAmount: 0,
        );
      } else {
        _msg("✅ कूपन लागू हो गया! नई कीमत: ₹$newAmount");
      }
    } catch (e) {
      _msg("कूपन त्रुटि: $e");
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _startRazorpayCheckout() {
    if (!_razorpayEnabled || _razorpayKey.isEmpty) {
      _msg(
          "Admin ने अभी Razorpay Key सेट नहीं की है। कूपन कोड का उपयोग करें या Admin से संपर्क करें।");
      return;
    }

    final options = {
      'key': _razorpayKey,
      'amount': _payableAmount * 100, // in paise
      'name': 'Studyमंच',
      'description': widget.folderName,
      'prefill': {
        'contact': widget.userMobile,
        'name': widget.userName,
      },
      'theme': {'color': '#0A2540'}
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      _msg("Razorpay खोलने में त्रुटि: $e");
    }
  }

  Future<void> _onRazorpaySuccess(PaymentSuccessResponse response) async {
    if (_appliedCouponCode != null) {
      try {
        await FirebaseFirestore.instance
            .collection('coupons')
            .doc(_appliedCouponCode)
            .update({'usedCount': FieldValue.increment(1)});
      } catch (_) {}
    }
    await _grantFolderAccess(
      paymentId: response.paymentId ?? "RZP_SUCCESS",
      paidAmount: _payableAmount,
    );
  }

  void _onRazorpayError(PaymentFailureResponse response) {
    _msg("भुगतान रद्द या विफल: ${response.message ?? 'पुनः प्रयास करें'}");
  }

  Future<void> _grantFolderAccess({
    required String paymentId,
    required int paidAmount,
  }) async {
    setState(() => _processing = true);
    try {
      final expiry = DateTime.now().add(Duration(days: widget.validityDays));

      // Unlock ONLY this specific folder for this student
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userMobile)
          .set({
        'unlockedFolders': {
          widget.folderId: Timestamp.fromDate(expiry),
        }
      }, SetOptions(merge: true));

      // Auto-generate Payment Receipt & Revenue Entry
      await FirebaseFirestore.instance.collection('payment_receipts').add({
        'studentMobile': widget.userMobile,
        'studentName': widget.userName,
        'folderId': widget.folderId,
        'itemTitle': widget.folderName,
        'amount': "₹$paidAmount",
        'numericAmount': paidAmount,
        'note': "Razorpay/Ref ID: $paymentId (${widget.validityDays} Days)",
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green.shade700,
          content: Text(
              "🎉 बधाई हो! '${widget.folderName}' ${widget.validityDays} दिनों के लिए अनलॉक हो गया!"),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      _msg("एक्सेस अपडेट त्रुटि: $e");
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("कोर्स विवरण व पेमेंट")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.folderName,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A2540)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "वैधता (Validity): ${widget.validityDays} दिन • केवल यही कोर्स फोल्डर अनलॉक होगा",
                    style: const TextStyle(color: Colors.teal, fontSize: 13),
                  ),
                  const Divider(height: 24),
                  const Text(
                    "📋 इस कोर्स/टेस्ट में क्या-क्या मिलेगा:",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.description.isEmpty
                        ? "• सभी चैप्टर-वार और फुल मॉक टेस्ट\n• परीक्षा पैटर्न आधारित प्रश्न व व्याख्या\n• ${widget.validityDays} दिनों तक असीमित अभ्यास"
                        : widget.description,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Coupon Code Box
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("🎟 कूपन कोड है? (फ्री या डिस्काउंट के लिए)",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _couponCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: "Coupon Code लिखें",
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2540),
                          foregroundColor: Colors.amber,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 16),
                        ),
                        onPressed: _processing ? null : _applyCoupon,
                        child: const Text("Apply"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _processing ? null : _startRazorpayCheckout,
              icon: const Icon(Icons.payment),
              label: Text(
                _processing
                    ? "प्रोसेस हो रहा है..."
                    : "Pay ₹$_payableAmount via Razorpay (Auto-Unlock)",
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= IN-APP HTML TEST RUNNER =================
class InAppHtmlTestScreen extends StatefulWidget {
  final String collectionName;
  final String testId;
  final String title;
  final String? inlineHtml;

  const InAppHtmlTestScreen({
    super.key,
    required this.collectionName,
    required this.testId,
    required this.title,
    this.inlineHtml,
  });

  @override
  State<InAppHtmlTestScreen> createState() => _InAppHtmlTestScreenState();
}

class _InAppHtmlTestScreenState extends State<InAppHtmlTestScreen> {
  WebViewController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHtml();
  }

  Future<void> _loadHtml() async {
    try {
      String htmlString = widget.inlineHtml ?? '';
      if (htmlString.isEmpty) {
        final chunkSnap = await FirebaseFirestore.instance
            .collection(widget.collectionName)
            .doc(widget.testId)
            .collection('chunks')
            .orderBy('index')
            .get();
        final buf = StringBuffer();
        for (final doc in chunkSnap.docs) {
          buf.write(doc.data()['data'] ?? '');
        }
        htmlString = buf.toString();
      }
      if (htmlString.isEmpty) {
        setState(() {
          _error = "टेस्ट फ़ाइल खाली है।";
          _loading = false;
        });
        return;
      }
      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..loadHtmlString(htmlString);

      if (!mounted) return;
      setState(() {
        _controller = ctrl;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "लोड त्रुटि: $e";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : WebViewWidget(controller: _controller!),
    );
  }
}

// ================= IN-APP PDF READER + OFFLINE VAULT SAVE =================
class RemoteOrChunkPdfScreen extends StatefulWidget {
  final String itemId;
  final String title;
  final String pdfUrl;

  const RemoteOrChunkPdfScreen({
    super.key,
    required this.itemId,
    required this.title,
    required this.pdfUrl,
  });

  @override
  State<RemoteOrChunkPdfScreen> createState() => _RemoteOrChunkPdfScreenState();
}

class _RemoteOrChunkPdfScreenState extends State<RemoteOrChunkPdfScreen> {
  String? _localPath;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _preparePdf();
  }

  Future<void> _preparePdf() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final vault = Directory('${appDir.path}/studymanch_vault');
      if (!await vault.exists()) await vault.create(recursive: true);
      final outFile = File('${vault.path}/${widget.itemId}.pdf');

      if (!await outFile.exists()) {
        if (widget.pdfUrl.trim().isNotEmpty) {
          String fetchUrl = widget.pdfUrl.trim();
          final driveMatch =
              RegExp(r'/d/([a-zA-Z0-9_-]+)').firstMatch(fetchUrl);
          if (driveMatch != null) {
            fetchUrl =
                "https://drive.google.com/uc?export=download&id=${driveMatch.group(1)}";
          }
          final res = await http.get(Uri.parse(fetchUrl));
          await outFile.writeAsBytes(res.bodyBytes);
        } else {
          final chunkSnap = await FirebaseFirestore.instance
              .collection('folder_items')
              .doc(widget.itemId)
              .collection('chunks')
              .orderBy('index')
              .get();
          final buf = StringBuffer();
          for (final d in chunkSnap.docs) {
            buf.write(d.data()['data'] ?? '');
          }
          await outFile.writeAsBytes(base64Decode(buf.toString()));
        }

        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList('offline_ebooks') ?? [];
        final entry = jsonEncode({
          'id': widget.itemId,
          'title': widget.title,
          'path': outFile.path,
        });
        if (!list.any((e) => e.contains(widget.itemId))) {
          list.add(entry);
          await prefs.setStringList('offline_ebooks', list);
        }
      }

      if (!mounted) return;
      setState(() {
        _localPath = outFile.path;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "PDF लोड त्रुटि: $e";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : SfPdfViewer.file(File(_localPath!)),
    );
  }
}

// ================= DRAWER SCREENS: RECEIPTS, OFFLINE VAULT, HELP CHAT =================
class PaymentReceiptsScreen extends StatelessWidget {
  final String userMobile;
  final bool isAdmin;

  const PaymentReceiptsScreen({
    super.key,
    required this.userMobile,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Payment Receipts")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('payment_receipts')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final receipts = snap.data!.docs.where((d) {
            if (isAdmin) return true;
            return (d['studentMobile'] ?? '') == userMobile;
          }).toList();

          if (receipts.isEmpty) {
            return const Center(child: Text("अभी कोई Payment Receipt नहीं है।"));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: receipts.length,
            itemBuilder: (context, i) {
              final r = receipts[i].data() as Map<String, dynamic>;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF0A2540),
                    child: Icon(Icons.receipt_long, color: Colors.amber),
                  ),
                  title: Text(r['itemTitle'] ?? 'Receipt',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      "Student: ${r['studentMobile']} • Amount: ${r['amount']}\n${r['note'] ?? ''}"),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class OfflineVaultScreen extends StatefulWidget {
  const OfflineVaultScreen({super.key});

  @override
  State<OfflineVaultScreen> createState() => _OfflineVaultScreenState();
}

class _OfflineVaultScreenState extends State<OfflineVaultScreen> {
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('offline_ebooks') ?? [];
    final valid = <Map<String, dynamic>>[];
    for (final s in raw) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      if (await File(m['path']).exists()) valid.add(m);
    }
    if (mounted) setState(() => _items = valid);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Offline Downloads")),
      body: _items.isEmpty
          ? const Center(
              child: Text("अभी कोई ऑफ़लाइन PDF सेव नहीं है।"),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final it = _items[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.offline_pin, color: Colors.green),
                    title: Text(it['title']),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final f = File(it['path']);
                        if (await f.exists()) await f.delete();
                        final prefs = await SharedPreferences.getInstance();
                        final raw = prefs.getStringList('offline_ebooks') ?? [];
                        raw.removeWhere((e) => e.contains(it['id']));
                        await prefs.setStringList('offline_ebooks', raw);
                        _load();
                      },
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: Text(it['title'])),
                            body: SfPdfViewer.file(File(it['path'])),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}

class StudentHelpChatScreen extends StatefulWidget {
  final String userMobile;
  final String userName;
  final bool isAdmin;

  const StudentHelpChatScreen({
    super.key,
    required this.userMobile,
    required this.userName,
    required this.isAdmin,
  });

  @override
  State<StudentHelpChatScreen> createState() => _StudentHelpChatScreenState();
}

class _StudentHelpChatScreenState extends State<StudentHelpChatScreen> {
  final _msgCtrl = TextEditingController();

  Future<void> _send() async {
    final txt = _msgCtrl.text.trim();
    if (txt.isEmpty) return;
    await FirebaseFirestore.instance.collection('help_chats').add({
      'senderMobile': widget.userMobile,
      'senderName': widget.userName,
      'message': txt,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _msgCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Help Chat")),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('help_chats')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs.where((d) {
                  if (widget.isAdmin) return true;
                  return (d['senderMobile'] ?? '') == widget.userMobile;
                }).toList();

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i].data() as Map<String, dynamic>;
                    final mine = (d['senderMobile'] ?? '') == widget.userMobile;
                    return Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFF0A2540) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${d['senderName']} (${d['senderMobile']})",
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: mine ? Colors.amber : Colors.teal),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              d['message'] ?? '',
                              style: TextStyle(
                                  color: mine ? Colors.white : Colors.black87),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: "अपनी समस्या लिखें...",
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF0A2540)),
                    onPressed: _send,
                    icon: const Icon(Icons.send, color: Colors.amber),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= SUPREME OWNER ADMIN CONTROL PANEL (6 FULL-CONTROL TABS) =================
class AdminControlPanel extends StatefulWidget {
  const AdminControlPanel({super.key});

  @override
  State<AdminControlPanel> createState() => _AdminControlPanelState();
}

class _AdminControlPanelState extends State<AdminControlPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 6, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Owner Admin Control Panel"),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: "1. कमाई व रिपोर्ट"),
            Tab(text: "2. Course Folders व Content"),
            Tab(text: "3. Razorpay व Coupons"),
            Tab(text: "4. Banners, Links व PIN"),
            Tab(text: "5. छात्र Block / Free Grant"),
            Tab(text: "6. Notification व Cleanup"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          _AdminRevenueDashboardTab(),
          _AdminCoursesAndContentTab(),
          _AdminRazorpayAndCouponsTab(),
          _AdminBannersAndLinksTab(),
          _AdminStudentsPowerTab(),
          _AdminNotificationAndCleanupTab(),
        ],
      ),
    );
  }
}

// ADMIN TAB 1: REVENUE & SALES LEDGER
class _AdminRevenueDashboardTab extends StatelessWidget {
  const _AdminRevenueDashboardTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('users').snapshots(),
          builder: (context, userSnap) {
            final totalUsers = userSnap.data?.docs.length ?? 0;
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('payment_receipts')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, paySnap) {
                final receipts = paySnap.data?.docs ?? [];
                int totalRevenue = 0;
                for (final r in receipts) {
                  final val = (r.data() as Map<String, dynamic>)['numericAmount'];
                  if (val is int) totalRevenue += val;
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            color: const Color(0xFF0A2540),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  const Text("कुल कमाई",
                                      style: TextStyle(color: Colors.white70)),
                                  Text(
                                    "₹$totalRevenue",
                                    style: const TextStyle(
                                        color: Colors.amber,
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Card(
                            color: Colors.teal.shade800,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  const Text("कुल छात्र",
                                      style: TextStyle(color: Colors.white70)),
                                  Text(
                                    "$totalUsers",
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text("ताज़ा बिक्री और रसीदें (Delete उपलब्ध)",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    if (receipts.isEmpty)
                      const Text("अभी कोई बिक्री रिकॉर्ड नहीं है।"),
                    ...receipts.map((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          title: Text(
                              "${d['itemTitle']} (${d['amount'] ?? '₹0'})"),
                          subtitle: Text(
                              "${d['studentName'] ?? ''} • ${d['studentMobile'] ?? ''}\n${d['note'] ?? ''}"),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => doc.reference.delete(),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

// ADMIN TAB 2: CREATE FOLDERS (WITH PRICE, VALIDITY, DESCRIPTION CHART) + UPLOAD HTML & PDF + DELETE
class _AdminCoursesAndContentTab extends StatefulWidget {
  const _AdminCoursesAndContentTab();

  @override
  State<_AdminCoursesAndContentTab> createState() =>
      _AdminCoursesAndContentTabState();
}

class _AdminCoursesAndContentTabState
    extends State<_AdminCoursesAndContentTab> {
  final _folderNameCtrl = TextEditingController();
  final _mrpCtrl = TextEditingController(text: "499");
  final _priceCtrl = TextEditingController(text: "199");
  final _validityCtrl = TextEditingController(text: "90");
  final _pinBannerCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String? _selectedFolderId;
  final _itemTitleCtrl = TextEditingController();
  final _drivePdfCtrl = TextEditingController();
  bool _uploading = false;

  Future<void> _createCourseFolder() async {
    if (_folderNameCtrl.text.trim().isEmpty) return;
    await FirebaseFirestore.instance.collection('main_folders').add({
      'name': _folderNameCtrl.text.trim(),
      'mrp': int.tryParse(_mrpCtrl.text.trim()) ?? 0,
      'price': int.tryParse(_priceCtrl.text.trim()) ?? 0,
      'validityDays': int.tryParse(_validityCtrl.text.trim()) ?? 90,
      'pinBanner': _pinBannerCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _folderNameCtrl.clear();
    _pinBannerCtrl.clear();
    _descCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ नया कोर्स फोल्डर तैयार हो गया!")),
      );
    }
  }

  Future<void> _uploadHtmlToFolder() async {
    if (_selectedFolderId == null || _itemTitleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("पहले कोर्स फोल्डर चुनें और नाम लिखें")),
      );
      return;
    }
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['html', 'htm'],
    );
    if (res == null || res.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final html = await File(res.files.single.path!).readAsString();
      final docRef =
          await FirebaseFirestore.instance.collection('folder_items').add({
        'folderId': _selectedFolderId,
        'title': _itemTitleCtrl.text.trim(),
        'itemType': 'html',
        'htmlContent': html.length < 700000 ? html : '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (html.length >= 700000) {
        const chunk = 600000;
        int idx = 0;
        for (int i = 0; i < html.length; i += chunk) {
          await docRef.collection('chunks').add({
            'index': idx++,
            'data':
                html.substring(i, i + chunk < html.length ? i + chunk : html.length),
          });
        }
      }
      _itemTitleCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ HTML टेस्ट अपलोड हो गया!")),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _uploadPdfToFolder() async {
    if (_selectedFolderId == null || _itemTitleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("पहले कोर्स फोल्डर चुनें और नाम लिखें")),
      );
      return;
    }

    if (_drivePdfCtrl.text.trim().isNotEmpty) {
      await FirebaseFirestore.instance.collection('folder_items').add({
        'folderId': _selectedFolderId,
        'title': _itemTitleCtrl.text.trim(),
        'itemType': 'pdf',
        'pdfUrl': _drivePdfCtrl.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      _itemTitleCtrl.clear();
      _drivePdfCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ Drive PDF जुड़ गई!")),
        );
      }
      return;
    }

    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (res == null || res.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final bytes = await File(res.files.single.path!).readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text("8 MB से बड़ी PDF के लिए Google Drive लिंक डालें")),
          );
        }
        return;
      }
      final b64 = base64Encode(bytes);
      final docRef =
          await FirebaseFirestore.instance.collection('folder_items').add({
        'folderId': _selectedFolderId,
        'title': _itemTitleCtrl.text.trim(),
        'itemType': 'pdf',
        'pdfUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      const chunk = 600000;
      int idx = 0;
      for (int i = 0; i < b64.length; i += chunk) {
        await docRef.collection('chunks').add({
          'index': idx++,
          'data': b64.substring(i, i + chunk < b64.length ? i + chunk : b64.length),
        });
      }
      _itemTitleCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ PDF नोट्स अपलोड हो गए!")),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("1. नया कोर्स फोल्डर बनाएं (BPSC TRE-4, D.El.Ed, CTET)",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _folderNameCtrl,
                  decoration: const InputDecoration(
                      labelText: "कोर्स फोल्डर का नाम *",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _mrpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "MRP (₹)", border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "Offer Price (₹)",
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _validityCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "दिन (Days)",
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pinBannerCtrl,
                  decoration: const InputDecoration(
                      labelText: "Entry PIN बैनर (वैकल्पिक)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText:
                          "लंबा Description Chart (कोर्स में क्या-क्या मिलेगा)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: _createCourseFolder,
                  icon: const Icon(Icons.create_new_folder),
                  label: const Text("कोर्स फोल्डर सेव करें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("2. किसी फोल्डर के अंदर HTML टेस्ट या PDF डालें",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('main_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedFolderId,
                      hint: const Text("कोर्स फोल्डर चुनें"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _itemTitleCtrl,
                  decoration: const InputDecoration(
                      labelText: "टेस्ट या PDF का नाम *",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _drivePdfCtrl,
                  decoration: const InputDecoration(
                      labelText: "Google Drive PDF लिंक (बड़ी PDF के लिए)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _uploading ? null : _uploadHtmlToFolder,
                        icon: const Icon(Icons.html),
                        label: const Text("Upload HTML"),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _uploading ? null : _uploadPdfToFolder,
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text("Upload PDF"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text("सभी कोर्स फोल्डर्स व मटेरियल (One-Tap Delete)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot>(
          stream:
              FirebaseFirestore.instance.collection('main_folders').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    title: Text("${data['name']} (₹${data['price']})"),
                    subtitle: Text("Validity: ${data['validityDays']} दिन"),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => d.reference.delete(),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        StreamBuilder<QuerySnapshot>(
          stream:
              FirebaseFirestore.instance.collection('folder_items').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      data['itemType'] == 'pdf'
                          ? Icons.picture_as_pdf
                          : Icons.html,
                      color: Colors.teal,
                    ),
                    title: Text(data['title'] ?? 'Item'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final chunks =
                            await d.reference.collection('chunks').get();
                        for (final c in chunks.docs) {
                          await c.reference.delete();
                        }
                        await d.reference.delete();
                      },
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

// ADMIN TAB 3: RAZORPAY KEY CONTROL + FOLDER-WISE COUPON CREATOR
class _AdminRazorpayAndCouponsTab extends StatefulWidget {
  const _AdminRazorpayAndCouponsTab();

  @override
  State<_AdminRazorpayAndCouponsTab> createState() =>
      _AdminRazorpayAndCouponsTabState();
}

class _AdminRazorpayAndCouponsTabState
    extends State<_AdminRazorpayAndCouponsTab> {
  final _rzpKeyCtrl = TextEditingController();
  bool _rzpEnabled = true;

  final _couponCodeCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: "100");
  final _maxUsesCtrl = TextEditingController(text: "50");
  String? _couponFolderId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final doc = await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .get();
    if (doc.exists && mounted) {
      final d = doc.data()!;
      setState(() {
        _rzpKeyCtrl.text = (d['razorpayKey'] ?? '').toString();
        _rzpEnabled = (d['razorpayEnabled'] ?? true) == true;
      });
    }
  }

  Future<void> _saveRazorpay() async {
    await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .set({
      'razorpayKey': _rzpKeyCtrl.text.trim(),
      'razorpayEnabled': _rzpEnabled,
    }, SetOptions(merge: true));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Razorpay सेटिंग्स सेव हो गईं!")),
      );
    }
  }

  Future<void> _createCoupon() async {
    final code = _couponCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    await FirebaseFirestore.instance.collection('coupons').add({
      'code': code,
      'folderId': _couponFolderId ?? '',
      'discountPercent': int.tryParse(_discountCtrl.text.trim()) ?? 100,
      'maxUses': int.tryParse(_maxUsesCtrl.text.trim()) ?? 50,
      'usedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _couponCodeCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("✅ कूपन कोड '$code' बन गया!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Razorpay ऑटोमैटिक पेमेंट सेटिंग्स",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _rzpKeyCtrl,
                  decoration: const InputDecoration(
                    labelText: "Razorpay Key ID (rzp_live_... या rzp_test_...)",
                    border: OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  title: const Text("Razorpay पेमेंट चालू (ON) रखें"),
                  value: _rzpEnabled,
                  onChanged: (v) => setState(() => _rzpEnabled = v),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: _saveRazorpay,
                  icon: const Icon(Icons.save),
                  label: const Text("Razorpay Key सेव करें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("नया कूपन कोड बनाएं (100% Free या Discount)",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _couponCodeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: "कूपन कोड (जैसे: SAMI100)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('main_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _couponFolderId,
                      hint: const Text("किस एक फोल्डर पर लागू होगा?"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _couponFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _discountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "छूट % (100 = Free)",
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _maxUsesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "अधिकतम छात्र सीमा",
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _createCoupon,
                  child: const Text("कूपन कोड बनाएं"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text("सक्रिय कूपन कोड्स (Delete)",
            style: TextStyle(fontWeight: FontWeight.bold)),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('coupons').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    title: Text(
                        "${data['code']} (${data['discountPercent']}% OFF)"),
                    subtitle: Text(
                        "Used: ${data['usedCount']} / ${data['maxUses']}"),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => d.reference.delete(),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

// ADMIN TAB 4: BANNERS (LINKED TO FOLDERS) + YT/TG + PIN + MAINTENANCE SWITCH
class _AdminBannersAndLinksTab extends StatefulWidget {
  const _AdminBannersAndLinksTab();

  @override
  State<_AdminBannersAndLinksTab> createState() =>
      _AdminBannersAndLinksTabState();
}

class _AdminBannersAndLinksTabState extends State<_AdminBannersAndLinksTab> {
  final _b1Ctrl = TextEditingController();
  String? _b1FolderId;
  final _b2Ctrl = TextEditingController();
  String? _b2FolderId;
  final _ytCtrl = TextEditingController();
  final _tgCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _noticeCtrl = TextEditingController();
  bool _maintenance = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final doc = await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .get();
    if (doc.exists && mounted) {
      final d = doc.data()!;
      setState(() {
        _b1Ctrl.text = (d['banner1'] ?? '').toString();
        final f1 = (d['banner1FolderId'] ?? '').toString();
        _b1FolderId = f1.isEmpty ? null : f1;
        _b2Ctrl.text = (d['banner2'] ?? '').toString();
        final f2 = (d['banner2FolderId'] ?? '').toString();
        _b2FolderId = f2.isEmpty ? null : f2;
        _ytCtrl.text = (d['ytUrl'] ?? DEFAULT_YT_URL).toString();
        _tgCtrl.text = (d['tgUrl'] ?? DEFAULT_TG_URL).toString();
        _pinCtrl.text = (d['adminPin'] ?? DEFAULT_ADMIN_PIN).toString();
        _noticeCtrl.text = (d['notice'] ?? '').toString();
        _maintenance = (d['maintenanceMode'] ?? false) == true;
      });
    } else if (mounted) {
      _ytCtrl.text = DEFAULT_YT_URL;
      _tgCtrl.text = DEFAULT_TG_URL;
      _pinCtrl.text = DEFAULT_ADMIN_PIN;
    }
  }

  Future<void> _pickImage(int slot) async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 65);
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    final b64 = base64Encode(bytes);
    if (b64.length > 750000) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("इमेज बड़ी है—छोटी इमेज या URL डालें")),
        );
      }
      return;
    }
    setState(() {
      if (slot == 1) _b1Ctrl.text = b64;
      if (slot == 2) _b2Ctrl.text = b64;
    });
  }

  Future<void> _save() async {
    final map = <String, dynamic>{
      'banner1': _b1Ctrl.text.trim(),
      'banner1FolderId': _b1FolderId ?? '',
      'banner2': _b2Ctrl.text.trim(),
      'banner2FolderId': _b2FolderId ?? '',
      'ytUrl': _ytCtrl.text.trim(),
      'tgUrl': _tgCtrl.text.trim(),
      'adminPin': _pinCtrl.text.trim().isEmpty
          ? DEFAULT_ADMIN_PIN
          : _pinCtrl.text.trim(),
      'notice': _noticeCtrl.text.trim(),
      'maintenanceMode': _maintenance,
    };
    if (_passCtrl.text.trim().isNotEmpty) {
      map['adminPass'] = _passCtrl.text.trim();
    }
    await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .set(map, SetOptions(merge: true));
    _passCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ बैनर, लिंक, PIN व सेटिंग्स सेव!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('main_folders').snapshots(),
      builder: (context, snap) {
        final folders = snap.data?.docs ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text("Banner 1 व उससे जुड़ा Course Folder",
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(
              controller: _b1Ctrl,
              decoration: const InputDecoration(
                  labelText: "Banner 1 URL या गैलरी से चुनें",
                  border: OutlineInputBorder()),
            ),
            Row(
              children: [
                OutlinedButton(
                    onPressed: () => _pickImage(1),
                    child: const Text("Banner 1 चुनें")),
                const SizedBox(width: 8),
                TextButton(
                    onPressed: () => setState(() => _b1Ctrl.clear()),
                    child: const Text("हटाएं")),
              ],
            ),
            DropdownButtonFormField<String>(
              value: _b1FolderId,
              hint: const Text("Banner 1 क्लिक करने पर कौन-सा फोल्डर खुले?"),
              items: folders
                  .map((f) => DropdownMenuItem(
                        value: f.id,
                        child: Text(f['name'] ?? ''),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _b1FolderId = v),
            ),
            const Divider(height: 24),
            const Text("Banner 2 व उससे जुड़ा Course Folder",
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(
              controller: _b2Ctrl,
              decoration: const InputDecoration(
                  labelText: "Banner 2 URL या गैलरी से चुनें",
                  border: OutlineInputBorder()),
            ),
            Row(
              children: [
                OutlinedButton(
                    onPressed: () => _pickImage(2),
                    child: const Text("Banner 2 चुनें")),
                const SizedBox(width: 8),
                TextButton(
                    onPressed: () => setState(() => _b2Ctrl.clear()),
                    child: const Text("हटाएं")),
              ],
            ),
            DropdownButtonFormField<String>(
              value: _b2FolderId,
              hint: const Text("Banner 2 क्लिक करने पर कौन-सा फोल्डर खुले?"),
              items: folders
                  .map((f) => DropdownMenuItem(
                        value: f.id,
                        child: Text(f['name'] ?? ''),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _b2FolderId = v),
            ),
            const Divider(height: 24),
            TextField(
              controller: _ytCtrl,
              decoration: const InputDecoration(
                  labelText: "YouTube Channel लिंक",
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _tgCtrl,
              decoration: const InputDecoration(
                  labelText: "Telegram लिंक", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pinCtrl,
              decoration: const InputDecoration(
                  labelText: "गुप्त PIN", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passCtrl,
              decoration: const InputDecoration(
                  labelText: "नया Admin Password (बदलना हो तो)",
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noticeCtrl,
              decoration: const InputDecoration(
                  labelText: "होम नोटिस संदेश", border: OutlineInputBorder()),
            ),
            SwitchListTile(
              title: const Text("Maintenance Mode (ऐप अस्थायी बंद करें)"),
              value: _maintenance,
              onChanged: (v) => setState(() => _maintenance = v),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A2540),
                foregroundColor: Colors.amber,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text("सभी सेटिंग्स सेव करें"),
            ),
          ],
        );
      },
    );
  }
}

// ADMIN TAB 5: STUDENT POWER (BLOCK/UNBLOCK, FREE FOLDER GRANT/REVOKE, PASSWORD & DEVICE RESET)
class _AdminStudentsPowerTab extends StatefulWidget {
  const _AdminStudentsPowerTab();

  @override
  State<_AdminStudentsPowerTab> createState() => _AdminStudentsPowerTabState();
}

class _AdminStudentsPowerTabState extends State<_AdminStudentsPowerTab> {
  final _searchCtrl = TextEditingController();
  String _query = "";

  Future<void> _grantOrRevokeDialog(
      BuildContext context, String mobile, String name) async {
    String? chosenFolderId;
    final daysCtrl = TextEditingController(text: "90");

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text("$name ($mobile)"),
          content: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('main_folders')
                .snapshots(),
            builder: (context, snap) {
              final folders = snap.data?.docs ?? [];
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: chosenFolderId,
                    hint: const Text("कोर्स फोल्डर चुनें"),
                    items: folders
                        .map((f) => DropdownMenuItem(
                              value: f.id,
                              child: Text(f['name'] ?? ''),
                            ))
                        .toList(),
                    onChanged: (v) => setDlgState(() => chosenFolderId = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "कितने दिनों के लिए फ्री दें?",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("बंद करें"),
            ),
            if (chosenFolderId != null)
              TextButton(
                onPressed: () async {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(mobile)
                      .set({
                    'unlockedFolders': {
                      chosenFolderId!: FieldValue.delete(),
                    }
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text("🔒 कोर्स एक्सेस वापस ले लिया गया!")),
                    );
                  }
                },
                child: const Text("Revoke (वापस लें)",
                    style: TextStyle(color: Colors.red)),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A2540),
                foregroundColor: Colors.amber,
              ),
              onPressed: chosenFolderId == null
                  ? null
                  : () async {
                      final days = int.tryParse(daysCtrl.text.trim()) ?? 90;
                      final exp = DateTime.now().add(Duration(days: days));
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(mobile)
                          .set({
                        'unlockedFolders': {
                          chosenFolderId!: Timestamp.fromDate(exp),
                        }
                      }, SetOptions(merge: true));
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  "✅ $name को $days दिनों के लिए फ्री कोर्स मिल गया!")),
                        );
                      }
                    },
              child: const Text("Free Access दें"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchCtrl,
            decoration: const InputDecoration(
              labelText: "छात्र का नाम या मोबाइल नंबर खोजें",
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snap.data!.docs.where((doc) {
                if (_query.isEmpty) return true;
                final d = doc.data() as Map<String, dynamic>;
                final n = (d['name'] ?? '').toString().toLowerCase();
                final m = (d['mobile'] ?? '').toString().toLowerCase();
                return n.contains(_query) || m.contains(_query);
              }).toList();

              if (docs.isEmpty) {
                return const Center(child: Text("कोई छात्र नहीं मिला।"));
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final d = docs[i].data() as Map<String, dynamic>;
                  final mob = docs[i].id;
                  final name = (d['name'] ?? 'Student').toString();
                  final blocked = (d['isBlocked'] ?? false) == true;

                  return Card(
                    color: blocked ? Colors.red.shade50 : Colors.white,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("$name ($mob)",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15)),
                              if (blocked)
                                const Chip(
                                  label: Text("BLOCKED",
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 11)),
                                  backgroundColor: Colors.red,
                                ),
                            ],
                          ),
                          Text(
                              "${d['district'] ?? ''} • Pass: ${d['password'] ?? ''}"),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0A2540),
                                  foregroundColor: Colors.amber,
                                ),
                                onPressed: () =>
                                    _grantOrRevokeDialog(context, mob, name),
                                icon: const Icon(Icons.card_giftcard, size: 16),
                                label: const Text("Free Course / Revoke"),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await docs[i]
                                      .reference
                                      .update({'isBlocked': !blocked});
                                },
                                child: Text(
                                  blocked ? "Unblock करें" : "Block करें",
                                  style: TextStyle(
                                      color:
                                          blocked ? Colors.green : Colors.red),
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await docs[i]
                                      .reference
                                      .update({'deviceId': ''});
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text("Device Reset हो गया!")),
                                    );
                                  }
                                },
                                child: const Text("Reset Device"),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// ADMIN TAB 6: SEND PUSH NOTIFICATION + DELETE CHATS
class _AdminNotificationAndCleanupTab extends StatefulWidget {
  const _AdminNotificationAndCleanupTab();

  @override
  State<_AdminNotificationAndCleanupTab> createState() =>
      _AdminNotificationAndCleanupTabState();
}

class _AdminNotificationAndCleanupTabState
    extends State<_AdminNotificationAndCleanupTab> {
  final _notifTitleCtrl = TextEditingController();
  final _notifBodyCtrl = TextEditingController();

  Future<void> _broadcastNotification() async {
    final t = _notifTitleCtrl.text.trim();
    final b = _notifBodyCtrl.text.trim();
    if (t.isEmpty || b.isEmpty) return;

    await FirebaseFirestore.instance.collection('notifications').add({
      'title': t,
      'body': b,
      'topic': 'all_students',
      'createdAt': FieldValue.serverTimestamp(),
    });
    // Also update live home notice so every active user sees it immediately
    await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .set({'notice': "🔔 $t: $b"}, SetOptions(merge: true));

    _notifTitleCtrl.clear();
    _notifBodyCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("✅ नोटिफिकेशन सभी छात्रों के लिए जारी हो गया!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("सभी छात्रों को Push Notification भेजें",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _notifTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: "शीर्षक (जैसे: नया टेस्ट लाइव हो गया है!)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notifBodyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: "संदेश लिखें...",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: _broadcastNotification,
                  icon: const Icon(Icons.notifications_active),
                  label: const Text("Notification भेजें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text("छात्रों की Help Chats मैनेज करें (Delete)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('help_chats')
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            if (docs.isEmpty) return const Text("कोई चैट संदेश नहीं है।");
            return Column(
              children: docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    title: Text(
                        "${data['senderName']} (${data['senderMobile']})"),
                    subtitle: Text(data['message'] ?? ''),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => d.reference.delete(),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
