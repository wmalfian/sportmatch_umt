import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'fancy_route.dart';
import 'match_details_screen.dart';
import 'match_model.dart';
import 'theme/app_theme.dart';
import 'widgets/liquid_glass.dart';

/// Scans a SportMatch invite QR code (`sportmatch://match/<id>`) and opens
/// the matching [MatchDetailsScreen].
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _extractMatchId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('sportmatch://match/')) {
      final id = trimmed.substring('sportmatch://match/'.length).trim();
      return id.isEmpty ? null : id;
    }
    if (!trimmed.contains('/') && !trimmed.contains(' ') && trimmed.length >= 6) {
      return trimmed;
    }
    return null;
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final rawValue = capture.barcodes.firstOrNull?.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    final matchId = _extractMatchId(rawValue);
    if (matchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not a valid SportMatch QR code.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('matches')
          .doc(matchId)
          .get();
      if (!mounted) return;

      if (!doc.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This match no longer exists.'),
            backgroundColor: AppTheme.danger,
          ),
        );
        setState(() => _isProcessing = false);
        return;
      }

      final match = MatchModel.fromFirestore(doc);
      Navigator.pushReplacement(
        context,
        FancyRoute(page: MatchDetailsScreen(match: match)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open match: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Scan Match QR',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Toggle Flash',
            icon: const Icon(Icons.flash_on_rounded, color: Colors.white),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppTheme.accent, width: 3),
              ),
            ),
          ),
          Positioned(
            bottom: 48,
            left: 24,
            right: 24,
            child: LiquidGlassCard(
              borderRadius: 20,
              enableBlur: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                _isProcessing
                    ? 'Opening match...'
                    : 'Point your camera at a friend\'s SportMatch QR code',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
