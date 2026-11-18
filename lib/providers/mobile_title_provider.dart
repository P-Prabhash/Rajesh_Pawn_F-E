// lib/providers/mobile_title_provider.dart

import 'package:flutter/material.dart';

class MobileTitleProvider extends ChangeNotifier {
  String _title = '';

  String get title => _title;
  String? get titleOverride => _title.isNotEmpty ? _title : null;

  void setTitle(String newTitle) {
    if (_title != newTitle) {
      _title = newTitle;
      notifyListeners();
    }
  }

  void clearTitle() {
    if (_title.isNotEmpty) {
      _title = '';
      notifyListeners();
    }
  }
}
