import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

/// Plays a YouTube video inside an inline-enabled WebView on iOS (`WKWebView`)
/// and Android without triggering Universal Links or leaving the app.
class IosSafeYoutubeWebView extends StatefulWidget {
  final String videoId;
  final bool autoPlay;

  const IosSafeYoutubeWebView({
    super.key,
    required this.videoId,
    this.autoPlay = true,
  });

  @override
  State<IosSafeYoutubeWebView> createState() => _IosSafeYoutubeWebViewState();
}

class _IosSafeYoutubeWebViewState extends State<IosSafeYoutubeWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    _loadVideo();
  }

  @override
  void didUpdateWidget(covariant IosSafeYoutubeWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _loadVideo();
    }
  }

  WebViewController _createController() {
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else if (WebViewPlatform.instance is AndroidWebViewPlatform) {
      params = AndroidWebViewControllerCreationParams();
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _hasError = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            log('IosSafeYoutubeWebView error: ${error.description} (main=${error.isForMainFrame})');
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _isLoading = false;
                _hasError = true;
              });
            }
          },
          onNavigationRequest: (request) =>
              _decideNavigation(request.url),
        ),
      );

    if (controller.platform is AndroidWebViewController) {
      (controller.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }

    return controller;
  }

  NavigationDecision _decideNavigation(String rawUrl) {
    final lower = rawUrl.trim().toLowerCase();
    // Block deep links & external YouTube watch/channel URLs so iOS never exits app.
    if (lower.startsWith('youtube://') ||
        lower.startsWith('vnd.youtube://') ||
        lower.contains('youtu.be/') ||
        lower.contains('youtube.com/watch') ||
        lower.contains('m.youtube.com/watch') ||
        lower.contains('youtube.com/shorts') ||
        lower.contains('youtube.com/redirect') ||
        lower.contains('youtube.com/channel') ||
        lower.contains('youtube.com/@') ||
        lower.contains('youtube.com/c/') ||
        lower.contains('youtube.com/user/')) {
      return NavigationDecision.prevent;
    }

    if (lower == 'about:blank' || lower.startsWith('data:')) {
      return NavigationDecision.navigate;
    }

    final uri = Uri.tryParse(lower);
    final host = uri?.host ?? '';
    final path = uri?.path ?? '';
    if ((host.contains('youtube-nocookie.com') || host.contains('youtube.com')) &&
        path.startsWith('/embed/')) {
      return NavigationDecision.navigate;
    }
    if (host.contains('googlevideo.com') ||
        host.contains('ytimg.com') ||
        host.contains('gstatic.com') ||
        host.contains('google.com')) {
      return NavigationDecision.navigate;
    }

    return NavigationDecision.prevent;
  }

  void _loadVideo() {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }
    final autoplayFlag = widget.autoPlay ? 1 : 0;
    final uri = Uri.parse(
      'https://www.youtube-nocookie.com/embed/${widget.videoId}'
      '?playsinline=1&rel=0&modestbranding=1&autoplay=$autoplayFlag'
      '&fs=1&enablejsapi=1&controls=1&iv_load_policy=3',
    );
    _controller.loadRequest(
      uri,
      headers: const {'Referer': 'https://ahmedramadangym.premiumasp.net/'},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (_isLoading)
          Container(
            color: Colors.black54,
            child: const Center(
              child: CircularProgressIndicator(
                color: AppColors.newPrimaryColor,
              ),
            ),
          ),
        if (_hasError)
          Container(
            color: const Color(0xFF0F172A),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: Colors.white70,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  safeTr(
                    'workout.youtubeLoadFailed',
                    fallback: 'تعذر تحميل الفيديو داخل التطبيق',
                    context: context,
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _loadVideo,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    safeTr(
                      'common.retry',
                      fallback: 'إعادة المحاولة',
                      context: context,
                    ),
                    style: const TextStyle(fontFamily: 'Cairo'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.newPrimaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
