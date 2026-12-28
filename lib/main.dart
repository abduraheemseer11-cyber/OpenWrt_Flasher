import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const UispMobileApp());

const ink = Color(0xFF0B1020);
const panel = Color(0xFF151D32);
const accent = Color(0xFF58D6C5);
const channel = MethodChannel('com.almakhdhi.uispmobile/recovery');
const secure = FlutterSecureStorage();

class UispMobileApp extends StatelessWidget {
  const UispMobileApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'UISP Mobile',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    ),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardPage(),
      const RecoveryPage(),
      const DiscoveryPage(),
      const ControllerPage()
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.hub_rounded, color: accent),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UISP Mobile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Text('مجموعة أدوات الشبكة الميدانية',
                        style: TextStyle(fontSize: 10, color: Colors.white54)),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => showAboutDialog(
                  context: context,
                  applicationName: 'UISP Mobile',
                  applicationVersion: '1.0.0',
                  children: [
                    const Text('مشروع مجتمعي مستقل. غير تابع لشركة Ubiquiti Inc. ولا معتمد منها.')
                  ],
                ),
                icon: const Icon(Icons.info_outline),
              ),
            ]),
          ),
          Expanded(child: pages[tab])
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: panel,
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.system_update_alt), label: 'الاسترداد'),
          NavigationDestination(icon: Icon(Icons.radar), label: 'اكتشاف'),
          NavigationDestination(icon: Icon(Icons.cloud_outlined), label: 'UISP'),
        ],
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF193B4A), Color(0xFF20284A)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('العمليات الميدانية',
                style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Text('شبكتك.\nبين يديك.',
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.15)),
            SizedBox(height: 10),
            Text(
              'اكتشف الأجهزة، اتصل بـ UISP، أو استعد أجهزة Ubiquiti المدعومة من ملف برنامج ثابت على هاتفك.',
              style: TextStyle(color: Colors.white70, height: 1.5),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const Text('إجراءات سريعة',
          style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      _ActionCard(
        icon: Icons.upload_file,
        title: 'استرداد البرنامج الثابت',
        subtitle: 'أرسل صورة متوافقة باستخدام استرداد TFTP',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecoveryPage())),
      ),
      _ActionCard(
        icon: Icons.bluetooth_searching,
        title: 'ابحث عن أجهزة قريبة',
        subtitle: 'امسح بحثًا عن أجهزة Bluetooth Low Energy المدعومة',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiscoveryPage())),
      ),
      _ActionCard(
        icon: Icons.cloud_sync,
        title: 'اتصل بـ UISP Controller',
        subtitle: 'استخدم رمز UISP Network API',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ControllerPage())),
      ),
      const SizedBox(height: 12),
      const Text(
        'يعتمد دعم وضع الاسترداد على طراز الجهاز الدقيق وbootloader وصورة البرنامج الثابت. تحقق دائمًا من التوافق قبل النقل.',
        style: TextStyle(color: Colors.orangeAccent, fontSize: 12, height: 1.45),
      ),
    ],
  );
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _ActionCard(
      {required this.icon, required this.title, required this.subtitle, required this.onTap});
  @override
  Widget build(BuildContext c) => Card(
        color: panel,
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.all(12),
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: .13),
            child: Icon(icon, color: accent),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60)),
          trailing: Icon(
              Directionality.of(c) == TextDirection.rtl ? Icons.chevron_left : Icons.chevron_right),
        ),
      );
}

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key});
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  final ip = TextEditingController(text: '192.168.1.20');
  String model = 'Ubiquiti عام (TFTP)';
  PlatformFile? file;
  bool busy = false;
  bool recoveryDetected = false;
  String status = 'اتصل بشبكة استرداد الجهاز، ثم افحص وضع الاسترداد.';
  final models = [
    'Ubiquiti عام (TFTP)',
    'airMAX M / AC',
    'airFiber',
    'EdgeRouter',
    'EdgeSwitch',
    'آخر / غير متأكد'
  ];

  Future<void> detectRecovery() async {
    setState(() {
      busy = true;
      status = 'جارٍ فحص ${ip.text.trim()} بحثًا عن خدمة استرداد TFTP…';
      recoveryDetected = false;
    });
    try {
      final detected = await channel.invokeMethod<bool>('probeRecovery', {'ip': ip.text.trim()}) ?? false;
      if (!mounted) return;
      setState(() {
        recoveryDetected = detected;
        status = detected
            ? 'تم اكتشاف خدمة TFTP على ${ip.text.trim()}. اختر صورة الاسترداد من هاتفك.'
            : 'لا استجابة TFTP. تأكد من وضع الاسترداد واتصال الشبكة وعنوان IP للجهاز.';
      });
    } catch (e) {
      if (mounted) setState(() => status = 'فشل فحص الاسترداد: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['bin', 'img', 'trx', 'tar', 'gz', 'fw', 'elf'],
    );
    if (picked != null && mounted) setState(() => file = picked);
  }

  Future<void> send() async {
    if (!recoveryDetected) {
      setState(() => status = 'اكشف خدمة الاسترداد قبل الرفع.');
      return;
    }
    if (file?.path == null) {
      setState(() => status = 'اختر ملف البرنامج الثابت أولًا.');
      return;
    }
    if (!RegExp(r'^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$')
        .hasMatch(ip.text.trim())) {
      setState(() => status = 'أدخل عنوان IPv4 صالحًا للجهاز.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد نقل البرنامج الثابت'),
        content: Text(
          'إرسال ${file!.name} إلى ${ip.text.trim()} باستخدام TFTP؟\n\n'
          'قد تتلف الصورة الخاطئة الجهاز بشكل دائم. تأكد من أن الصورة تطابق طراز العتاد ومراجعته بدقة.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('لقد تحققت منه')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      busy = true;
      status = 'بدء رفع TFTP… أبقِ الهاتف متصلًا بشبكة استرداد الجهاز.';
    });
    try {
      final result = await channel.invokeMethod(
          'tftpUpload', {'ip': ip.text.trim(), 'path': file!.path, 'filename': file!.name});
      setState(() => status = 'اكتمل النقل. قد يُعاد تشغيل الجهاز تلقائيًا. النتيجة: $result');
    } on PlatformException catch (e) {
      setState(() => status = 'فشل النقل: ${e.message ?? e.code}');
    } catch (e) {
      setState(() => status = 'فشل النقل: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Text('استرداد البرنامج الثابت',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text(
        'ارفع ملف برنامج ثابت محلي إلى جهاز موضوع مسبقًا في وضع استرداد TFTP.',
        style: TextStyle(color: Colors.white60, height: 1.4),
      ),
      const SizedBox(height: 20),
      _section('1  ملف الجهاز'),
      DropdownButtonFormField<String>(
        initialValue: model,
        items: models
            .map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis)))
            .toList(),
        onChanged: (v) => setState(() => model = v!),
        decoration: const InputDecoration(prefixIcon: Icon(Icons.router)),
      ),
      const SizedBox(height: 16),
      _section('2  عنوان IP للاسترداد'),
      TextField(
        controller: ip,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(prefixIcon: Icon(Icons.lan), hintText: '192.168.1.20'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: busy ? null : detectRecovery,
        icon: const Icon(Icons.radar),
        label: const Text('كشف وضع الاسترداد'),
      ),
      if (recoveryDetected)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'تم اكتشاف خدمة الاسترداد. اختر ملف برنامج ثابت مخزّنًا على هاتفك.',
                style: TextStyle(color: Colors.greenAccent, fontSize: 12),
              ),
            )
          ]),
        ),
      const SizedBox(height: 16),
      _section('3  صورة البرنامج الثابت'),
      InkWell(
        onTap: busy ? null : choose,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: .35)),
          ),
          child: Row(children: [
            const Icon(Icons.insert_drive_file_outlined, color: accent, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(file?.name ?? 'اختر البرنامج الثابت من هذا الهاتف',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    file == null
                        ? 'BIN وIMG وTRX وصيغ الصور الشائعة'
                        : _size(file!.lengthSync() ?? 0),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.folder_open, color: accent),
          ]),
        ),
      ),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber, color: Colors.orange),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'هذا يرسل طلب كتابة TFTP؛ لا يحدد أو يتحقق من صورة العتاد. يختلف IP الافتراضي وسلوك النقل بحسب الطراز. لا تستخدم أبدًا صورة مخصصة لطراز أو مراجعة عتاد مختلفة.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 12, height: 1.5),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: busy ? null : send,
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.upload),
        label: Text(busy ? 'جارٍ النقل…' : 'رفع البرنامج الثابت إلى الراوتر'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      ),
      const SizedBox(height: 14),
      Text(status, style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.5)),
    ],
  );

  String _size(int n) => '${(n / 1024 / 1024).toStringAsFixed(2)} MB';
  Widget _section(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s,
            style: const TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.bold)),
      );
}

class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({super.key});
  @override
  State<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends State<DiscoveryPage> {
  bool scanning = false;
  List<ScanResult> found = [];
  String note = 'يتطلب مسح Bluetooth إذن الأجهزة القريبة وجهاز Ubiquiti يبث BLE.';

  Future<void> scan() async {
    setState(() => scanning = true);
    try {
      if ((await Permission.bluetoothScan.request()).isDenied ||
          (await Permission.bluetoothConnect.request()).isDenied) {
        throw Exception('لم يُمنح إذن Bluetooth');
      }
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
      FlutterBluePlus.scanResults.listen((r) {
        if (mounted) setState(() => found = r);
      });
      await Future.delayed(const Duration(seconds: 12));
    } catch (e) {
      note = 'خطأ مسح Bluetooth: $e';
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Text('اكتشاف الأجهزة', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text(
        'امسح بحثًا عن إعلانات Bluetooth Low Energy القريبة. ليست كل منتجات Ubiquiti تُظهر BLE.',
        style: TextStyle(color: Colors.white60, height: 1.4),
      ),
      const SizedBox(height: 18),
      FilledButton.icon(
        onPressed: scanning ? null : scan,
        icon: Icon(scanning ? Icons.hourglass_top : Icons.bluetooth_searching),
        label: Text(scanning ? 'جارٍ المسح…' : 'مسح أجهزة Bluetooth'),
      ),
      const SizedBox(height: 12),
      Text(note, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ...found.map((r) => Card(
        color: panel,
        child: ListTile(
          leading: const Icon(Icons.bluetooth, color: accent),
          title: Text(r.device.platformName.isEmpty ? 'جهاز BLE غير معروف' : r.device.platformName),
          subtitle: Text(r.device.remoteId.str),
          trailing: Text('${r.rssi} dBm'),
        ),
      ))
    ],
  );
}

class ControllerPage extends StatefulWidget {
  const ControllerPage({super.key});
  @override
  State<ControllerPage> createState() => _ControllerPageState();
}

class _ControllerPageState extends State<ControllerPage> {
  final host = TextEditingController();
  final token = TextEditingController();
  String result = 'أدخل مضيف UISP ورمز API لاختبار اتصال المتحكم.';
  bool busy = false;

  Future<void> connect() async {
    setState(() => busy = true);
    try {
      final h = host.text.trim().replaceAll(RegExp(r'/+$'), '');
      final uri = Uri.parse('$h/nms/api/v2.1/devices');
      final t = token.text.trim();
      await secure.write(key: 'uisp_api_token', value: t);
      final r = await http
          .get(uri, headers: {'X-Auth-Token': t, 'Accept': 'application/json'})
          .timeout(const Duration(seconds: 20));
      setState(() =>
          result = 'HTTP ${r.statusCode}\n${r.body.length > 1600 ? r.body.substring(0, 1600) : r.body}');
    } catch (e) {
      setState(() => result = 'فشل الاتصال: $e');
    } finally {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Text('UISP Controller', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text(
        'اتصل بنقطة نهاية UISP Network API مستضافة ذاتيًا أو سحابية.',
        style: TextStyle(color: Colors.white60),
      ),
      const SizedBox(height: 18),
      TextField(
        controller: host,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(labelText: 'رابط المتحكم', hintText: 'https://uisp.example.com'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: token,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'رمز API', hintText: 'الصق رمز API'),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: busy ? null : connect,
        child: Text(busy ? 'جارٍ الاتصال…' : 'اختبار اتصال API'),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
        child: SelectableText(result, style: const TextStyle(fontSize: 12, height: 1.5)),
      ),
      const SizedBox(height: 12),
      const Text(
        'قد تختلف مسارات API وترويسات المصادقة بحسب إصدار UISP وإعداداته. تحقق من نقطة النهاية في وثائق Swagger الخاصة بوحدة التحكم (/nms/api-docs/).',
        style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
      ),
    ],
  );
}
