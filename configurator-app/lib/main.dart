import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:cryptography/cryptography.dart';
import 'dart:convert';


// Shared encryption/decryption key between configurator and device
const String sharedKey = 'swkdHWadpK1MHZOHEVkLqzLPXVQCrKTptdVGyavsx_M';

void main() {
  runApp(const ConfiguratorApp());
}

class ConfiguratorApp extends StatelessWidget {
  const ConfiguratorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Teton Configurator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const ConfiguratorAppPage(),
    );
  }
}

class ConfiguratorAppPage extends StatefulWidget {
  const ConfiguratorAppPage({super.key});

  @override
  State<ConfiguratorAppPage> createState() => _ConfiguratorAppPageState();
}

class _ConfiguratorAppPageState extends State<ConfiguratorAppPage> {
  final _formKey = GlobalKey<FormState>();

  final _ssidController = TextEditingController();
  final _passwordController = TextEditingController();

  String? _qrData;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _ssidController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Generate the Wi-Fi QR code.
  void _generateQr() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final ssid = _ssidController.text;
    final password = _passwordController.text;

    final payload = await _encryptCredentials(ssid, password);

    setState(() {
      _qrData = payload;
    });

    if (context.mounted) {
      FocusScope.of(context).unfocus();
    }
  }

  /// Performs a symmetric encryption of the QR code payload using 
  /// the pre-shared key between device and configurator.
  Future<String> _encryptCredentials(String ssid, String password) async {
    final keyBytes = base64Url.decode(base64Url.normalize(sharedKey));

    final aes = AesGcm.with256bits();
    final secretKey = SecretKey(keyBytes);

    final plaintext = utf8.encode(jsonEncode({
      'ssid': ssid,
      'password': password,
    }));

    final encrypted = await aes.encrypt(
      plaintext,
      secretKey: secretKey,
    );

    // Includes nonce + ciphertext + authentication tag.
    final encoded = base64Url.encode(encrypted.concatenation());

    return jsonEncode({
      'v': 1,
      'data': encoded,
    });
  }

  // Invalidate an existing QR code when credentials change.
  void _onCredentialsChanged(String value) {
    if (_qrData != null) {
      setState(() {
        _qrData = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teton Configurator'),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.wifi,
                  size: 64,
                  color: Colors.blue,
                ),

                const SizedBox(height: 16),

                Text(
                  'Generate Wi-Fi QR Code',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall,
                ),

                const SizedBox(height: 8),

                Text(
                  'Enter the Wi-Fi credentials to generate '
                  'a QR code that lets the Teton device connect automatically.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),

                const SizedBox(height: 32),

                // Input form
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _ssidController,
                        decoration: const InputDecoration(
                          labelText: 'Wi-Fi Network Name (SSID)',
                          hintText: 'Enter Wi-Fi SSID',
                          prefixIcon: Icon(Icons.wifi),
                          border: OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.none,
                        autocorrect: false,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a Wi-Fi network name';
                          }
                          return null;
                        },
                        onChanged: _onCredentialsChanged,
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Wi-Fi Password',
                          hintText: 'Enter Wi-Fi password',
                          prefixIcon: const Icon(Icons.lock),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a Wi-Fi password';
                          }
                          return null;
                        },
                        onChanged: _onCredentialsChanged,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Generate button
                FilledButton.icon(
                  onPressed: _generateQr,
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Generate QR Code'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),

                const SizedBox(height: 32),

                // QR code display
                if (_qrData != null) ...[
                  const Divider(),

                  const SizedBox(height: 24),

                  const Text(
                    'Hold steady in front of Teton device',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: QrImageView(
                        data: _qrData!,
                        version: QrVersions.auto,
                        size: 240,
                        backgroundColor: Colors.white,
                        semanticsLabel: 'Wi-Fi connection QR code',
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Allow the Teton device to scan this QR code and connect to the Wi-Fi network.',
                    textAlign: TextAlign.center,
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
