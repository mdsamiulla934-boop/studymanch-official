import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

// ================= PERMANENT ADMIN & BRAND CONFIG =================
const String ADMIN_MOBILE = "7050964146";
const String ADMIN_PASS = "Mdsamiulla@932";
const String DEFAULT_ADMIN_PIN = "MDSami14327";
const String DEFAULT_YT_URL =
    "https://youtube.com/channel/UCH5h8ark4Ue6FTEf6Ou-iRw?si=HeyLTPcj8X757t5z";
const String DEFAULT_TG_URL = "https://t.me/studyManchofficial";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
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

// ================= SPLASH & SESSION CHECK =================
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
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
              "BPSC TRE • Bihar SCERT • Premium Test & E-Book Portal",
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

// ================= LOGIN SCREEN =================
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
      if (data['password'] != pass) {
        _msg("गलत पासवर्ड! कृपया सही पासवर्ड डालें।");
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
                    const SizedBox(height: 20),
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
        'isPaid': false,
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
                        value: "Bihar SCERT / BTBC",
                        child: Text("Bihar SCERT / BTBC")),
                    DropdownMenuItem(
                        value: "Bihar Police / SSC",
                        child: Text("Bihar Police / SSC")),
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

// ================= MAIN DASHBOARD (GS ONLINE STYLE + 5-TAP SECRET PIN FOR ADMIN ONLY) =================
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
  int _tabIndex = 0;
  late String _currentName;
  String _ytUrl = DEFAULT_YT_URL;
  String _tgUrl = DEFAULT_TG_URL;
  String _adminPin = DEFAULT_ADMIN_PIN;
  int _secretTapCount = 0;
  Timer? _secretTapResetTimer;

  @override
  void initState() {
    super.initState();
    _currentName = widget.userName;
    _listenConfig();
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
      });
    });
  }

  // Strictly ONLY works when logged in as Admin (7050964146) — 5 taps opens Secret PIN box
  void _handleAdminFiveTap() {
    if (!widget.isAdmin) return;
    _secretTapCount++;
    _secretTapResetTimer?.cancel();
    _secretTapResetTimer = Timer(const Duration(seconds: 3), () {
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
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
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
                const SnackBar(content: Text("✅ प्रोफाइल नाम अपडेट हो गया!")),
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
    final tabs = [
      HomeTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        onNavigateTab: (i) => setState(() => _tabIndex = i),
        onOpenAdminPanel: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdminControlPanel()),
        ),
      ),
      TestFoldersTab(userMobile: widget.userMobile, isAdmin: widget.isAdmin),
      EBooksTab(userMobile: widget.userMobile, isAdmin: widget.isAdmin),
      StudentHelpChatScreen(
        userMobile: widget.userMobile,
        userName: _currentName,
        isAdmin: widget.isAdmin,
      ),
      ProfileTab(
        userName: _currentName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        ytUrl: _ytUrl,
        tgUrl: _tgUrl,
        onEditProfile: _openEditProfileDialog,
        onOpenOffline: () => setState(() => _tabIndex = 2),
        onOpenChat: () => setState(() => _tabIndex = 3),
        onOpenAdmin: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdminControlPanel()),
        ),
        onLogout: _logout,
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
          IconButton(
            tooltip: "Profile",
            icon: const Icon(Icons.account_circle),
            onPressed: () => setState(() => _tabIndex = 4),
          ),
        ],
      ),
      // GS-Online Style 3-Line Drawer Menu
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
                          ? "Admin (${widget.userMobile})"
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
                      leading: const Icon(Icons.receipt_long),
                      title: const Text("Payment Receipt"),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() => _tabIndex = 4);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.chat),
                      title: const Text("Help & Chat"),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() => _tabIndex = 3);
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
                    // Side Telegram & YouTube links (like GS Online drawer)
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
      // Bottom navigation matching GS Online style: Home, Tests, E-Books, Chats, Profile
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: "Home"),
          NavigationDestination(icon: Icon(Icons.quiz), label: "Tests"),
          NavigationDestination(icon: Icon(Icons.menu_book), label: "E-Books"),
          NavigationDestination(icon: Icon(Icons.chat_bubble), label: "Chats"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

// ================= TAB 1: HOME WITH ADMIN-CONTROLLED BANNERS & QUICK CARDS =================
class HomeTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Function(int) onNavigateTab;
  final VoidCallback onOpenAdminPanel;

  const HomeTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.onNavigateTab,
    required this.onOpenAdminPanel,
  });

  Widget _buildBannerImage(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return const SizedBox.shrink();
    try {
      if (val.startsWith("data:image")) {
        final b64 = val.split(",").last;
        return Image.memory(
          base64Decode(b64),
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
      // Raw base64 string from Firestore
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('settings')
          .doc('app_config')
          .snapshots(),
      builder: (context, snap) {
        final cfg = snap.data?.data() as Map<String, dynamic>? ?? {};
        final notice = (cfg['notice'] ?? '').toString().trim();
        final banner1 = (cfg['banner1'] ?? '').toString().trim();
        final banner2 = (cfg['banner2'] ?? '').toString().trim();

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
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _buildBannerImage(banner1),
              ),
              const SizedBox(height: 12),
            ],
            if (banner2.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _buildBannerImage(banner2),
              ),
              const SizedBox(height: 14),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A2540), Color(0xFF163E6C)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "नमस्ते, $userName 👋",
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Studyमंच — टेस्ट सीरीज़, ई-बुक्स और लाइव अपडेट",
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  if (isAdmin) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: const Color(0xFF0A2540),
                      ),
                      onPressed: onOpenAdminPanel,
                      icon: const Icon(Icons.admin_panel_settings),
                      label: const Text("Admin Control Panel",
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _HomeCard(
                  icon: Icons.folder_special,
                  title: "Tests & Folders",
                  subtitle: "3-Level Test Sets",
                  color: Colors.indigo,
                  onTap: () => onNavigateTab(1),
                ),
                _HomeCard(
                  icon: Icons.menu_book,
                  title: "E-Books & PDFs",
                  subtitle: "Offline Reader",
                  color: Colors.teal,
                  onTap: () => onNavigateTab(2),
                ),
                _HomeCard(
                  icon: Icons.chat_bubble,
                  title: "Help & Chats",
                  subtitle: "समस्या भेजें",
                  color: Colors.deepOrange,
                  onTap: () => onNavigateTab(3),
                ),
                _HomeCard(
                  icon: Icons.account_circle,
                  title: "Profile & Receipt",
                  subtitle: "YT • TG • Receipt",
                  color: const Color(0xFF0A2540),
                  onTap: () => onNavigateTab(4),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HomeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _HomeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 3))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text(subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

// ================= TAB 2: 3-LEVEL TEST FOLDERS + PIN BANNER + HTML & NATIVE TESTS =================
class TestFoldersTab extends StatelessWidget {
  final String userMobile;
  final bool isAdmin;

  const TestFoldersTab({
    super.key,
    required this.userMobile,
    required this.isAdmin,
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
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "अभी कोई टेस्ट फोल्डर नहीं बना है।",
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0A2540),
                  child: Icon(Icons.folder, color: Colors.amber),
                ),
                title: Text(
                  data['name'] ?? 'Test Folder',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Text(data['subtitle'] ?? 'विषय फोल्डर खोलें'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubjectFoldersScreen(
                        mainFolderId: docs[i].id,
                        mainFolderName: data['name'] ?? 'Folder',
                        isAdmin: isAdmin,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class SubjectFoldersScreen extends StatelessWidget {
  final String mainFolderId;
  final String mainFolderName;
  final bool isAdmin;

  const SubjectFoldersScreen({
    super.key,
    required this.mainFolderId,
    required this.mainFolderName,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(mainFolderName)),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('subject_folders')
            .where('mainFolderId', isEqualTo: mainFolderId)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: Text("इस फोल्डर में अभी कोई विषय नहीं जोड़ा गया है।"),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.teal,
                    child: Icon(Icons.topic, color: Colors.white),
                  ),
                  title: Text(
                    data['name'] ?? 'Subject',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    (data['pinBanner'] ?? '').toString().isNotEmpty
                        ? "📌 Entry PIN उपलब्ध है"
                        : "चैप्टर टेस्ट देखें",
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChapterTestsScreen(
                          subjectFolderId: docs[i].id,
                          subjectName: data['name'] ?? 'Subject',
                          pinBanner: (data['pinBanner'] ?? '').toString(),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ChapterTestsScreen extends StatelessWidget {
  final String subjectFolderId;
  final String subjectName;
  final String pinBanner;

  const ChapterTestsScreen({
    super.key,
    required this.subjectFolderId,
    required this.subjectName,
    required this.pinBanner,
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
              margin: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A2540), Color(0xFF1B4965)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.vpn_key, color: Colors.amber, size: 26),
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
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chapter_tests')
                  .where('subjectFolderId', isEqualTo: subjectFolderId)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text("इस विषय में अभी कोई टेस्ट अपलोड नहीं है।"),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final type = data['type'] ?? 'html';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: type == 'html'
                              ? Colors.deepPurple
                              : Colors.orange.shade800,
                          child: Icon(
                            type == 'html' ? Icons.html : Icons.quiz,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          data['title'] ?? 'Chapter Test',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          type == 'html'
                              ? "इन-ऐप इंटरैक्टिव टेस्ट • टैप करें"
                              : "प्रैक्टिस सेट (${data['durationMinutes'] ?? 30} मिनट)",
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0A2540),
                            foregroundColor: Colors.amber,
                          ),
                          onPressed: () {
                            if (type == 'html') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => InAppHtmlTestScreen(
                                    testId: docs[i].id,
                                    title: data['title'] ?? 'Test',
                                    inlineHtml: data['htmlContent'],
                                  ),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NativePracticeTestScreen(
                                    title: data['title'] ?? 'Practice Test',
                                    durationMinutes:
                                        (data['durationMinutes'] ?? 30) as int,
                                    positiveMark:
                                        (data['positiveMark'] ?? 1.0).toDouble(),
                                    negativeMark:
                                        (data['negativeMark'] ?? 0.25)
                                            .toDouble(),
                                    questionsJson:
                                        (data['questionsJson'] ?? '[]')
                                            .toString(),
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text("Start"),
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
    _loadHtmlTest();
  }

  Future<void> _loadHtmlTest() async {
    try {
      String htmlString = widget.inlineHtml ?? '';
      if (htmlString.isEmpty) {
        final chunkSnap = await FirebaseFirestore.instance
            .collection('chapter_tests')
            .doc(widget.testId)
            .collection('chunks')
            .orderBy('index')
            .get();
        final buffer = StringBuffer();
        for (final doc in chunkSnap.docs) {
          buffer.write(doc.data()['data'] ?? '');
        }
        htmlString = buffer.toString();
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
        _error = "टेस्ट लोड करने में त्रुटि: $e";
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

// ================= NATIVE BPSC TRE-4 PRACTICE TEST ENGINE =================
class NativePracticeTestScreen extends StatefulWidget {
  final String title;
  final int durationMinutes;
  final double positiveMark;
  final double negativeMark;
  final String questionsJson;

  const NativePracticeTestScreen({
    super.key,
    required this.title,
    required this.durationMinutes,
    required this.positiveMark,
    required this.negativeMark,
    required this.questionsJson,
  });

  @override
  State<NativePracticeTestScreen> createState() =>
      _NativePracticeTestScreenState();
}

class _NativePracticeTestScreenState extends State<NativePracticeTestScreen> {
  late List<dynamic> _questions;
  final Map<int, int> _selectedAnswers = {};
  int _currentIndex = 0;
  late int _remainingSeconds;
  Timer? _timer;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    try {
      _questions = jsonDecode(widget.questionsJson) as List<dynamic>;
    } catch (_) {
      _questions = [];
    }
    _remainingSeconds = widget.durationMinutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remainingSeconds <= 0) {
        t.cancel();
        _submitTest();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _submitTest() {
    _timer?.cancel();
    setState(() => _submitted = true);
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return "$m:$s";
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: Text("इस सेट में कोई प्रश्न नहीं मिला।")),
      );
    }

    if (_submitted) {
      int correct = 0;
      int wrong = 0;
      int skipped = 0;
      for (int i = 0; i < _questions.length; i++) {
        final ans = _selectedAnswers[i];
        final right = (_questions[i]['answer'] ?? 0) as int;
        if (ans == null || ans == 4) {
          skipped++;
        } else if (ans == right) {
          correct++;
        } else {
          wrong++;
        }
      }
      final score =
          (correct * widget.positiveMark) - (wrong * widget.negativeMark);

      return Scaffold(
        appBar: AppBar(title: const Text("टेस्ट परिणाम व व्याख्या")),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFF0A2540),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text("आपका कुल स्कोर",
                        style: TextStyle(color: Colors.white70)),
                    Text(
                      "${score.toStringAsFixed(2)} / ${(_questions.length * widget.positiveMark).toStringAsFixed(2)}",
                      style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text("✅ सही: $correct",
                            style: const TextStyle(color: Colors.greenAccent)),
                        Text("❌ गलत: $wrong",
                            style: const TextStyle(color: Colors.redAccent)),
                        Text("⏭ छोड़े: $skipped",
                            style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text("सभी प्रश्नों की विस्तृत व्याख्या:",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ...List.generate(_questions.length, (i) {
              final q = _questions[i];
              final opts = List<String>.from(q['options'] ?? []);
              final right = (q['answer'] ?? 0) as int;
              final userAns = _selectedAnswers[i];
              final isRight = userAns == right;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("प्र. ${i + 1}: ${q['q']}",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...List.generate(opts.length, (oi) {
                        Color bg = Colors.transparent;
                        if (oi == right) bg = Colors.green.shade100;
                        if (oi == userAns && !isRight) {
                          bg = Colors.red.shade100;
                        }
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(opts[oi]),
                        );
                      }),
                      if ((q['explanation'] ?? '').toString().isNotEmpty) ...[
                        const Divider(),
                        Text(
                          "💡 व्याख्या: ${q['explanation']}",
                          style: const TextStyle(
                              color: Color(0xFF0A2540),
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    }

    final q = _questions[_currentIndex];
    final options = List<String>.from(q['options'] ?? []);
    if (options.length == 4) {
      options.add("(E) प्रयास नहीं किया");
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "⏱ ${_formatTime(_remainingSeconds)}",
                style: const TextStyle(
                    color: Color(0xFF0A2540), fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "प्रश्न ${_currentIndex + 1} / ${_questions.length}  (सही: +${widget.positiveMark}, गलत: -${widget.negativeMark})",
              style: const TextStyle(
                  color: Colors.grey, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  q['q'] ?? '',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: options.length,
                itemBuilder: (context, oi) {
                  final selected = _selectedAnswers[_currentIndex] == oi;
                  return Card(
                    color:
                        selected ? const Color(0xFF0A2540) : Colors.white,
                    child: ListTile(
                      title: Text(
                        options[oi],
                        style: TextStyle(
                          color: selected ? Colors.amber : Colors.black87,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedAnswers[_currentIndex] = oi;
                        });
                      },
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentIndex > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _currentIndex--),
                    child: const Text("पिछला"),
                  )
                else
                  const SizedBox(width: 80),
                if (_currentIndex < _questions.length - 1)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: () => setState(() => _currentIndex++),
                    child: const Text("Save & Next"),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _submitTest,
                    child: const Text("Final Submit करें"),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ================= TAB 3: E-BOOKS + OFFLINE VAULT =================
class EBooksTab extends StatefulWidget {
  final String userMobile;
  final bool isAdmin;

  const EBooksTab({
    super.key,
    required this.userMobile,
    required this.isAdmin,
  });

  @override
  State<EBooksTab> createState() => _EBooksTabState();
}

class _EBooksTabState extends State<EBooksTab> {
  final Set<String> _downloadingIds = {};

  Future<Directory> _getVaultDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final vault = Directory('${appDir.path}/studymanch_vault');
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  Future<bool> _isDownloaded(String ebookId) async {
    final vault = await _getVaultDir();
    return File('${vault.path}/$ebookId.pdf').exists();
  }

  Future<void> _downloadAndOpen(
      String ebookId, String title, String? pdfUrl) async {
    setState(() => _downloadingIds.add(ebookId));
    try {
      final vault = await _getVaultDir();
      final outFile = File('${vault.path}/$ebookId.pdf');

      if (!await outFile.exists()) {
        if (pdfUrl != null && pdfUrl.trim().isNotEmpty) {
          String fetchUrl = pdfUrl.trim();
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
              .collection('ebooks')
              .doc(ebookId)
              .collection('chunks')
              .orderBy('index')
              .get();
          final buffer = StringBuffer();
          for (final d in chunkSnap.docs) {
            buffer.write(d.data()['data'] ?? '');
          }
          final bytes = base64Decode(buffer.toString());
          await outFile.writeAsBytes(bytes);
        }

        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList('offline_ebooks') ?? [];
        final entry = jsonEncode({
          'id': ebookId,
          'title': title,
          'path': outFile.path,
        });
        if (!list.any((e) => e.contains(ebookId))) {
          list.add(entry);
          await prefs.setStringList('offline_ebooks', list);
        }
      }

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => InAppPdfReaderScreen(
            title: title,
            localPdfPath: outFile.path,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("PDF लोड त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(ebookId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('ebooks')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text("अभी कोई E-Book अपलोड नहीं है।"),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final id = docs[i].id;
            final title = data['title'] ?? 'E-Book';
            final subject = data['subject'] ?? 'General';
            final isBusy = _downloadingIds.contains(id);

            return FutureBuilder<bool>(
              future: _isDownloaded(id),
              builder: (context, dlSnap) {
                final downloaded = dlSnap.data ?? false;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.redAccent,
                      child: Icon(Icons.picture_as_pdf, color: Colors.white),
                    ),
                    title: Text(title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        "$subject • ${downloaded ? '✅ Offline Saved' : 'In-App PDF'}"),
                    trailing: isBusy
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: downloaded
                                  ? Colors.green.shade700
                                  : const Color(0xFF0A2540),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () =>
                                _downloadAndOpen(id, title, data['pdfUrl']),
                            icon: Icon(
                                downloaded
                                    ? Icons.chrome_reader_mode
                                    : Icons.download,
                                size: 18),
                            label: Text(downloaded ? "Read" : "Offline"),
                          ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class InAppPdfReaderScreen extends StatelessWidget {
  final String title;
  final String localPdfPath;

  const InAppPdfReaderScreen({
    super.key,
    required this.title,
    required this.localPdfPath,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SfPdfViewer.file(
        File(localPdfPath),
        canShowScrollHead: true,
        canShowScrollStatus: true,
      ),
    );
  }
}

// ================= TAB 4: STUDENT HELP CHAT (STUDENT -> ADMIN INBOX) =================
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
  bool _sending = false;

  Future<void> _sendMessage() async {
    final txt = _msgCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() => _sending = true);
    try {
      await FirebaseFirestore.instance.collection('help_chats').add({
        'senderMobile': widget.userMobile,
        'senderName': widget.userName,
        'isAdminSender': widget.isAdmin,
        'message': txt,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _msgCtrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("त्रुटि: $e")));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: const Color(0xFF0A2540).withOpacity(0.08),
          child: Text(
            widget.isAdmin
                ? "Admin Help Inbox — सभी छात्रों की समस्याएं यहाँ दिखती हैं"
                : "हेल्पलाइन चैट — अपनी समस्या लिखें, Admin को सीधे दिखेगी",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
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
              final docs = snap.data!.docs.where((doc) {
                if (widget.isAdmin) return true;
                final d = doc.data() as Map<String, dynamic>;
                return (d['senderMobile'] ?? '') == widget.userMobile;
              }).toList();

              if (docs.isEmpty) {
                return const Center(
                  child: Text("कोई संदेश नहीं है। नीचे अपनी समस्या लिखें।"),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final d = docs[i].data() as Map<String, dynamic>;
                  final sName = d['senderName'] ?? 'User';
                  final sMob = d['senderMobile'] ?? '';
                  final text = d['message'] ?? '';
                  final isMine = sMob == widget.userMobile;

                  return Align(
                    alignment:
                        isMine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78),
                      decoration: BoxDecoration(
                        color:
                            isMine ? const Color(0xFF0A2540) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 4)
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "$sName ($sMob)",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isMine ? Colors.amber : Colors.teal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            text,
                            style: TextStyle(
                              color: isMine ? Colors.white : Colors.black87,
                              fontSize: 14,
                            ),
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
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    decoration: const InputDecoration(
                      hintText: "अपनी समस्या या संदेश लिखें...",
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540)),
                  onPressed: _sending ? null : _sendMessage,
                  icon: const Icon(Icons.send, color: Colors.amber),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ================= TAB 5: PROFILE (EDIT PROFILE, YT, TG, PAYMENT RECEIPT, LOGOUT) =================
class ProfileTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final String ytUrl;
  final String tgUrl;
  final VoidCallback onEditProfile;
  final VoidCallback onOpenOffline;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenAdmin;
  final VoidCallback onLogout;

  const ProfileTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.ytUrl,
    required this.tgUrl,
    required this.onEditProfile,
    required this.onOpenOffline,
    required this.onOpenChat,
    required this.onOpenAdmin,
    required this.onLogout,
  });

  Future<void> _openUrl(BuildContext context, String rawUrl) async {
    String url = rawUrl.trim();
    if (url.isEmpty) return;
    if (!url.startsWith("http://") && !url.startsWith("https://")) {
      url = "https://$url";
    }
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("लिंक खोलने में समस्या आई")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: const Color(0xFF0A2540),
                  child: Text(
                    userName.isNotEmpty ? userName[0].toUpperCase() : "S",
                    style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 24,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(userName,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      Text("Mobile: $userMobile",
                          style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: "Edit Profile",
                  icon: const Icon(Icons.edit, color: Color(0xFF0A2540)),
                  onPressed: onEditProfile,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.edit, color: Color(0xFF0A2540)),
                title: const Text("Edit Profile"),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: onEditProfile,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.offline_pin, color: Colors.green),
                title: const Text("Offline Downloads"),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: onOpenOffline,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.chat_bubble, color: Colors.deepOrange),
                title: const Text("Help & Chat"),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: onOpenChat,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.telegram, color: Colors.blue),
                title: const Text("Telegram"),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _openUrl(context, tgUrl),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.play_circle_fill, color: Colors.red),
                title: const Text("Youtube"),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _openUrl(context, ytUrl),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Payment Receipt Card (Admin-assigned receipts appear here)
        const Text("Payment Receipt",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('payment_receipts')
              .snapshots(),
          builder: (context, snap) {
            final allDocs = snap.data?.docs ?? [];
            final myReceipts = allDocs.where((doc) {
              if (isAdmin) return true;
              final d = doc.data() as Map<String, dynamic>;
              return (d['studentMobile'] ?? '') == userMobile;
            }).toList();

            if (myReceipts.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: const Text(
                    "अभी कोई Payment Receipt जारी नहीं हुई है।",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              );
            }

            return Column(
              children: myReceipts.map((doc) {
                final r = doc.data() as Map<String, dynamic>;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF0A2540),
                      child: Icon(Icons.receipt_long, color: Colors.amber),
                    ),
                    title: Text(r['itemTitle'] ?? 'Payment Receipt',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        "Student: ${r['studentMobile'] ?? ''} • Amount: ${r['amount'] ?? ''}\nRef/Note: ${r['note'] ?? ''}"),
                  ),
                );
              }).toList(),
            );
          },
        ),
        if (isAdmin) ...[
          const SizedBox(height: 12),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A2540),
              foregroundColor: Colors.amber,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: onOpenAdmin,
            icon: const Icon(Icons.admin_panel_settings),
            label: const Text("Admin Control Panel"),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout, color: Colors.red),
          label: const Text("Logout", style: TextStyle(color: Colors.red)),
        ),
      ],
    );
  }
}

// ================= ADMIN CONTROL PANEL =================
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
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin Control Panel"),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: "1. टेस्ट व फोल्डर"),
            Tab(text: "2. E-Book PDF"),
            Tab(text: "3. Banners, Links & PIN"),
            Tab(text: "4. Receipt व छात्र"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          _AdminTestsManager(),
          _AdminEbookManager(),
          _AdminBannersLinksPinManager(),
          _AdminReceiptsStudentsManager(),
        ],
      ),
    );
  }
}

// ADMIN TAB 1: 3-LEVEL FOLDERS + PIN BANNER + HTML FILE UPLOAD
class _AdminTestsManager extends StatefulWidget {
  const _AdminTestsManager();

  @override
  State<_AdminTestsManager> createState() => _AdminTestsManagerState();
}

class _AdminTestsManagerState extends State<_AdminTestsManager> {
  final _mainFolderCtrl = TextEditingController();
  final _subFolderCtrl = TextEditingController();
  final _pinBannerCtrl = TextEditingController();
  final _testTitleCtrl = TextEditingController();
  String? _selectedMainFolderId;
  String? _selectedSubjectFolderId;
  bool _uploading = false;

  Future<void> _createMainFolder() async {
    if (_mainFolderCtrl.text.trim().isEmpty) return;
    await FirebaseFirestore.instance.collection('main_folders').add({
      'name': _mainFolderCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _mainFolderCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("मुख्य फोल्डर बन गया!")));
    }
  }

  Future<void> _createSubjectFolder() async {
    if (_selectedMainFolderId == null || _subFolderCtrl.text.trim().isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('subject_folders').add({
      'mainFolderId': _selectedMainFolderId,
      'name': _subFolderCtrl.text.trim(),
      'pinBanner': _pinBannerCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _subFolderCtrl.clear();
    _pinBannerCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("विषय फोल्डर व PIN बैनर सेव!")));
    }
  }

  Future<void> _uploadHtmlTestFile() async {
    if (_selectedSubjectFolderId == null ||
        _testTitleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("पहले विषय फोल्डर चुनें और टेस्ट का नाम लिखें")),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['html', 'htm'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final file = File(result.files.single.path!);
      final htmlContent = await file.readAsString();

      final docRef =
          await FirebaseFirestore.instance.collection('chapter_tests').add({
        'subjectFolderId': _selectedSubjectFolderId,
        'title': _testTitleCtrl.text.trim(),
        'type': 'html',
        'htmlContent': htmlContent.length < 700000 ? htmlContent : '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (htmlContent.length >= 700000) {
        const chunkSize = 600000;
        int index = 0;
        for (int i = 0; i < htmlContent.length; i += chunkSize) {
          final end = (i + chunkSize < htmlContent.length)
              ? i + chunkSize
              : htmlContent.length;
          await docRef.collection('chunks').add({
            'index': index++,
            'data': htmlContent.substring(i, end),
          });
        }
      }

      _testTitleCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ HTML टेस्ट अपलोड हो गया!")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("अपलोड त्रुटि: $e")));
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
                const Text("चरण 1: मुख्य फोल्डर बनाएं",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _mainFolderCtrl,
                  decoration: const InputDecoration(
                    labelText: "मुख्य फोल्डर का नाम",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _createMainFolder,
                  child: const Text("मुख्य फोल्डर सेव करें"),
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
                const Text("चरण 2: विषय फोल्डर व Entry PIN बैनर",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('main_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedMainFolderId,
                      hint: const Text("मुख्य फोल्डर चुनें"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedMainFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _subFolderCtrl,
                  decoration: const InputDecoration(
                    labelText: "विषय का नाम",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pinBannerCtrl,
                  decoration: const InputDecoration(
                    labelText: "ऊपर दिखने वाला Entry PIN बैनर",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _createSubjectFolder,
                  child: const Text("विषय फोल्डर सेव करें"),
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
                const Text("चरण 3: विषय में HTML टेस्ट फ़ाइल अपलोड करें",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('subject_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedSubjectFolderId,
                      hint: const Text("विषय फोल्डर चुनें"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedSubjectFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _testTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: "टेस्ट का नाम",
                    border: OutlineInputBorder(),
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
                    onPressed: _uploading ? null : _uploadHtmlTestFile,
                    icon: const Icon(Icons.upload_file),
                    label: Text(_uploading
                        ? "अपलोड हो रहा है..."
                        : ".HTML टेस्ट फ़ाइल चुनें व अपलोड करें"),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ADMIN TAB 2: E-BOOK PDF UPLOAD
class _AdminEbookManager extends StatefulWidget {
  const _AdminEbookManager();

  @override
  State<_AdminEbookManager> createState() => _AdminEbookManagerState();
}

class _AdminEbookManagerState extends State<_AdminEbookManager> {
  final _titleCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _driveUrlCtrl = TextEditingController();
  bool _uploading = false;

  Future<void> _uploadPdfFromPhone() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("पहले E-Book का नाम लिखें")),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final file = File(result.files.single.path!);
      final bytes = await file.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("8 MB से बड़ी PDF के लिए नीचे Drive लिंक डालें")),
        );
        return;
      }

      final base64Str = base64Encode(bytes);
      final docRef = await FirebaseFirestore.instance.collection('ebooks').add({
        'title': _titleCtrl.text.trim(),
        'subject': _subjectCtrl.text.trim().isEmpty
            ? 'General'
            : _subjectCtrl.text.trim(),
        'pdfUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      const chunkSize = 600000;
      int index = 0;
      for (int i = 0; i < base64Str.length; i += chunkSize) {
        final end = (i + chunkSize < base64Str.length)
            ? i + chunkSize
            : base64Str.length;
        await docRef.collection('chunks').add({
          'index': index++,
          'data': base64Str.substring(i, end),
        });
      }

      _titleCtrl.clear();
      _subjectCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ E-Book PDF अपलोड हो गई!")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _saveLargePdfLink() async {
    if (_titleCtrl.text.trim().isEmpty || _driveUrlCtrl.text.trim().isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('ebooks').add({
      'title': _titleCtrl.text.trim(),
      'subject':
          _subjectCtrl.text.trim().isEmpty ? 'General' : _subjectCtrl.text.trim(),
      'pdfUrl': _driveUrlCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _titleCtrl.clear();
    _driveUrlCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ PDF लिंक सेव हो गया!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: "E-Book / PDF शीर्षक *",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _subjectCtrl,
          decoration: const InputDecoration(
            labelText: "विषय / श्रेणी",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0A2540),
            foregroundColor: Colors.amber,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _uploading ? null : _uploadPdfFromPhone,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(_uploading
              ? "PDF अपलोड हो रहा है..."
              : "फोन से PDF अपलोड करें (8 MB तक)"),
        ),
        const Divider(height: 30),
        const Text("या बड़ी PDF के लिए Google Drive लिंक:",
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: _driveUrlCtrl,
          decoration: const InputDecoration(
            labelText: "Google Drive PDF Share Link",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _saveLargePdfLink,
          child: const Text("बड़ी PDF लिंक सेव करें"),
        ),
      ],
    );
  }
}

// ADMIN TAB 3: HOME BANNERS (PICK IMAGE OR URL), YT/TG LINKS, SECRET PIN, PASS, NOTICE
class _AdminBannersLinksPinManager extends StatefulWidget {
  const _AdminBannersLinksPinManager();

  @override
  State<_AdminBannersLinksPinManager> createState() =>
      _AdminBannersLinksPinManagerState();
}

class _AdminBannersLinksPinManagerState
    extends State<_AdminBannersLinksPinManager> {
  final _banner1Ctrl = TextEditingController();
  final _banner2Ctrl = TextEditingController();
  final _ytUrlCtrl = TextEditingController();
  final _tgUrlCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _noticeCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('app_config')
          .get();
      if (doc.exists && mounted) {
        final d = doc.data()!;
        _banner1Ctrl.text = (d['banner1'] ?? '').toString();
        _banner2Ctrl.text = (d['banner2'] ?? '').toString();
        _ytUrlCtrl.text = (d['ytUrl'] ?? DEFAULT_YT_URL).toString();
        _tgUrlCtrl.text = (d['tgUrl'] ?? DEFAULT_TG_URL).toString();
        _newPinCtrl.text = (d['adminPin'] ?? DEFAULT_ADMIN_PIN).toString();
        _noticeCtrl.text = (d['notice'] ?? '').toString();
      } else if (mounted) {
        _ytUrlCtrl.text = DEFAULT_YT_URL;
        _tgUrlCtrl.text = DEFAULT_TG_URL;
        _newPinCtrl.text = DEFAULT_ADMIN_PIN;
      }
    } catch (_) {}
  }

  Future<void> _pickBannerImage(int slot) async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 65);
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    final b64 = base64Encode(bytes);
    if (b64.length > 750000) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("बैनर इमेज बड़ी है—छोटी इमेज या इमेज URL डालें")),
        );
      }
      return;
    }
    setState(() {
      if (slot == 1) {
        _banner1Ctrl.text = b64;
      } else {
        _banner2Ctrl.text = b64;
      }
    });
  }

  Future<void> _saveAll() async {
    final map = <String, dynamic>{
      'banner1': _banner1Ctrl.text.trim(),
      'banner2': _banner2Ctrl.text.trim(),
      'ytUrl': _ytUrlCtrl.text.trim(),
      'tgUrl': _tgUrlCtrl.text.trim(),
      'adminPin': _newPinCtrl.text.trim().isEmpty
          ? DEFAULT_ADMIN_PIN
          : _newPinCtrl.text.trim(),
      'notice': _noticeCtrl.text.trim(),
    };
    if (_newPassCtrl.text.trim().isNotEmpty) {
      map['adminPass'] = _newPassCtrl.text.trim();
    }

    await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .set(map, SetOptions(merge: true));

    _newPassCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ बैनर, लिंक, PIN व सेटिंग्स सेव!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text("Home Banner 1 (नया टेस्ट / बैच / सूचना बैनर)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        TextField(
          controller: _banner1Ctrl,
          decoration: const InputDecoration(
              labelText: "Banner 1 Image URL या गैलरी से चुनें",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickBannerImage(1),
              icon: const Icon(Icons.image),
              label: const Text("Banner 1 चुनें"),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() => _banner1Ctrl.clear()),
              child: const Text("हटाएं"),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text("Home Banner 2 (दूसरा प्रचार / नोटिस बैनर)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        TextField(
          controller: _banner2Ctrl,
          decoration: const InputDecoration(
              labelText: "Banner 2 Image URL या गैलरी से चुनें",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _pickBannerImage(2),
              icon: const Icon(Icons.image),
              label: const Text("Banner 2 चुनें"),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() => _banner2Ctrl.clear()),
              child: const Text("हटाएं"),
            ),
          ],
        ),
        const Divider(height: 28),
        const Text("YouTube, Telegram लिंक, गुप्त PIN व पासवर्ड",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        TextField(
          controller: _ytUrlCtrl,
          decoration: const InputDecoration(
              labelText: "YouTube Channel लिंक", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _tgUrlCtrl,
          decoration: const InputDecoration(
              labelText: "Telegram Group / Channel लिंक",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _newPinCtrl,
          decoration: const InputDecoration(
              labelText: "गुप्त PIN (5 क्लिक पर खुलने वाला)",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _newPassCtrl,
          decoration: const InputDecoration(
              labelText: "नया Admin Password (बदलना हो तो लिखें)",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _noticeCtrl,
          decoration: const InputDecoration(
              labelText: "होम नोटिस टेक्स्ट (खाली छोड़ने पर नहीं दिखेगा)",
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0A2540),
            foregroundColor: Colors.amber,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _saveAll,
          icon: const Icon(Icons.save),
          label: const Text("सभी सेटिंग्स सेव करें"),
        ),
      ],
    );
  }
}

// ADMIN TAB 4: ISSUE PAYMENT RECEIPT TO STUDENT + STUDENTS DEVICE RESET
class _AdminReceiptsStudentsManager extends StatefulWidget {
  const _AdminReceiptsStudentsManager();

  @override
  State<_AdminReceiptsStudentsManager> createState() =>
      _AdminReceiptsStudentsManagerState();
}

class _AdminReceiptsStudentsManagerState
    extends State<_AdminReceiptsStudentsManager> {
  final _stuMobileCtrl = TextEditingController();
  final _itemTitleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  Future<void> _issueReceipt() async {
    final mob = _stuMobileCtrl.text.trim();
    final title = _itemTitleCtrl.text.trim();
    if (mob.isEmpty || title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("छात्र का मोबाइल नंबर और आइटम/बैच/PDF नाम लिखें")),
      );
      return;
    }
    await FirebaseFirestore.instance.collection('payment_receipts').add({
      'studentMobile': mob,
      'itemTitle': title,
      'amount': _amountCtrl.text.trim(),
      'note': _noteCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _stuMobileCtrl.clear();
    _itemTitleCtrl.clear();
    _amountCtrl.clear();
    _noteCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("✅ छात्र की Profile में Payment Receipt जुड़ गई!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("छात्र के लिए Payment Receipt जारी करें",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                TextField(
                  controller: _stuMobileCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: "छात्र का मोबाइल नंबर *",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _itemTitleCtrl,
                  decoration: const InputDecoration(
                      labelText: "बैच / टेस्ट / PDF का नाम *",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amountCtrl,
                  decoration: const InputDecoration(
                      labelText: "राशि / विवरण (अपने अनुसार)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                      labelText: "रसीद नोट / UTR / संदर्भ",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: _issueReceipt,
                  icon: const Icon(Icons.receipt_long),
                  label: const Text("Receipt जारी करें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text("रजिस्टर छात्र व Device Lock",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('users').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snap.data!.docs;
            if (docs.isEmpty) {
              return const Text("अभी कोई छात्र रजिस्टर नहीं है।");
            }
            return Column(
              children: docs.map((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    title: Text("${d['name']} (${d['mobile']})"),
                    subtitle: Text(
                        "${d['district']} • ${d['examGoal']} • Pass: ${d['password']}"),
                    trailing: TextButton(
                      onPressed: () async {
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(doc.id)
                            .update({'deviceId': ''});
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text("Device Lock रीसेट हो गया!")),
                          );
                        }
                      },
                      child: const Text("Reset Device"),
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
