import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/features/matches/screens/match_details_screen.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';

/// Scans a SportMatch invite QR code (`sportmatch://match/<id>`) or accepts a
/// pasted match code/link and opens the corresponding [MatchDetailsScreen].
class QrScannerScreen extends StatefulWidget {
  final bool isEmbedded;
  final bool isActive;
  final VoidCallback? onClose;

  const QrScannerScreen({
    super.key,
    this.isEmbedded = false,
    this.isActive = true,
    this.onClose,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _controller = MobileScannerController(
    autoStart: !widget.isEmbedded || widget.isActive,
  );
  bool _isProcessing = false;
  DateTime? _lastInvalidScanAt;

  @override
  void didUpdateWidget(covariant QrScannerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isEmbedded && oldWidget.isActive != widget.isActive) {
      if (widget.isActive) {
        _isProcessing = false;
        _controller.start();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _extractMatchId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('sportmatch://match/')) {
      final idx = trimmed.indexOf('sportmatch://match/');
      final tail = trimmed.substring(idx + 'sportmatch://match/'.length);
      final id = tail.split(RegExp(r'[\s\n]')).first.trim();
      return id.isEmpty ? null : id;
    }
    if (!trimmed.contains('/') && !trimmed.contains(' ') && trimmed.length >= 6) {
      return trimmed;
    }
    return null;
  }

  Future<void> _openMatchById(String matchId) async {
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
      if (widget.isEmbedded) {
        await _controller.stop();
        if (!mounted) return;
        await Navigator.push(
          context,
          FancyRoute(page: MatchDetailsScreen(match: match)),
        );
        if (mounted) {
          setState(() => _isProcessing = false);
          if (widget.isActive) {
            await _controller.start();
          }
        }
      } else {
        Navigator.pushReplacement(
          context,
          FancyRoute(page: MatchDetailsScreen(match: match)),
        );
      }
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

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing || !widget.isActive) return;
    final rawValue = capture.barcodes.firstOrNull?.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    final matchId = _extractMatchId(rawValue);
    if (matchId == null) {
      final now = DateTime.now();
      if (_lastInvalidScanAt == null ||
          now.difference(_lastInvalidScanAt!).inMilliseconds > 2500) {
        _lastInvalidScanAt = now;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Not a valid SportMatch QR code.'),
            backgroundColor: AppTheme.warning,
          ),
        );
      }
      return;
    }

    await _openMatchById(matchId);
  }

  Future<void> _showEnterInviteCodeDialog() async {
    final controller = TextEditingController();
    String? errorMsg;

    final String? matchId = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Enter Invite Code'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste a shared SportMatch link or match ID to open private or public matches:',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Match Code or Link',
                      hintText: 'sportmatch://match/...',
                      errorText: errorMsg,
                      prefixIcon: const Icon(Icons.vpn_key_outlined),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final parsed = _extractMatchId(controller.text);
                    if (parsed == null) {
                      setDialogState(
                        () => errorMsg = 'Enter a valid SportMatch code or link.',
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, parsed);
                  },
                  child: const Text('Open'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (matchId != null && mounted) {
      await _openMatchById(matchId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isEmbedded || widget.onClose != null,
        leading: (widget.isEmbedded && widget.onClose != null)
            ? IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: widget.onClose,
              )
            : null,
        title: const Text(
          'Scan Match QR',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Enter Invite Code',
            icon: const Icon(Icons.keyboard_rounded, color: Colors.white),
            onPressed: _showEnterInviteCodeDialog,
          ),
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
            errorBuilder: (context, error) {
              return Container(
                color: const Color(0xFF0A0C10),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(28),
                child: LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.no_photography_outlined,
                        size: 52,
                        color: AppTheme.warning,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Camera Permission Needed',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Allow camera access in your device settings to scan QR codes, or paste an invite code below.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => _controller.start(),
                              child: const Text('Retry Camera'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _showEnterInviteCodeDialog,
                              child: const Text('Enter Code'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Center(
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppTheme.accent, width: 3),
                ),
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
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isProcessing
                          ? 'Opening match...'
                          : 'Point camera at a SportMatch QR code',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _isProcessing ? null : _showEnterInviteCodeDialog,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Enter Code',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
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
