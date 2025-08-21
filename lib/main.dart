import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

void main() => runApp(MyApp());

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: VoiceBluetoothSerialControl(),
    );
  }
}

class VoiceBluetoothSerialControl extends StatefulWidget {
  @override
  _VoiceBluetoothSerialControlState createState() =>
      _VoiceBluetoothSerialControlState();
}

class _VoiceBluetoothSerialControlState
    extends State<VoiceBluetoothSerialControl> {
  BluetoothState _bluetoothState = BluetoothState.UNKNOWN;
  BluetoothConnection? _connection;
  bool _isConnected = false;
  bool _isConnecting = false;
  String _text = 'اضغط على أيقونة البلوتوث للاتصال';
  BluetoothDevice? _targetDevice;
  List<BluetoothDevice> _bondedDevices = [];
  Stream<Uint8List>? _inputStream;

  @override
  void initState() {
    super.initState();
    FlutterBluetoothSerial.instance.state.then((state) {
      setState(() => _bluetoothState = state);
    });
    FlutterBluetoothSerial.instance.onStateChanged().listen((state) {
      setState(() => _bluetoothState = state);
    });
    _getBondedDevices();
  }

  /// جلب الأجهزة المقترنة
  Future<void> _getBondedDevices() async {
    List<BluetoothDevice> devices =
        await FlutterBluetoothSerial.instance.getBondedDevices();
    setState(() {
      _bondedDevices = devices;
    });
  }

  /// الاتصال بالجهاز
  Future<void> _connectToDevice([BluetoothDevice? device]) async {
    setState(() {
      _isConnecting = true;
      _text = 'جاري الاتصال بالجهاز...';
    });

    BluetoothDevice? dev = device ??
        _bondedDevices.firstWhere(
          (d) => d.name == "HC-05" || d.name == "HC-06" || d.name == "BT05",
          orElse: () => BluetoothDevice(address: '', name: null),
        );

    if (dev.address == '') {
      setState(() {
        _isConnecting = false;
        _text = 'لم يتم العثور على HC-05 أو HC-06 أو أي جهاز مقترن';
      });
      return;
    }

    try {
      _connection = await BluetoothConnection.toAddress(dev.address);
      setState(() {
        _isConnected = true;
        _isConnecting = false;
        _targetDevice = dev;
        _text = 'متصل بـ ${dev.name}';
      });

      // الاستماع للبيانات القادمة
      _inputStream = _connection!.input;
      _inputStream!.listen((data) {
        String message = String.fromCharCodes(data).trim();
        if (message.isNotEmpty) {
          print('📩 Received: $message');
          setState(() {
            _text = 'البيانات المستلمة: $message';
          });
        }
      }).onDone(() {
        _handleDisconnect();
      });
    } catch (e) {
      setState(() {
        _isConnecting = false;
        _isConnected = false;
        _text = 'فشل الاتصال: $e';
      });
    }
  }

  /// إرسال الأوامر
  void _sendCommand(String command) async {
    if (_isConnected && _connection != null) {
      _connection!.output.add(Uint8List.fromList((command + '\n').codeUnits));
      await _connection!.output.allSent;
      setState(() {
        _text = 'تم إرسال الأمر: $command';
      });
    } else {
      setState(() {
        _text = '⚠️ غير متصل بأي جهاز';
      });
    }
  }

  /// قطع الاتصال
  void _disconnect() {
    if (_isConnected && _connection != null) {
      _connection!.dispose();
    }
    _handleDisconnect();
  }

  /// تحديث حالة واجهة التطبيق عند قطع الاتصال
  void _handleDisconnect() {
    setState(() {
      _isConnected = false;
      _text = 'تم قطع الاتصال';
    });
  }

  /// عرض قائمة الأجهزة المقترنة
  void _showDeviceList() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('اختر الجهاز'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _bondedDevices.length,
              itemBuilder: (BuildContext context, int index) {
                BluetoothDevice device = _bondedDevices[index];
                return ListTile(
                  title: Text(device.name ?? "Unknown"),
                  subtitle: Text(device.address),
                  onTap: () {
                    Navigator.of(context).pop();
                    _connectToDevice(device);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _getBondedDevices();
              },
              child: Text('تحديث'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('إلغاء'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('تحكم صوتي في السيرفو'),
        actions: [
          IconButton(
            icon: _isConnecting
                ? CircularProgressIndicator(color: Colors.white)
                : Icon(
                    _isConnected ? Icons.bluetooth_connected : Icons.bluetooth),
            onPressed: _isConnected ? _disconnect : () => _showDeviceList(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Container(
          padding: EdgeInsets.all(16.0),
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  _isConnected ? Icons.check_circle : Icons.error,
                  color: _isConnected ? Colors.green : Colors.red,
                ),
                title: Text(
                  _isConnected ? 'متصل' : 'غير متصل',
                  style: TextStyle(
                    color: _isConnected ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(_text),
              ),
              SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton(
                    onPressed: () => _sendCommand('L'),
                    child: Text('يسار'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _sendCommand('C'),
                    child: Text('وسط'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _sendCommand('R'),
                    child: Text('يمين'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton(
                    onPressed: () => _sendCommand('1'),
                    child: Text('زاوية 30°'),
                  ),
                  ElevatedButton(
                    onPressed: () => _sendCommand('2'),
                    child: Text('زاوية 60°'),
                  ),
                  ElevatedButton(
                    onPressed: () => _sendCommand('3'),
                    child: Text('زاوية 90°'),
                  ),
                  ElevatedButton(
                    onPressed: () => _sendCommand('S'),
                    child: Text('الحالة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
