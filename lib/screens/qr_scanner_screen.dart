import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/check_in_backend_service.dart';

class QrScannerScreen extends StatefulWidget {
  final String gymId;
  final String gymName;

  const QrScannerScreen({
    super.key,
    required this.gymId,
    required this.gymName,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final CheckInBackendService _checkInService = CheckInBackendService();

  bool _isProcessing = false;
  String? _lastScannedRaw;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  String _extractUserId(String rawValue) {
    final trimmed = rawValue.trim();
    if (trimmed.startsWith('GYM_USER:')) {
      return trimmed.replaceFirst('GYM_USER:', '').trim();
    }
    return trimmed;
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.trim().isEmpty) return;

    if (rawValue.trim() == _lastScannedRaw) return;

    setState(() {
      _isProcessing = true;
      _lastScannedRaw = rawValue.trim();
    });

    final String userId = _extractUserId(rawValue);

    try {
      final String checkInId = await _checkInService.processGymCheckIn(
        userId: userId,
        gymId: widget.gymId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Check-in successful! ID: $checkInId'),
          backgroundColor: Colors.green,
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _lastScannedRaw = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Scan QR - ${widget.gymName}'),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcode,
          ),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(
                      'Processing check-in...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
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