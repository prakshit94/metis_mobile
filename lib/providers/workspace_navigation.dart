import 'package:flutter/foundation.dart';

/// One selection shared by the rail, bottom bar and drawer across route overlays.
class WorkspaceNavigation extends ChangeNotifier {
  int _index = 0;
  int get index => _index;
  void select(int index) {
    if (index < 0 || index > 4 || index == _index) return;
    _index = index;
    notifyListeners();
  }
}
