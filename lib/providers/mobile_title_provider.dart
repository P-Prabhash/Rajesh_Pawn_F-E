// lib/providers/mobile_title_provider.dart

import 'package:flutter/material.dart';

class MobileTitleProvider extends ChangeNotifier {
  String? _titleOverride;

  String? get titleOverride => _titleOverride;

  void setTitle(String title) {
    if (_titleOverride != title) {
      _titleOverride = title;
      notifyListeners();
    }
  }

  void clearTitle() {
    if (_titleOverride != null) {
      _titleOverride = null;
      notifyListeners();
    }
  }
}
