import 'dart:async';
import 'dart:convert';
import 'dart:io';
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

// ================= DEVICE ID & PUSH HELPERS =================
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

Future<void> initPushNotifications() async {
  try {
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission(alert: true, badge: true, sound: true);
    await fcm.subscribeToTopic("all_students");
  } catch (_) {}
}

// ================= SPLASH GATE =================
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
    await Future.delayed(const Duration(milliseconds: 800));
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
              child: Image.asset('assets/logo.png', width: 115, height: 115),
            ),
            const SizedBox(height: 16),
            const Text(
              "Studyमंच",
              style: TextStyle(
                color: Colors.amber,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            const CircularProgressIndicator(color: Colors.amber),
          ],
        ),
      ),
    );
  }
}

// ================= LOGIN + NO-OTP FORGOT PASSWORD =================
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
        _msg("🚫 आपका अकाउंट Owner द्वारा ब्लॉक कर दिया गया है।");
        return;
      }

      if (data['password'] != pass) {
        _msg("गलत पासवर्ड! नीचे 'Forgot Password' से तुरंत नया पासवर्ड बनाएं।");
        return;
      }

      final currentDevice = await getUniqueDeviceId();
      final savedDevice = (data['deviceId'] ?? '').toString();
      if (savedDevice.isNotEmpty && savedDevice != currentDevice) {
        _msg("सुरक्षा लॉक: यह अकाउंट दूसरे फोन में लॉगिन है।");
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
                    const SizedBox(height: 18),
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

// ================= NO-OTP FORGOT PASSWORD (DIRECT PROFILE MATCH) =================
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _mobileCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _busy = false;

  Future<void> _resetPasswordDirectly() async {
    final mob = _mobileCtrl.text.trim();
    final dist = _districtCtrl.text.trim().toLowerCase();
    final newPass = _newPassCtrl.text.trim();

    if (mob.length != 10 || dist.isEmpty || newPass.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text("कृपया मोबाइल नंबर, ज़िला और नया पासवर्ड सही भरें")),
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
            const SnackBar(content: Text("यह मोबाइल नंबर रजिस्टर नहीं है।")),
          );
        }
        return;
      }

      final savedDist =
          (doc.data()?['district'] ?? '').toString().trim().toLowerCase();
      if (savedDist != dist) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    "❌ ज़िले का नाम मेल नहीं खाया। रजिस्ट्रेशन वाला ज़िला लिखें।")),
          );
        }
        return;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(mob)
          .update({'password': newPass});

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("✅ नया पासवर्ड सेव हो गया! अब लॉगिन करें।")),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("नया पासवर्ड बनाएं")),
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
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: "रजिस्टर्ड मोबाइल नंबर *",
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                    counterText: "",
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _districtCtrl,
                  decoration: const InputDecoration(
                    labelText: "अपना रजिस्टर्ड ज़िला / शहर लिखें *",
                    prefixIcon: Icon(Icons.location_on),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _newPassCtrl,
                  decoration: const InputDecoration(
                    labelText: "नया पासवर्ड लिखें *",
                    prefixIcon: Icon(Icons.lock_reset),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: _busy ? null : _resetPasswordDirectly,
                    child: _busy
                        ? const CircularProgressIndicator(color: Colors.amber)
                        : const Text("पासवर्ड अपडेट करें",
                            style: TextStyle(fontWeight: FontWeight.bold)),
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

    if (name.isEmpty || mobile.length != 10 || district.isEmpty || pass.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("कृपया नाम, मोबाइल नंबर, ज़िला और पासवर्ड सभी भरें")),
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
        'district': district,
        'examGoal': _examGoal,
        'password': pass,
        'deviceId': deviceId,
        'isBlocked': false,
        'unlockedNodes': <String, dynamic>{},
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
                    labelText: "ज़िला / शहर * (पासवर्ड रीसेट के लिए ज़रूरी)",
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
                        value: "NCERT / SCERT", child: Text("NCERT / SCERT")),
                    DropdownMenuItem(
                        value: "Bihar D.El.Ed", child: Text("Bihar D.El.Ed")),
                    DropdownMenuItem(value: "CTET", child: Text("CTET")),
                    DropdownMenuItem(
                        value: "Other Exam", child: Text("Other Exam")),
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

// ================= ACCESS CHECK HELPER (ANY DEPTH FOLDER OR ITEM) =================
bool isNodeUnlocked({
  required bool isAdmin,
  required String nodeId,
  required List<String> ancestorIds,
  required int price,
  required Map<String, dynamic> unlockedNodes,
}) {
  if (isAdmin) return true;
  if (price <= 0) return true;

  bool checkKey(String k) {
    final raw = unlockedNodes[k];
    if (raw == null) return false;
    if (raw is Timestamp) return raw.toDate().isAfter(DateTime.now());
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw).isAfter(DateTime.now());
    }
    return false;
  }

  if (checkKey(nodeId)) return true;
  for (final anc in ancestorIds) {
    if (checkKey(anc)) return true;
  }
  return false;
}

// ================= MAIN DASHBOARD (3 BOTTOM TABS + UNIFIED 3-LINE DRAWER + LIVE OWNER EDITOR) =================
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
  String _appHeaderTitle = "Studyमंच";
  String _homeSectionTitle = "Courses & Folders";
  bool _maintenanceMode = false;
  Map<String, dynamic> _unlockedNodes = {};
  int _secretTapCount = 0;
  Timer? _secretTapTimer;

  @override
  void initState() {
    super.initState();
    _currentName = widget.userName;
    _listenConfig();
    if (!widget.isAdmin) _listenStudentAccount();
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
        final hdr = (d['appHeaderTitle'] ?? '').toString().trim();
        final sec = (d['homeSectionTitle'] ?? '').toString().trim();
        if (yt.isNotEmpty) _ytUrl = yt;
        if (tg.isNotEmpty) _tgUrl = tg;
        if (pin.isNotEmpty) _adminPin = pin;
        if (hdr.isNotEmpty) _appHeaderTitle = hdr;
        if (sec.isNotEmpty) _homeSectionTitle = sec;
        _maintenanceMode = (d['maintenanceMode'] ?? false) == true;
      });
    });
  }

  void _listenStudentAccount() {
    FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userMobile)
        .snapshots()
        .listen((snap) async {
      if (!mounted || !snap.exists) return;
      final d = snap.data() as Map<String, dynamic>;
      if ((d['isBlocked'] ?? false) == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
        return;
      }
      setState(() {
        _currentName = (d['name'] ?? _currentName).toString();
        _unlockedNodes =
            Map<String, dynamic>.from(d['unlockedNodes'] ?? {});
      });
    });
  }

  void _handleOwnerFiveTap() {
    if (!widget.isAdmin) return;
    _secretTapCount++;
    _secretTapTimer?.cancel();
    _secretTapTimer = Timer(const Duration(seconds: 3), () {
      _secretTapCount = 0;
    });
    if (_secretTapCount >= 5) {
      _secretTapCount = 0;
      _showPinDialog();
    }
  }

  void _showPinDialog() {
    if (!widget.isAdmin) return;
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Owner Secret PIN"),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          decoration: const InputDecoration(
              labelText: "गुप्त PIN दर्ज करें", border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("रद्द")),
          ElevatedButton(
            onPressed: () {
              final entered = pinCtrl.text.trim();
              Navigator.pop(ctx);
              if (entered == _adminPin || entered == DEFAULT_ADMIN_PIN) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OwnerControlHub()),
                );
              } else {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text("गलत PIN!")));
              }
            },
            child: const Text("खोलें"),
          ),
        ],
      ),
    );
  }

  void _editLiveTextDialog(String fieldKey, String label, String currentVal) {
    if (!widget.isAdmin) return;
    final ctrl = TextEditingController(text: currentVal);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Edit: $label"),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("रद्द")),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('settings')
                  .doc('app_config')
                  .set({fieldKey: ctrl.text.trim()}, SetOptions(merge: true));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text("Save"),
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
    } catch (_) {}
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
              labelText: "अपना नाम बदलें", border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("रद्द")),
          ElevatedButton(
            onPressed: () async {
              final newName = nameCtrl.text.trim();
              if (newName.isEmpty) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('logged_name', newName);
              if (!widget.isAdmin) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(widget.userMobile)
                    .update({'name': newName});
              }
              if (!mounted) return;
              setState(() => _currentName = newName);
              Navigator.pop(ctx);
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
      return const Scaffold(
        backgroundColor: Color(0xFF0A2540),
        body: Center(
          child: Text(
            "Studyमंच अपडेट हो रहा है...\nकृपया थोड़ी देर बाद खोलें।",
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.amber, fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    final tabs = [
      HomeFileManagerRootTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        sectionTitle: _homeSectionTitle,
        unlockedNodes: _unlockedNodes,
        onEditSectionTitle: () => _editLiveTextDialog(
            'homeSectionTitle', 'Home Section Heading', _homeSectionTitle),
        onSwitchTab: (i) => setState(() => _tabIndex = i),
      ),
      MyCoursesTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        unlockedNodes: _unlockedNodes,
        onExploreNew: () => setState(() => _tabIndex = 2),
      ),
      NewCoursesTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        unlockedNodes: _unlockedNodes,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _handleOwnerFiveTap,
          onLongPress: widget.isAdmin
              ? () => _editLiveTextDialog(
                  'appHeaderTitle', 'App Header Title', _appHeaderTitle)
              : null,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/logo.png', width: 32, height: 32),
              ),
              const SizedBox(width: 10),
              Text(
                _appHeaderTitle,
                style: const TextStyle(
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
              tooltip: "Owner Settings, Gift Codes, Razorpay & Students",
              icon: const Icon(Icons.tune, color: Colors.amber),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OwnerControlHub()),
              ),
            ),
        ],
      ),
      // Single Unified 3-Line Profile & Links Drawer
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
                          ? "Owner Mode (${widget.userMobile})"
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
                        leading:
                            const Icon(Icons.tune, color: Color(0xFF0A2540)),
                        title: const Text(
                          "Owner Control (Razorpay, Gift Code, Users)",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const OwnerControlHub()),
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

// ================= INLINE CREATE / EDIT NODE DIALOG (FOLDER, HTML, PDF AT ANY DEPTH) =================
Future<void> showCreateOrEditNodeDialog({
  required BuildContext context,
  required String parentId,
  String? existingDocId,
  Map<String, dynamic>? existingData,
  required String initialNodeType, // 'folder', 'html', 'pdf'
}) async {
  final titleCtrl =
      TextEditingController(text: (existingData?['title'] ?? '').toString());
  final mrpCtrl =
      TextEditingController(text: (existingData?['mrp'] ?? 0).toString());
  final priceCtrl =
      TextEditingController(text: (existingData?['price'] ?? 0).toString());
  final daysCtrl = TextEditingController(
      text: (existingData?['validityDays'] ?? 90).toString());
  final pinCtrl = TextEditingController(
      text: (existingData?['pinBanner'] ?? '').toString());
  final descCtrl = TextEditingController(
      text: (existingData?['description'] ?? '').toString());
  final driveUrlCtrl =
      TextEditingController(text: (existingData?['pdfUrl'] ?? '').toString());

  String nodeType =
      (existingData?['nodeType'] ?? initialNodeType).toString();
  bool isPaid = ((existingData?['price'] ?? 0) as int) > 0;
  String? pickedFilePath;
  String? pickedFileName;
  bool saving = false;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(existingDocId == null
            ? (nodeType == 'folder'
                ? "📁 नया फोल्डर बनाएं"
                : (nodeType == 'html'
                    ? "🌐 HTML टेस्ट जोड़ें"
                    : "📄 PDF नोट्स जोड़ें"))
            : "✏️ Edit करें"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: nodeType == 'folder'
                      ? "फोल्डर का नाम (जैसे: NCERT, History, Polity) *"
                      : "फ़ाइल का नाम *",
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              // Free vs Premium / Paid Switch right on spot!
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isPaid ? "💰 Premium / Paid (ताला लगा रहेगा)" : "🎁 FREE (सबके लिए खुला)",
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
                value: isPaid,
                onChanged: (v) {
                  setDlg(() {
                    isPaid = v;
                    if (!v) {
                      priceCtrl.text = "0";
                    } else if ((int.tryParse(priceCtrl.text) ?? 0) <= 0) {
                      priceCtrl.text = "199";
                    }
                  });
                },
              ),
              if (isPaid) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: mrpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "MRP (₹)", border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "Price (₹)*",
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: daysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "Days", border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: "Description Chart (इसमें क्या-क्या मिलेगा)",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (nodeType == 'folder') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: pinCtrl,
                  decoration: const InputDecoration(
                    labelText: "Entry PIN बैनर (वैकल्पिक)",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (nodeType == 'html' || nodeType == 'pdf') ...[
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () async {
                    final res = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions:
                          nodeType == 'html' ? ['html', 'htm'] : ['pdf'],
                    );
                    if (res != null && res.files.single.path != null) {
                      setDlg(() {
                        pickedFilePath = res.files.single.path!;
                        pickedFileName = res.files.single.name;
                      });
                    }
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(pickedFileName ??
                      (nodeType == 'html'
                          ? "फोन से .HTML फ़ाइल चुनें"
                          : "फोन से .PDF फ़ाइल चुनें (8 MB तक)")),
                ),
                if (nodeType == 'pdf') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: driveUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: "या Google Drive PDF लिंक (बड़ी फ़ाइल हेतु)",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(ctx),
            child: const Text("रद्द करें"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: saving
                ? null
                : () async {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;

                    setDlg(() => saving = true);
                    try {
                      final finalPrice =
                          isPaid ? (int.tryParse(priceCtrl.text.trim()) ?? 0) : 0;
                      final payload = <String, dynamic>{
                        'parentId': parentId,
                        'nodeType': nodeType,
                        'title': title,
                        'mrp': int.tryParse(mrpCtrl.text.trim()) ?? 0,
                        'price': finalPrice,
                        'validityDays':
                            int.tryParse(daysCtrl.text.trim()) ?? 90,
                        'pinBanner': pinCtrl.text.trim(),
                        'description': descCtrl.text.trim(),
                        'pdfUrl': driveUrlCtrl.text.trim(),
                      };

                      DocumentReference docRef;
                      if (existingDocId != null) {
                        docRef = FirebaseFirestore.instance
                            .collection('nodes')
                            .doc(existingDocId);
                        await docRef.update(payload);
                      } else {
                        payload['createdAt'] = FieldValue.serverTimestamp();
                        docRef = await FirebaseFirestore.instance
                            .collection('nodes')
                            .add(payload);
                      }

                      // Handle HTML or PDF file upload if picked
                      if (pickedFilePath != null) {
                        // Clear old chunks if replacing
                        final oldChunks =
                            await docRef.collection('chunks').get();
                        for (final c in oldChunks.docs) {
                          await c.reference.delete();
                        }

                        if (nodeType == 'html') {
                          final htmlStr =
                              await File(pickedFilePath!).readAsString();
                          if (htmlStr.length < 700000) {
                            await docRef.update({'htmlContent': htmlStr});
                          } else {
                            await docRef.update({'htmlContent': ''});
                            const chunk = 600000;
                            int idx = 0;
                            for (int i = 0; i < htmlStr.length; i += chunk) {
                              await docRef.collection('chunks').add({
                                'index': idx++,
                                'data': htmlStr.substring(
                                    i,
                                    i + chunk < htmlStr.length
                                        ? i + chunk
                                        : htmlStr.length),
                              });
                            }
                          }
                        } else if (nodeType == 'pdf') {
                          final bytes =
                              await File(pickedFilePath!).readAsBytes();
                          if (bytes.length > 8 * 1024 * 1024) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        "8 MB से बड़ी PDF के लिए Google Drive लिंक डालें")),
                              );
                            }
                            return;
                          }
                          final b64 = base64Encode(bytes);
                          const chunk = 600000;
                          int idx = 0;
                          for (int i = 0; i < b64.length; i += chunk) {
                            await docRef.collection('chunks').add({
                              'index': idx++,
                              'data': b64.substring(
                                  i,
                                  i + chunk < b64.length
                                      ? i + chunk
                                      : b64.length),
                            });
                          }
                        }
                      }

                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("त्रुटि: $e")));
                      }
                    } finally {
                      if (ctx.mounted) setDlg(() => saving = false);
                    }
                  },
            child: Text(saving ? "सेव हो रहा है..." : "Save करें"),
          ),
        ],
      ),
    ),
  );
}

// ================= RECURSIVE DELETE NODE & ALL CHILDREN =================
Future<void> deleteNodeRecursively(String nodeId) async {
  final children = await FirebaseFirestore.instance
      .collection('nodes')
      .where('parentId', isEqualTo: nodeId)
      .get();
  for (final child in children.docs) {
    await deleteNodeRecursively(child.id);
  }
  final docRef = FirebaseFirestore.instance.collection('nodes').doc(nodeId);
  final chunks = await docRef.collection('chunks').get();
  for (final c in chunks.docs) {
    await c.reference.delete();
  }
  await docRef.delete();
}

// ================= TAB 1: HOME (BANNERS + ROOT FOLDERS WITH INLINE OWNER CONTROLS) =================
class HomeFileManagerRootTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final String sectionTitle;
  final Map<String, dynamic> unlockedNodes;
  final VoidCallback onEditSectionTitle;
  final Function(int) onSwitchTab;

  const HomeFileManagerRootTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.sectionTitle,
    required this.unlockedNodes,
    required this.onEditSectionTitle,
    required this.onSwitchTab,
  });

  Widget _buildBannerImage(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return const SizedBox.shrink();
    try {
      if (val.startsWith("data:image")) {
        return Image.memory(base64Decode(val.split(",").last),
            width: double.infinity, height: 170, fit: BoxFit.cover);
      }
      if (val.startsWith("http://") || val.startsWith("https://")) {
        return Image.network(val,
            width: double.infinity,
            height: 170,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink());
      }
      return Image.memory(base64Decode(val),
          width: double.infinity,
          height: 170,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink());
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Future<void> _openLinkedNode(BuildContext context, String nodeId) async {
    if (nodeId.isEmpty) {
      onSwitchTab(2);
      return;
    }
    final doc =
        await FirebaseFirestore.instance.collection('nodes').doc(nodeId).get();
    if (!doc.exists || !context.mounted) {
      onSwitchTab(2);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FolderExplorerScreen(
          folderId: doc.id,
          folderData: doc.data() as Map<String, dynamic>,
          ancestorIds: const [],
          userMobile: userMobile,
          userName: userName,
          isAdmin: isAdmin,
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
        final banner1Node = (cfg['banner1FolderId'] ?? '').toString().trim();
        final banner2 = (cfg['banner2'] ?? '').toString().trim();
        final banner2Node = (cfg['banner2FolderId'] ?? '').toString().trim();

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Live Notice Bar (Owner can tap edit icon directly on it!)
            if (notice.isNotEmpty || isAdmin)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign, color: Color(0xFF0A2540)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        notice.isEmpty
                            ? "यहाँ होम नोटिस लिखें (पेंसिल दबाएं)"
                            : notice,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0A2540)),
                      ),
                    ),
                    if (isAdmin)
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        onPressed: () {
                          final ctrl = TextEditingController(text: notice);
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text("Edit Home Notice"),
                              content: TextField(controller: ctrl),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text("रद्द")),
                                ElevatedButton(
                                  onPressed: () async {
                                    await FirebaseFirestore.instance
                                        .collection('settings')
                                        .doc('app_config')
                                        .set({'notice': ctrl.text.trim()},
                                            SetOptions(merge: true));
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                  child: const Text("Save"),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            if (banner1.isNotEmpty) ...[
              GestureDetector(
                onTap: () => _openLinkedNode(context, banner1Node),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildBannerImage(banner1),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (banner2.isNotEmpty) ...[
              GestureDetector(
                onTap: () => _openLinkedNode(context, banner2Node),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildBannerImage(banner2),
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Section Heading + Owner Inline "+ New Folder" & "+ Banner" Buttons!
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: isAdmin ? onEditSectionTitle : null,
                  child: Row(
                    children: [
                      Text(
                        sectionTitle,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      if (isAdmin) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.edit, size: 15, color: Colors.grey),
                      ]
                    ],
                  ),
                ),
                if (isAdmin)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: () => showCreateOrEditNodeDialog(
                      context: context,
                      parentId: 'root',
                      initialNodeType: 'folder',
                    ),
                    icon: const Icon(Icons.create_new_folder, size: 18),
                    label: const Text("+ New Folder"),
                  )
                else
                  TextButton(
                    onPressed: () => onSwitchTab(2),
                    child: const Text("See All"),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Root Folders Grid (NO orderBy so new folders NEVER fail to show!)
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('nodes')
                  .where('parentId', isEqualTo: 'root')
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        isAdmin
                            ? "ऊपर '+ New Folder' दबाकर NCERT, BPSC TRE-4 या CTET फोल्डर बनाएं!"
                            : "अभी कोई कोर्स उपलब्ध नहीं है।",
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
                    childAspectRatio: 1.15,
                  ),
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final price = (data['price'] ?? 0) as int;
                    final unlocked = isNodeUnlocked(
                      isAdmin: isAdmin,
                      nodeId: docs[i].id,
                      ancestorIds: const [],
                      price: price,
                      unlockedNodes: unlockedNodes,
                    );
                    final bg = cardColors[i % cardColors.length];

                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FolderExplorerScreen(
                              folderId: docs[i].id,
                              folderData: data,
                              ancestorIds: const [],
                              userMobile: userMobile,
                              userName: userName,
                              isAdmin: isAdmin,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    data['title'] ?? 'Folder',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (isAdmin)
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert,
                                        color: Colors.amber, size: 20),
                                    onSelected: (val) async {
                                      if (val == 'edit') {
                                        showCreateOrEditNodeDialog(
                                          context: context,
                                          parentId: 'root',
                                          existingDocId: docs[i].id,
                                          existingData: data,
                                          initialNodeType: 'folder',
                                        );
                                      } else if (val == 'delete') {
                                        await deleteNodeRecursively(docs[i].id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                          value: 'edit',
                                          child: Text("✏️ Edit / Price")),
                                      PopupMenuItem(
                                          value: 'delete',
                                          child: Text("🗑️ Delete Folder")),
                                    ],
                                  )
                                else
                                  Icon(
                                    unlocked ? Icons.lock_open : Icons.lock,
                                    color: Colors.amber,
                                    size: 19,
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
                                    price == 0
                                        ? "FREE"
                                        : (unlocked && !isAdmin
                                            ? "UNLOCKED"
                                            : "₹$price"),
                                    style: const TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.arrow_forward,
                                    color: Colors.white, size: 18),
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

// ================= INFINITE-DEPTH FOLDER EXPLORER (LIKE PHONE FILE MANAGER) =================
class FolderExplorerScreen extends StatelessWidget {
  final String folderId;
  final Map<String, dynamic> folderData;
  final List<String> ancestorIds;
  final String userMobile;
  final String userName;
  final bool isAdmin;

  const FolderExplorerScreen({
    super.key,
    required this.folderId,
    required this.folderData,
    required this.ancestorIds,
    required this.userMobile,
    required this.userName,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final title = (folderData['title'] ?? 'Folder').toString();
    final price = (folderData['price'] ?? 0) as int;
    final validityDays = (folderData['validityDays'] ?? 90) as int;
    final pinBanner = (folderData['pinBanner'] ?? '').toString().trim();
    final description = (folderData['description'] ?? '').toString().trim();

    return StreamBuilder<DocumentSnapshot>(
      stream: isAdmin
          ? null
          : FirebaseFirestore.instance
              .collection('users')
              .doc(userMobile)
              .snapshots(),
      builder: (context, userSnap) {
        Map<String, dynamic> liveUnlocked = {};
        if (!isAdmin && userSnap.hasData && userSnap.data!.exists) {
          liveUnlocked = Map<String, dynamic>.from(
              (userSnap.data!.data() as Map<String, dynamic>)['unlockedNodes'] ??
                  {});
        }

        final thisFolderUnlocked = isNodeUnlocked(
          isAdmin: isAdmin,
          nodeId: folderId,
          ancestorIds: ancestorIds,
          price: price,
          unlockedNodes: liveUnlocked,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              if (isAdmin)
                IconButton(
                  tooltip: "Edit This Folder Price / Details",
                  icon: const Icon(Icons.edit, color: Colors.amber),
                  onPressed: () => showCreateOrEditNodeDialog(
                    context: context,
                    parentId: (folderData['parentId'] ?? 'root').toString(),
                    existingDocId: folderId,
                    existingData: folderData,
                    initialNodeType: 'folder',
                  ),
                ),
            ],
          ),
          // Owner Standing Toolbar right inside EVERY folder!
          bottomNavigationBar: isAdmin
              ? SafeArea(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    color: const Color(0xFF0A2540),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber,
                              foregroundColor: const Color(0xFF0A2540),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () => showCreateOrEditNodeDialog(
                              context: context,
                              parentId: folderId,
                              initialNodeType: 'folder',
                            ),
                            icon: const Icon(Icons.create_new_folder, size: 18),
                            label: const Text("+ Folder",
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () => showCreateOrEditNodeDialog(
                              context: context,
                              parentId: folderId,
                              initialNodeType: 'html',
                            ),
                            icon: const Icon(Icons.html, size: 18),
                            label: const Text("+ HTML"),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () => showCreateOrEditNodeDialog(
                              context: context,
                              parentId: folderId,
                              initialNodeType: 'pdf',
                            ),
                            icon: const Icon(Icons.picture_as_pdf, size: 18),
                            label: const Text("+ PDF"),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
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
                    border: Border.all(color: Colors.amber),
                  ),
                  child: SelectableText(
                    "🔑 $pinBanner",
                    style: const TextStyle(
                        color: Colors.amber, fontWeight: FontWeight.bold),
                  ),
                ),
              if (description.isNotEmpty)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(description,
                        style: const TextStyle(fontSize: 13, height: 1.4)),
                  ),
                ),
              if (!thisFolderUnlocked)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF0A2540), Color(0xFF1A4B7C)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "🔒 प्रीमियम फोल्डर (₹$price / $validityDays दिन) — शुरुआती 2 आइटम फ्री डेमो हैं",
                        style: const TextStyle(
                            color: Colors.amber, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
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
                                  nodeId: folderId,
                                  nodeTitle: title,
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
                          label: const Text("Buy Now / Gift Code लगाएं",
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              // Child Nodes (Nested Sub-Folders + HTML Tests + PDF Notes)
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('nodes')
                    .where('parentId', isEqualTo: folderId)
                    .snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final children = snap.data!.docs;
                  if (children.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isAdmin
                              ? "यह फोल्डर खाली है। नीचे '+ Folder', '+ HTML' या '+ PDF' दबाकर यहीं सब कुछ जोड़ें!"
                              : "इस फोल्डर में अभी कोई सामग्री नहीं है।",
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  int fileCounter = 0;
                  return Column(
                    children: List.generate(children.length, (idx) {
                      final childDoc = children[idx];
                      final cData = childDoc.data() as Map<String, dynamic>;
                      final cType = (cData['nodeType'] ?? 'folder').toString();
                      final cTitle = (cData['title'] ?? 'Item').toString();
                      final cPrice = (cData['price'] ?? 0) as int;
                      final cDays = (cData['validityDays'] ?? 90) as int;
                      final cDesc = (cData['description'] ?? '').toString();

                      final currentFileRank =
                          cType != 'folder' ? fileCounter++ : -1;

                      final childUnlocked = isNodeUnlocked(
                        isAdmin: isAdmin,
                        nodeId: childDoc.id,
                        ancestorIds: [...ancestorIds, folderId],
                        price: cPrice > 0 ? cPrice : price,
                        unlockedNodes: liveUnlocked,
                      );

                      // Top 2 files in any folder are Free Demo unless Owner set a specific price on that file
                      final isDemoFree = cType != 'folder' &&
                          cPrice == 0 &&
                          currentFileRank >= 0 &&
                          currentFileRank < 2;
                      final canOpenFile = childUnlocked || isDemoFree;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cType == 'folder'
                                ? const Color(0xFF0A2540)
                                : (cType == 'pdf'
                                    ? Colors.redAccent
                                    : Colors.deepPurple),
                            child: Icon(
                              cType == 'folder'
                                  ? Icons.folder
                                  : (cType == 'pdf'
                                      ? Icons.picture_as_pdf
                                      : Icons.html),
                              color: cType == 'folder'
                                  ? Colors.amber
                                  : Colors.white,
                            ),
                          ),
                          title: Text(cTitle,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            cType == 'folder'
                                ? (cPrice > 0
                                    ? "प्रीमियम फोल्डर • ₹$cPrice ($cDays दिन)"
                                    : "फोल्डर खोलें")
                                : (cPrice > 0 && !childUnlocked
                                    ? "🔒 पेड फ़ाइल • ₹$cPrice"
                                    : (isDemoFree && !childUnlocked
                                        ? "🎁 FREE DEMO #${idx + 1}"
                                        : (canOpenFile
                                            ? "✅ उपलब्ध"
                                            : "🔒 Locked"))),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isAdmin) ...[
                                IconButton(
                                  tooltip: "Edit / Set Price",
                                  icon: const Icon(Icons.edit,
                                      color: Color(0xFF0A2540), size: 20),
                                  onPressed: () => showCreateOrEditNodeDialog(
                                    context: context,
                                    parentId: folderId,
                                    existingDocId: childDoc.id,
                                    existingData: cData,
                                    initialNodeType: cType,
                                  ),
                                ),
                                IconButton(
                                  tooltip: "Delete",
                                  icon: const Icon(Icons.delete,
                                      color: Colors.red, size: 20),
                                  onPressed: () =>
                                      deleteNodeRecursively(childDoc.id),
                                ),
                              ] else
                                Icon(
                                  cType == 'folder'
                                      ? Icons.arrow_forward_ios
                                      : (canOpenFile
                                          ? Icons.play_arrow
                                          : Icons.lock),
                                  size: 20,
                                ),
                            ],
                          ),
                          onTap: () {
                            if (cType == 'folder') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FolderExplorerScreen(
                                    folderId: childDoc.id,
                                    folderData: cData,
                                    ancestorIds: [...ancestorIds, folderId],
                                    userMobile: userMobile,
                                    userName: userName,
                                    isAdmin: isAdmin,
                                  ),
                                ),
                              );
                              return;
                            }

                            if (!canOpenFile) {
                              final targetId =
                                  cPrice > 0 ? childDoc.id : folderId;
                              final targetTitle = cPrice > 0 ? cTitle : title;
                              final targetPrice = cPrice > 0 ? cPrice : price;
                              final targetDays =
                                  cPrice > 0 ? cDays : validityDays;
                              final targetDesc =
                                  cPrice > 0 ? cDesc : description;

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CheckoutRazorpayScreen(
                                    nodeId: targetId,
                                    nodeTitle: targetTitle,
                                    description: targetDesc,
                                    price: targetPrice,
                                    validityDays: targetDays,
                                    userMobile: userMobile,
                                    userName: userName,
                                  ),
                                ),
                              );
                              return;
                            }

                            if (cType == 'pdf') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RemoteOrChunkPdfScreen(
                                    itemId: childDoc.id,
                                    title: cTitle,
                                    pdfUrl: (cData['pdfUrl'] ?? '').toString(),
                                  ),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => InAppHtmlTestScreen(
                                    testId: childDoc.id,
                                    title: cTitle,
                                    inlineHtml: cData['htmlContent'],
                                  ),
                                ),
                              );
                            }
                          },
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

// ================= TAB 2: MY COURSES (ONLY PURCHASED / GIFT-UNLOCKED NODES) =================
class MyCoursesTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Map<String, dynamic> unlockedNodes;
  final VoidCallback onExploreNew;

  const MyCoursesTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.unlockedNodes,
    required this.onExploreNew,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('nodes').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final owned = snap.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final price = (data['price'] ?? 0) as int;
          if (isAdmin) return (data['parentId'] ?? '') == 'root';
          if (price <= 0) return false;
          return isNodeUnlocked(
            isAdmin: false,
            nodeId: doc.id,
            ancestorIds: const [],
            price: price,
            unlockedNodes: unlockedNodes,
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
                  const SizedBox(height: 14),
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
            final type = (data['nodeType'] ?? 'folder').toString();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.green,
                  child: Icon(Icons.check_circle, color: Colors.white),
                ),
                title: Text(data['title'] ?? 'Course',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(isAdmin ? "Owner Full Control" : "Active"),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () {
                    if (type == 'folder') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FolderExplorerScreen(
                            folderId: owned[i].id,
                            folderData: data,
                            ancestorIds: const [],
                            userMobile: userMobile,
                            userName: userName,
                            isAdmin: isAdmin,
                          ),
                        ),
                      );
                    } else if (type == 'pdf') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RemoteOrChunkPdfScreen(
                            itemId: owned[i].id,
                            title: data['title'] ?? 'PDF',
                            pdfUrl: (data['pdfUrl'] ?? '').toString(),
                          ),
                        ),
                      );
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => InAppHtmlTestScreen(
                            testId: owned[i].id,
                            title: data['title'] ?? 'Test',
                            inlineHtml: data['htmlContent'],
                          ),
                        ),
                      );
                    }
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
  final Map<String, dynamic> unlockedNodes;

  const NewCoursesTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.unlockedNodes,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('nodes')
          .where('parentId', isEqualTo: 'root')
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text("अभी कोई नया कोर्स उपलब्ध नहीं है।"));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final price = (data['price'] ?? 0) as int;
            final mrp = (data['mrp'] ?? 0) as int;
            final validityDays = (data['validityDays'] ?? 90) as int;
            final unlocked = isNodeUnlocked(
              isAdmin: isAdmin,
              nodeId: docs[i].id,
              ancestorIds: const [],
              price: price,
              unlockedNodes: unlockedNodes,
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
                                data['title'] ?? 'Course Folder',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                "Validity: $validityDays दिन",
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
                                builder: (_) => FolderExplorerScreen(
                                  folderId: docs[i].id,
                                  folderData: data,
                                  ancestorIds: const [],
                                  userMobile: userMobile,
                                  userName: userName,
                                  isAdmin: isAdmin,
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                              unlocked ? Icons.lock_open : Icons.shopping_cart),
                          label: Text(unlocked ? "Open" : "View & Buy"),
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

// ================= CHECKOUT: DESCRIPTION CHART + GIFT CODE + RAZORPAY =================
class CheckoutRazorpayScreen extends StatefulWidget {
  final String nodeId;
  final String nodeTitle;
  final String description;
  final int price;
  final int validityDays;
  final String userMobile;
  final String userName;

  const CheckoutRazorpayScreen({
    super.key,
    required this.nodeId,
    required this.nodeTitle,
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
  String? _appliedCouponDocId;
  String _razorpayKey = "";
  bool _razorpayEnabled = true;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _payableAmount = widget.price;
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onRzpSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onRzpError);
    _loadRzpConfig();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadRzpConfig() async {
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

  Future<void> _applyGiftCode() async {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => _processing = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('coupons')
          .where('code', isEqualTo: code)
          .get();

      if (snap.docs.isEmpty) {
        _msg("❌ यह Gift / Coupon कोड गलत है।");
        return;
      }

      final cDoc = snap.docs.first;
      final cData = cDoc.data();
      final targetNode = (cData['folderId'] ?? '').toString();
      if (targetNode.isNotEmpty && targetNode != widget.nodeId) {
        _msg("❌ यह Gift Code किसी दूसरे कोर्स के लिए है।");
        return;
      }

      final maxUses = (cData['maxUses'] ?? 100) as int;
      final usedCount = (cData['usedCount'] ?? 0) as int;
      if (usedCount >= maxUses) {
        _msg("❌ इस Gift Code की सीमा पूरी हो चुकी है।");
        return;
      }

      final discountPercent = (cData['discountPercent'] ?? 100) as int;
      final newAmount =
          (widget.price - ((widget.price * discountPercent) ~/ 100))
              .clamp(0, widget.price);

      setState(() {
        _payableAmount = newAmount;
        _appliedCouponDocId = cDoc.id;
      });

      if (newAmount == 0) {
        await cDoc.reference.update({'usedCount': FieldValue.increment(1)});
        await _unlockNodeForStudent(
            paymentId: "GIFT_CODE_$code", paidAmount: 0);
      } else {
        _msg("✅ Gift Code लागू हो गया! नई कीमत: ₹$newAmount");
      }
    } catch (e) {
      _msg("त्रुटि: $e");
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _startRazorpay() {
    if (!_razorpayEnabled || _razorpayKey.isEmpty) {
      _msg("Owner ने अभी Razorpay Key सेट नहीं की है। Gift Code का उपयोग करें।");
      return;
    }
    final options = {
      'key': _razorpayKey,
      'amount': _payableAmount * 100,
      'name': 'Studyमंच',
      'description': widget.nodeTitle,
      'prefill': {'contact': widget.userMobile, 'name': widget.userName},
      'theme': {'color': '#0A2540'}
    };
    try {
      _razorpay.open(options);
    } catch (e) {
      _msg("Razorpay त्रुटि: $e");
    }
  }

  Future<void> _onRzpSuccess(PaymentSuccessResponse res) async {
    if (_appliedCouponDocId != null) {
      try {
        await FirebaseFirestore.instance
            .collection('coupons')
            .doc(_appliedCouponDocId)
            .update({'usedCount': FieldValue.increment(1)});
      } catch (_) {}
    }
    await _unlockNodeForStudent(
      paymentId: res.paymentId ?? "RZP_PAID",
      paidAmount: _payableAmount,
    );
  }

  void _onRzpError(PaymentFailureResponse res) {
    _msg("भुगतान विफल: ${res.message ?? 'पुनः प्रयास करें'}");
  }

  Future<void> _unlockNodeForStudent({
    required String paymentId,
    required int paidAmount,
  }) async {
    setState(() => _processing = true);
    try {
      final expiry = DateTime.now().add(Duration(days: widget.validityDays));
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userMobile)
          .set({
        'unlockedNodes': {widget.nodeId: Timestamp.fromDate(expiry)}
      }, SetOptions(merge: true));

      await FirebaseFirestore.instance.collection('payment_receipts').add({
        'studentMobile': widget.userMobile,
        'studentName': widget.userName,
        'nodeId': widget.nodeId,
        'itemTitle': widget.nodeTitle,
        'amount': "₹$paidAmount",
        'numericAmount': paidAmount,
        'note': "Ref: $paymentId (${widget.validityDays} Days)",
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green.shade700,
          content: Text(
              "🎉 '${widget.nodeTitle}' ${widget.validityDays} दिनों के लिए अनलॉक हो गया!"),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      _msg("त्रुटि: $e");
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
                  Text(widget.nodeTitle,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A2540))),
                  const SizedBox(height: 6),
                  Text("वैधता: ${widget.validityDays} दिन",
                      style: const TextStyle(color: Colors.teal)),
                  const Divider(height: 20),
                  Text(
                    widget.description.isEmpty
                        ? "• सभी चैप्टर-वार प्रैक्टिस सेट और PDF नोट्स\n• ${widget.validityDays} दिनों तक असीमित एक्सेस"
                        : widget.description,
                    style: const TextStyle(fontSize: 14, height: 1.5),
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
                  const Text("🎁 Gift Code / Coupon Code लगाएं",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _couponCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: "Gift Code डालें",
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
                        onPressed: _processing ? null : _applyGiftCode,
                        child: const Text("Apply"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_razorpayEnabled && _razorpayKey.isNotEmpty)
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
                onPressed: _processing ? null : _startRazorpay,
                icon: const Icon(Icons.payment),
                label: Text(
                  "Pay ₹$_payableAmount via Razorpay (Auto-Unlock)",
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade800),
              ),
              child: const Text(
                "🎟 इस कोर्स को अनलॉक करने के लिए ऊपर अपना Gift / Coupon Code डालें या Help Chat में Owner से संपर्क करें।",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Color(0xFF0A2540)),
              ),
            ),
        ],
      ),
    );
  }
}

// ================= IN-APP HTML TEST RUNNER =================
class InAppHtmlTestScreen extends StatefulWidget {
  final String testId;
  final String title;
  final String? inlineHtml;

  const InAppHtmlTestScreen({
    super.key,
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
            .collection('nodes')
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
          _error = "HTML टेस्ट फ़ाइल खाली है।";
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

// ================= IN-APP PDF READER + OFFLINE VAULT =================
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
              .collection('nodes')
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
        stream:
            FirebaseFirestore.instance.collection('payment_receipts').snapshots(),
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
          ? const Center(child: Text("अभी कोई ऑफ़लाइन PDF सेव नहीं है।"))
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "${d['senderName']} (${d['senderMobile']})",
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            mine ? Colors.amber : Colors.teal),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    d['message'] ?? '',
                                    style: TextStyle(
                                        color: mine
                                            ? Colors.white
                                            : Colors.black87),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.isAdmin)
                              IconButton(
                                icon: const Icon(Icons.delete,
                                    color: Colors.red, size: 18),
                                onPressed: () => docs[i].reference.delete(),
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

// ================= OWNER GLOBAL SETTINGS HUB (RAZORPAY, GIFT CODES, BANNERS, USERS) =================
class OwnerControlHub extends StatefulWidget {
  const OwnerControlHub({super.key});

  @override
  State<OwnerControlHub> createState() => _OwnerControlHubState();
}

class _OwnerControlHubState extends State<OwnerControlHub>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Owner Global Settings"),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: "1. Razorpay व Gift Codes"),
            Tab(text: "2. Banners, Links व PIN"),
            Tab(text: "3. छात्र Block / Free Grant"),
            Tab(text: "4. कमाई व नोटिफिकेशन"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          _OwnerRazorpayAndGiftTab(),
          _OwnerBannersAndLinksTab(),
          _OwnerStudentsControlTab(),
          _OwnerEarningsAndNotifTab(),
        ],
      ),
    );
  }
}

class _OwnerRazorpayAndGiftTab extends StatefulWidget {
  const _OwnerRazorpayAndGiftTab();

  @override
  State<_OwnerRazorpayAndGiftTab> createState() =>
      _OwnerRazorpayAndGiftTabState();
}

class _OwnerRazorpayAndGiftTabState extends State<_OwnerRazorpayAndGiftTab> {
  final _rzpKeyCtrl = TextEditingController();
  bool _rzpEnabled = true;

  final _codeCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: "100");
  final _maxUsesCtrl = TextEditingController(text: "50");
  String? _selectedNodeId;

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
                const Text("Razorpay Key ID",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _rzpKeyCtrl,
                  decoration: const InputDecoration(
                      labelText: "rzp_live_... या rzp_test_...",
                      border: OutlineInputBorder()),
                ),
                SwitchListTile(
                  title: const Text("Razorpay पेमेंट चालू (ON)"),
                  value: _rzpEnabled,
                  onChanged: (v) => setState(() => _rzpEnabled = v),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('settings')
                        .doc('app_config')
                        .set({
                      'razorpayKey': _rzpKeyCtrl.text.trim(),
                      'razorpayEnabled': _rzpEnabled,
                    }, SetOptions(merge: true));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("✅ Razorpay Key सेव!")));
                    }
                  },
                  child: const Text("Save Razorpay"),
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
                const Text("🎁 नया Gift Code बनाएं",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                      labelText: "Gift Code (जैसे: SAMI100)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('nodes')
                      .where('nodeType', isEqualTo: 'folder')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedNodeId,
                      hint: const Text("किस फोल्डर के लिए (या सभी हेतु खाली)"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['title'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedNodeId = v),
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
                            labelText: "अधिकतम यूज़",
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    final c = _codeCtrl.text.trim().toUpperCase();
                    if (c.isEmpty) return;
                    await FirebaseFirestore.instance.collection('coupons').add({
                      'code': c,
                      'folderId': _selectedNodeId ?? '',
                      'discountPercent':
                          int.tryParse(_discountCtrl.text.trim()) ?? 100,
                      'maxUses': int.tryParse(_maxUsesCtrl.text.trim()) ?? 50,
                      'usedCount': 0,
                    });
                    _codeCtrl.clear();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("✅ Gift Code '$c' बन गया!")));
                    }
                  },
                  child: const Text("Gift Code बनाएं"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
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

class _OwnerBannersAndLinksTab extends StatefulWidget {
  const _OwnerBannersAndLinksTab();

  @override
  State<_OwnerBannersAndLinksTab> createState() =>
      _OwnerBannersAndLinksTabState();
}

class _OwnerBannersAndLinksTabState extends State<_OwnerBannersAndLinksTab> {
  final _b1Ctrl = TextEditingController();
  String? _b1NodeId;
  final _b2Ctrl = TextEditingController();
  String? _b2NodeId;
  final _ytCtrl = TextEditingController();
  final _tgCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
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
        _b1NodeId = f1.isEmpty ? null : f1;
        _b2Ctrl.text = (d['banner2'] ?? '').toString();
        final f2 = (d['banner2FolderId'] ?? '').toString();
        _b2NodeId = f2.isEmpty ? null : f2;
        _ytCtrl.text = (d['ytUrl'] ?? DEFAULT_YT_URL).toString();
        _tgCtrl.text = (d['tgUrl'] ?? DEFAULT_TG_URL).toString();
        _pinCtrl.text = (d['adminPin'] ?? DEFAULT_ADMIN_PIN).toString();
        _maintenance = (d['maintenanceMode'] ?? false) == true;
      });
    } else if (mounted) {
      _ytCtrl.text = DEFAULT_YT_URL;
      _tgCtrl.text = DEFAULT_TG_URL;
      _pinCtrl.text = DEFAULT_ADMIN_PIN;
    }
  }

  Future<void> _pickBanner(int slot) async {
    // Low maxWidth + compression so ANY phone photo converts under 350 KB and saves 100% reliably!
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 55,
    );
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    final b64 = base64Encode(bytes);
    if (b64.length > 850000) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("यह इमेज बहुत बड़ी है, कृपया छोटी इमेज या URL डालें")),
        );
      }
      return;
    }
    setState(() {
      if (slot == 1) _b1Ctrl.text = b64;
      if (slot == 2) _b2Ctrl.text = b64;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("✅ Banner $slot लोड हो गया! अब नीचे Save दबाएं।")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('nodes')
          .where('nodeType', isEqualTo: 'folder')
          .snapshots(),
      builder: (context, snap) {
        final folders = snap.data?.docs ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text("Banner 1 (गैलरी से चुनें या URL डालें)",
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(
              controller: _b1Ctrl,
              decoration: const InputDecoration(
                  labelText: "Banner 1 Data / URL",
                  border: OutlineInputBorder()),
            ),
            Row(
              children: [
                OutlinedButton.icon(
                    onPressed: () => _pickBanner(1),
                    icon: const Icon(Icons.image),
                    label: const Text("Banner 1 चुनें")),
                const SizedBox(width: 8),
                TextButton(
                    onPressed: () => setState(() => _b1Ctrl.clear()),
                    child: const Text("हटाएं")),
              ],
            ),
            DropdownButtonFormField<String>(
              value: _b1NodeId,
              hint: const Text("Banner 1 दबाने पर कौन-सा फोल्डर खुले?"),
              items: folders
                  .map((f) => DropdownMenuItem(
                        value: f.id,
                        child: Text(f['title'] ?? ''),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _b1NodeId = v),
            ),
            const Divider(height: 24),
            const Text("Banner 2", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(
              controller: _b2Ctrl,
              decoration: const InputDecoration(
                  labelText: "Banner 2 Data / URL",
                  border: OutlineInputBorder()),
            ),
            Row(
              children: [
                OutlinedButton.icon(
                    onPressed: () => _pickBanner(2),
                    icon: const Icon(Icons.image),
                    label: const Text("Banner 2 चुनें")),
                const SizedBox(width: 8),
                TextButton(
                    onPressed: () => setState(() => _b2Ctrl.clear()),
                    child: const Text("हटाएं")),
              ],
            ),
            DropdownButtonFormField<String>(
              value: _b2NodeId,
              hint: const Text("Banner 2 दबाने पर कौन-सा फोल्डर खुले?"),
              items: folders
                  .map((f) => DropdownMenuItem(
                        value: f.id,
                        child: Text(f['title'] ?? ''),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _b2NodeId = v),
            ),
            const Divider(height: 24),
            TextField(
              controller: _ytCtrl,
              decoration: const InputDecoration(
                  labelText: "YouTube Link", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _tgCtrl,
              decoration: const InputDecoration(
                  labelText: "Telegram Link", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pinCtrl,
              decoration: const InputDecoration(
                  labelText: "Owner Secret PIN", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passCtrl,
              decoration: const InputDecoration(
                  labelText: "नया Owner Password (बदलना हो तो)",
                  border: OutlineInputBorder()),
            ),
            SwitchListTile(
              title: const Text("Maintenance Mode"),
              value: _maintenance,
              onChanged: (v) => setState(() => _maintenance = v),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A2540),
                foregroundColor: Colors.amber,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () async {
                final map = <String, dynamic>{
                  'banner1': _b1Ctrl.text.trim(),
                  'banner1FolderId': _b1NodeId ?? '',
                  'banner2': _b2Ctrl.text.trim(),
                  'banner2FolderId': _b2NodeId ?? '',
                  'ytUrl': _ytCtrl.text.trim(),
                  'tgUrl': _tgCtrl.text.trim(),
                  'adminPin': _pinCtrl.text.trim().isEmpty
                      ? DEFAULT_ADMIN_PIN
                      : _pinCtrl.text.trim(),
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
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("✅ सभी सेटिंग्स सेव!")));
                }
              },
              icon: const Icon(Icons.save),
              label: const Text("Save All Settings"),
            ),
          ],
        );
      },
    );
  }
}

class _OwnerStudentsControlTab extends StatefulWidget {
  const _OwnerStudentsControlTab();

  @override
  State<_OwnerStudentsControlTab> createState() =>
      _OwnerStudentsControlTabState();
}

class _OwnerStudentsControlTabState extends State<_OwnerStudentsControlTab> {
  final _searchCtrl = TextEditingController();
  String _q = "";

  Future<void> _grantOrRevoke(
      BuildContext context, String mobile, String name) async {
    String? chosenNodeId;
    final daysCtrl = TextEditingController(text: "90");

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text("$name ($mobile)"),
          content: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('nodes')
                .where('nodeType', isEqualTo: 'folder')
                .snapshots(),
            builder: (context, snap) {
              final folders = snap.data?.docs ?? [];
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: chosenNodeId,
                    hint: const Text("फोल्डर चुनें"),
                    items: folders
                        .map((f) => DropdownMenuItem(
                              value: f.id,
                              child: Text(f['title'] ?? ''),
                            ))
                        .toList(),
                    onChanged: (v) => setDlg(() => chosenNodeId = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: "दिन (Validity Days)",
                        border: OutlineInputBorder()),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text("रद्द")),
            if (chosenNodeId != null)
              TextButton(
                onPressed: () async {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(mobile)
                      .set({
                    'unlockedNodes': {chosenNodeId!: FieldValue.delete()}
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text("Revoke",
                    style: TextStyle(color: Colors.red)),
              ),
            ElevatedButton(
              onPressed: chosenNodeId == null
                  ? null
                  : () async {
                      final days = int.tryParse(daysCtrl.text.trim()) ?? 90;
                      final exp = DateTime.now().add(Duration(days: days));
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(mobile)
                          .set({
                        'unlockedNodes': {
                          chosenNodeId!: Timestamp.fromDate(exp)
                        }
                      }, SetOptions(merge: true));
                      if (ctx.mounted) Navigator.pop(ctx);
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
              labelText: "नाम या मोबाइल नंबर खोजें",
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snap.data!.docs.where((d) {
                if (_q.isEmpty) return true;
                final m = d.data() as Map<String, dynamic>;
                return (m['name'] ?? '').toString().toLowerCase().contains(_q) ||
                    (m['mobile'] ?? '').toString().contains(_q);
              }).toList();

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
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("$name ($mob)",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15)),
                          Text(
                              "${d['district'] ?? ''} • Pass: ${d['password'] ?? ''}"),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0A2540),
                                  foregroundColor: Colors.amber,
                                ),
                                onPressed: () =>
                                    _grantOrRevoke(context, mob, name),
                                child: const Text("Free Course / Revoke"),
                              ),
                              OutlinedButton(
                                onPressed: () => docs[i]
                                    .reference
                                    .update({'isBlocked': !blocked}),
                                child: Text(
                                  blocked ? "Unblock" : "Block",
                                  style: TextStyle(
                                      color:
                                          blocked ? Colors.green : Colors.red),
                                ),
                              ),
                              TextButton(
                                onPressed: () => docs[i]
                                    .reference
                                    .update({'deviceId': ''}),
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

class _OwnerEarningsAndNotifTab extends StatefulWidget {
  const _OwnerEarningsAndNotifTab();

  @override
  State<_OwnerEarningsAndNotifTab> createState() =>
      _OwnerEarningsAndNotifTabState();
}

class _OwnerEarningsAndNotifTabState extends State<_OwnerEarningsAndNotifTab> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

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
                const Text("🔔 सभी छात्रों को अलर्ट संदेश भेजें",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                      labelText: "शीर्षक", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bodyCtrl,
                  decoration: const InputDecoration(
                      labelText: "संदेश", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () async {
                    if (_titleCtrl.text.trim().isEmpty) return;
                    await FirebaseFirestore.instance
                        .collection('settings')
                        .doc('app_config')
                        .set({
                      'notice':
                          "🔔 ${_titleCtrl.text.trim()}: ${_bodyCtrl.text.trim()}"
                    }, SetOptions(merge: true));
                    _titleCtrl.clear();
                    _bodyCtrl.clear();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("✅ लाइव अलर्ट जारी!")));
                    }
                  },
                  child: const Text("Send Alert"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text("कमाई और बिक्री रसीदें",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('payment_receipts')
              .snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            int total = 0;
            for (final d in docs) {
              final v = (d.data() as Map<String, dynamic>)['numericAmount'];
              if (v is int) total += v;
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text("कुल कमाई: ₹$total",
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green)),
                ),
                ...docs.map((d) {
                  final m = d.data() as Map<String, dynamic>;
                  return Card(
                    child: ListTile(
                      title: Text("${m['itemTitle']} (${m['amount']})"),
                      subtitle: Text(
                          "${m['studentName']} • ${m['studentMobile']}"),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => d.reference.delete(),
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ],
    );
  }
}
