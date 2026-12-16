import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Halaman pembuka aplikasi yang memutar animasi motion logo (`motion_logo.mp4`)
/// sebelum masuk ke halaman utama atau login.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  VideoPlayerController? _controller;
  Timer? _fallbackTimer;
  bool _initialized = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
    // Pengaman agar aplikasi tidak pernah tersangkut di splash jika perangkat
    // gagal mendekode video.
    _fallbackTimer = Timer(const Duration(milliseconds: 3500), _finish);
  }

  Future<void> _initVideo() async {
    try {
      final controller =
          VideoPlayerController.asset('assets/images/motion_logo.mp4');
      _controller = controller;
      await controller.initialize();
      await controller.setVolume(0);
      await controller.setLooping(false);
      if (!mounted) return;

      controller.addListener(_onVideoTick);
      setState(() => _initialized = true);
      await controller.play();
    } catch (_) {
      _fallbackTimer?.cancel();
      _fallbackTimer = Timer(const Duration(milliseconds: 600), _finish);
    }
  }

  void _onVideoTick() {
    final c = _controller;
    if (c == null || _completed) return;
    final v = c.value;
    if (!v.isInitialized) return;
    if (v.hasError) {
      _finish();
      return;
    }
    final duration = v.duration;
    // Animasi selesai di ~2 detik; tahan singkat hingga 2.8 detik lalu langsung
    // masuk ke aplikasi agar terasa cepat dan responsif.
    const maxPlayDuration = Duration(milliseconds: 2800);
    if (v.position >= maxPlayDuration ||
        (duration > Duration.zero &&
            (v.position >= duration - const Duration(milliseconds: 120) ||
                (!v.isPlaying && v.position > Duration.zero)))) {
      _completed = true;
      _finish();
    }
  }

  void _finish() {
    if (!mounted) return;
    _completed = true;
    _fallbackTimer?.cancel();
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final hasVideo = _initialized && c != null && c.value.size.width > 0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: hasVideo
            ? ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 230,
                  maxHeight: 340,
                ),
                child: AspectRatio(
                  aspectRatio: c.value.aspectRatio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(c),
                      // Haluskan tepi video ke latar putih tanpa membungkus
                      // Texture VideoPlayer dengan ShaderMask (mencegah blank di release).
                      const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment.center,
                              radius: 0.72,
                              colors: [
                                Color(0x00FFFFFF),
                                Color(0x00FFFFFF),
                                Colors.white,
                              ],
                              stops: [0.0, 0.80, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
