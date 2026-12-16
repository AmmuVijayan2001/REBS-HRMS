import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// App-wide theme state. Phase 1 starts in light mode; a settings control can
/// be added later without changing the app root or individual screens.
class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit() : super(ThemeMode.light);

  void useLightTheme() => emit(ThemeMode.light);

  void useDarkTheme() => emit(ThemeMode.dark);

  void useSystemTheme() => emit(ThemeMode.system);
}
