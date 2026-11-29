import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as gsi_web;
import 'api_service.dart';

Widget buildGoogleWebButton({
  required VoidCallback onSuccess,
  required ValueChanged<String> onError,
}) {
  return _GoogleWebButtonWidget(onSuccess: onSuccess, onError: onError);
}

class _GoogleWebButtonWidget extends StatefulWidget {
  final VoidCallback onSuccess;
  final ValueChanged<String> onError;

  const _GoogleWebButtonWidget({
    required this.onSuccess,
    required this.onError,
  });

  @override
  State<_GoogleWebButtonWidget> createState() => _GoogleWebButtonWidgetState();
}

class _GoogleWebButtonWidgetState extends State<_GoogleWebButtonWidget> {
  bool _ready = false;
  bool _busy = false;
  String? _initError;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final err = await ApiService.ensureGoogleInitialized();
    if (!mounted) return;
    if (err != null) {
      setState(() => _initError = err);
      return;
    }

    _sub = GoogleSignIn.instance.authenticationEvents.listen(
      (event) async {
        if (event is GoogleSignInAuthenticationEventSignIn) {
          if (_busy) return;
          setState(() => _busy = true);
          final ok = await ApiService.loginWithGoogleAccount(event.user);
          if (!mounted) return;
          setState(() => _busy = false);
          if (ok) {
            widget.onSuccess();
          } else if (ApiService.lastError != null) {
            widget.onError(ApiService.lastError!);
          }
        }
      },
      onError: (Object e) {
        if (!mounted) return;
        widget.onError('Login Google gagal: $e');
      },
    );

    setState(() => _ready = true);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Text(
        _initError!,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.red, fontSize: 12),
      );
    }
    if (!_ready || _busy) {
      return const SizedBox(
        height: 48,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return Center(
      child: gsi_web.renderButton(
        configuration: gsi_web.GSIButtonConfiguration(
          theme: gsi_web.GSIButtonTheme.outline,
          size: gsi_web.GSIButtonSize.large,
          shape: gsi_web.GSIButtonShape.pill,
          text: gsi_web.GSIButtonText.continueWith,
          minimumWidth: 280,
        ),
      ),
    );
  }
}
