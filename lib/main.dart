import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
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
    title: 'UISP Mobile', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark, scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
    home: const HomePage());
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
  int tab=0;
  @override Widget build(BuildContext context) {
    final pages=[const DashboardPage(), const RecoveryPage(), const DiscoveryPage(), const ControllerPage()];
    return Scaffold(body: SafeArea(child: Column(children:[
      Padding(padding: const EdgeInsets.fromLTRB(20,14,20,12), child: Row(children:[
        Container(width:42,height:42,decoration:BoxDecoration(color:accent.withOpacity(.14),borderRadius:BorderRadius.circular(13)),child:const Icon(Icons.hub_rounded,color:accent)),
        const SizedBox(width:12), const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('UISP Mobile',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),Text('FIELD NETWORK TOOLKIT',style:TextStyle(fontSize:9,letterSpacing:1.8,color:Colors.white54))])),
        IconButton(onPressed:()=>showAboutDialog(context:context,applicationName:'UISP Mobile',applicationVersion:'1.0.0',children:[const Text('Independent community project. Not affiliated with or endorsed by Ubiquiti Inc.')]),icon:const Icon(Icons.info_outline))
      ])), Expanded(child:pages[tab])
    ])), bottomNavigationBar:NavigationBar(backgroundColor:panel,selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const[
      NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard),label:'Home'),
      NavigationDestination(icon:Icon(Icons.system_update_alt),label:'Recovery'),
      NavigationDestination(icon:Icon(Icons.radar),label:'Discover'),
      NavigationDestination(icon:Icon(Icons.cloud_outlined),label:'UISP')])) ;
  }
}

class DashboardPage extends StatelessWidget { const DashboardPage({super.key});
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF193B4A),Color(0xFF20284A)]),borderRadius:BorderRadius.circular(22)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('FIELD OPERATIONS',style:TextStyle(color:accent,fontSize:11,fontWeight:FontWeight.bold,letterSpacing:1.5)),SizedBox(height:12),Text('Your network.\nIn your hands.',style:TextStyle(fontSize:27,fontWeight:FontWeight.w800,height:1.15)),SizedBox(height:10),Text('Discover devices, connect to UISP, or recover supported Ubiquiti hardware from a firmware file on your phone.',style:TextStyle(color:Colors.white70,height:1.5))])),
    const SizedBox(height:18), const Text('QUICK ACTIONS',style:TextStyle(fontSize:11,letterSpacing:1.5,color:Colors.white54,fontWeight:FontWeight.bold)),const SizedBox(height:10),
    _ActionCard(icon:Icons.upload_file,title:'Firmware Recovery',subtitle:'Send a compatible image using TFTP recovery',onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RecoveryPage()))),
    _ActionCard(icon:Icons.bluetooth_searching,title:'Find nearby devices',subtitle:'Scan for supported Bluetooth Low Energy devices',onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DiscoveryPage()))),
    _ActionCard(icon:Icons.cloud_sync,title:'Connect UISP Controller',subtitle:'Use your UISP Network API token',onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ControllerPage()))),
    const SizedBox(height:12),const Text('Recovery mode support depends on the exact device model, bootloader and firmware image. Always verify compatibility before transferring.',style:TextStyle(color:Colors.orangeAccent,fontSize:12,height:1.45))]);
}
class _ActionCard extends StatelessWidget { final IconData icon;final String title,subtitle;final VoidCallback onTap;const _ActionCard({required this.icon,required this.title,required this.subtitle,required this.onTap});
 @override Widget build(BuildContext c)=>Card(color:panel,margin:const EdgeInsets.only(bottom:10),child:ListTile(onTap:onTap,contentPadding:const EdgeInsets.all(12),leading:CircleAvatar(backgroundColor:accent.withOpacity(.13),child:Icon(icon,color:accent)),title:Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(subtitle,style:const TextStyle(color:Colors.white60)),trailing:const Icon(Icons.chevron_right)));}

class RecoveryPage extends StatefulWidget { const RecoveryPage({super.key}); @override State<RecoveryPage> createState()=>_RecoveryPageState(); }
class _RecoveryPageState extends State<RecoveryPage> {
 final ip=TextEditingController(text:'192.168.1.20'); String model='Generic Ubiquiti (TFTP)'; PlatformFile? file; bool busy=false; bool recoveryDetected=false; String status='Connect to the device recovery network, then check for recovery mode.';
 final models=['Generic Ubiquiti (TFTP)','airMAX M / AC','airFiber','EdgeRouter','EdgeSwitch','Other / not sure'];
 Future<void> detectRecovery() async {
  setState((){busy=true;status='Checking ${ip.text.trim()} for a TFTP recovery service…';recoveryDetected=false;});
  try {
   final detected=await channel.invokeMethod<bool>('probeRecovery',{'ip':ip.text.trim()})??false;
   if(!mounted)return;
   setState((){recoveryDetected=detected;status=detected?'TFTP service detected at ${ip.text.trim()}. Select the recovery image from your phone.':'No TFTP response. Confirm recovery mode, network connection, and device IP.';});
  } catch(e){if(mounted)setState(()=>status='Recovery check failed: $e');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> choose() async {
  // ✅ استخدام FilePicker.pickFile بدلاً من FilePicker.platform.pickFiles
  final picked = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['bin', 'img', 'trx', 'tar', 'gz', 'fw', 'elf'],
  );
  if (picked != null && mounted) setState(() => file = picked);
 }
 Future<void> send() async {
  if(!recoveryDetected){setState(()=>status='Detect the recovery service before uploading.');return;}
  if(file?.path==null){setState(()=>status='Select a firmware file first.');return;}
  if(!RegExp(r'^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$').hasMatch(ip.text.trim())){setState(()=>status='Enter a valid device IPv4 address.');return;}
  final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Confirm firmware transfer'),content:Text('Send ${file!.name} to ${ip.text.trim()} using TFTP?\n\nA wrong image can permanently damage the device. Confirm that the image matches the exact hardware model and revision.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('I verified it'))]));
  if(ok!=true)return; setState((){busy=true;status='Starting TFTP upload… Keep the phone connected to the device recovery network.';});
  try { final result=await channel.invokeMethod('tftpUpload',{'ip':ip.text.trim(),'path':file!.path,'filename':file!.name}); setState(()=>status='Transfer completed. Device may reboot automatically. Result: $result'); }
  on PlatformException catch(e){setState(()=>status='Transfer failed: ${e.message??e.code}');} catch(e){setState(()=>status='Transfer failed: $e');} finally {if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  const Text('Firmware recovery',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),const SizedBox(height:6),const Text('Upload a local firmware file to a device already placed in its TFTP recovery mode.',style:TextStyle(color:Colors.white60,height:1.4)),const SizedBox(height:20),
  _section('1  DEVICE PROFILE'),DropdownButtonFormField<String>(value:model,items:models.map((m)=>DropdownMenuItem(value:m,child:Text(m,overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>model=v!),decoration:const InputDecoration(prefixIcon:Icon(Icons.router))),
  const SizedBox(height:16),_section('2  RECOVERY IP ADDRESS'),TextField(controller:ip,keyboardType:TextInputType.number,decoration:const InputDecoration(prefixIcon:Icon(Icons.lan),hintText:'192.168.1.20')),
  const SizedBox(height:10),OutlinedButton.icon(onPressed:busy?null:detectRecovery,icon:const Icon(Icons.radar),label:const Text('Detect recovery mode')),
  if(recoveryDetected) Container(margin:const EdgeInsets.only(top:10),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Colors.green.withOpacity(.12),borderRadius:BorderRadius.circular(12)),child:const Row(children:[Icon(Icons.check_circle,color:Colors.green),SizedBox(width:8),Expanded(child:Text('Recovery service detected. Choose a firmware file stored on your phone.',style:TextStyle(color:Colors.greenAccent,fontSize:12)))])),
  const SizedBox(height:16),_section('3  FIRMWARE IMAGE'),InkWell(onTap:busy?null:choose,child:Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(16),border:Border.all(color:accent.withOpacity(.35))),child:Row(children:[const Icon(Icons.insert_drive_file_outlined,color:accent,size:30),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(file?.name??'Choose firmware from this phone',style:const TextStyle(fontWeight:FontWeight.bold)),Text(file==null?'BIN, IMG, TRX and common image formats':_size(file!.lengthSync() ?? 0),style:const TextStyle(color:Colors.white54,fontSize:12))])),const Icon(Icons.folder_open,color:accent)]))),
  const SizedBox(height:18),Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.orange.withOpacity(.09),borderRadius:BorderRadius.circular(14)),child:const Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.warning_amber,color:Colors.orange),SizedBox(width:10),Expanded(child:Text('This sends a TFTP write request; it does not identify or validate the hardware image. The default IP and transfer behavior vary by model. Never use an image intended for a different model or hardware revision.',style:TextStyle(color:Colors.orangeAccent,fontSize:12,height:1.5)))])),
  const SizedBox(height:16),FilledButton.icon(onPressed:busy?null:send,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.upload),label:Text(busy?'Transferring…':'Upload firmware to router'),style:FilledButton.styleFrom(minimumSize:const Size.fromHeight(52))),const SizedBox(height:14),Text(status,style:const TextStyle(color:Colors.white70,fontSize:12,height:1.5))]);
 String _size(int n)=>'${(n/1024/1024).toStringAsFixed(2)} MB';
 Widget _section(String s)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Text(s,style:const TextStyle(fontSize:11,color:accent,fontWeight:FontWeight.bold,letterSpacing:1.1)));
}

class DiscoveryPage extends StatefulWidget {const DiscoveryPage({super.key});@override State<DiscoveryPage> createState()=>_DiscoveryPageState();}
class _DiscoveryPageState extends State<DiscoveryPage>{bool scanning=false;List<ScanResult> found=[];String note='Bluetooth scanning requires nearby-device permission and a BLE-advertising Ubiquiti device.';
 Future<void> scan() async {setState(()=>scanning=true);try{if ((await Permission.bluetoothScan.request()).isDenied || (await Permission.bluetoothConnect.request()).isDenied) { throw Exception('Bluetooth permission was not granted'); } await FlutterBluePlus.startScan(timeout:const Duration(seconds:12));FlutterBluePlus.scanResults.listen((r){if(mounted)setState(()=>found=r);});await Future.delayed(const Duration(seconds:12));}catch(e){note='Bluetooth scan error: $e';}finally{if(mounted)setState(()=>scanning=false);}}
 @override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(18),children:[const Text('Device discovery',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),const SizedBox(height:8),const Text('Scan for nearby Bluetooth Low Energy advertisements. Not all Ubiquiti products expose BLE.',style:TextStyle(color:Colors.white60,height:1.4)),const SizedBox(height:18),FilledButton.icon(onPressed:scanning?null:scan,icon:Icon(scanning?Icons.hourglass_top:Icons.bluetooth_searching),label:Text(scanning?'Scanning…':'Scan Bluetooth devices')),const SizedBox(height:12),Text(note,style:const TextStyle(color:Colors.white54,fontSize:12)),...found.map((r)=>Card(color:panel,child:ListTile(leading:const Icon(Icons.bluetooth,color:accent),title:Text(r.device.platformName.isEmpty?'Unknown BLE device':r.device.platformName),subtitle:Text(r.device.remoteId.str),trailing:Text('${r.rssi} dBm'))))]);}

class ControllerPage extends StatefulWidget{const ControllerPage({super.key});@override State<ControllerPage> createState()=>_ControllerPageState();}
class _ControllerPageState extends State<ControllerPage>{final host=TextEditingController();final token=TextEditingController();String result='Enter your UISP host and API token to test the controller connection.';bool busy=false;
 Future<void> connect()async{setState(()=>busy=true);try{final h=host.text.trim().replaceAll(RegExp(r'/+$'),'');final uri=Uri.parse('$h/nms/api/v2.1/devices');final t=token.text.trim();await secure.write(key:'uisp_api_token',value:t);final r=await http.get(uri,headers:{'X-Auth-Token':t,'Accept':'application/json'}).timeout(const Duration(seconds:20));setState(()=>result='HTTP ${r.statusCode}\n${r.body.length>1600?r.body.substring(0,1600):r.body}');}catch(e){setState(()=>result='Connection failed: $e');}finally{setState(()=>busy=false);}}
 @override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(18),children:[const Text('UISP Controller',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),const SizedBox(height:8),const Text('Connect to a self-hosted or cloud-accessible UISP Network API endpoint.',style:TextStyle(color:Colors.white60)),const SizedBox(height:18),TextField(controller:host,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Controller URL',hintText:'https://uisp.example.com')),const SizedBox(height:12),TextField(controller:token,obscureText:true,decoration:const InputDecoration(labelText:'API token',hintText:'Paste API token')),const SizedBox(height:14),FilledButton(onPressed:busy?null:connect,child:Text(busy?'Connecting…':'Test API connection')),const SizedBox(height:16),Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(14)),child:SelectableText(result,style:const TextStyle(fontSize:12,height:1.5))),const SizedBox(height:12),const Text('API paths and authentication headers can vary by UISP release and configuration. Verify the endpoint in your controller Swagger documentation (/nms/api-docs/).',style:TextStyle(color:Colors.white54,fontSize:12,height:1.5))]);}
