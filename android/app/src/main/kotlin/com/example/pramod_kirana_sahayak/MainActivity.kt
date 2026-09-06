package com.example.pramod_kirana_sahayak

import io.flutter.embedding.android.FlutterFragmentActivity

// local_auth needs a FragmentActivity to show the BiometricPrompt — a plain
// FlutterActivity makes fingerprint unlock fail silently.
class MainActivity: FlutterFragmentActivity()
