import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _manualController = TextEditingController();
  bool _handled = false;

  bool get _supportsCameraScan {
    if (kIsWeb) return true;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return true;
      default:
        return false;
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  void _returnBarcode(String value) {
    final code = value.trim();
    if (code.isEmpty) return;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC8F135);
    const text = Color(0xFFF0F0F0);
    const muted = Color(0xFF777777);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        foregroundColor: text,
        title: const Text('Scan barcode'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_supportsCameraScan)
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        onDetect: (capture) {
                          if (_handled) return;
                          final code = capture.barcodes.firstOrNull?.rawValue;
                          if (code == null || code.trim().isEmpty) return;
                          _handled = true;
                          _returnBarcode(code);
                        },
                      ),
                      Align(
                        alignment: Alignment.center,
                        child: IgnorePointer(
                          child: Container(
                            width: 250,
                            height: 120,
                            decoration: BoxDecoration(
                              border: Border.all(color: accent, width: 2),
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF171717),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2A2A2A)),
                ),
                child: const Text(
                  'Camera scanning is available on Android, iOS, and Web. You can still paste the barcode below.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _manualController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: text),
              decoration: InputDecoration(
                hintText: 'Enter barcode manually',
                hintStyle: const TextStyle(color: muted),
                filled: true,
                fillColor: const Color(0xFF171717),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: accent),
                ),
              ),
              onSubmitted: _returnBarcode,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _returnBarcode(_manualController.text),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: const Color(0xFF0E0E0E),
                  minimumSize: const Size.fromHeight(44),
                ),
                child: const Text('Use barcode'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
