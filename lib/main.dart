import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, kReleaseMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_lock.dart';
import 'app_settings.dart';
import 'devoirs.dart';
import 'devoirs_notifications.dart';
import 'devoirs_page.dart';
import 'notes.dart';
import 'edt.dart';
import 'notes_store.dart';
import 'settings_page.dart';
import 'today_page.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await DevoirNotifications.instance.initialize();
  final settings = await AppSettingsStore.load();
  runApp(PrepaHubApp(initialSettings: settings));
}

class PrepaHubApp extends StatefulWidget {
  final AppSettings initialSettings;

  const PrepaHubApp({super.key, this.initialSettings = AppSettings.defaults});

  @override
  State<PrepaHubApp> createState() => _PrepaHubAppState();
}

class _PrepaHubAppState extends State<PrepaHubApp> {
  static const _seed = Color(0xFF3F51B5);
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
  }

  Future<void> _updateSettings(AppSettings next) async {
    setState(() => _settings = next);
    await AppSettingsStore.save(next);
  }

  ThemeData _theme(ColorScheme scheme, {bool amoled = false}) {
    final colors = amoled
        ? scheme.copyWith(
            surface: Colors.black,
            surfaceContainerLowest: Colors.black,
            surfaceContainerLow: const Color(0xFF080808),
            surfaceContainer: const Color(0xFF0F0F0F),
            surfaceContainerHigh: const Color(0xFF171717),
            surfaceContainerHighest: const Color(0xFF202020),
            surfaceTint: Colors.transparent,
          )
        : scheme;
    final base = ThemeData(
      colorScheme: colors,
      useMaterial3: true,
      scaffoldBackgroundColor: amoled
          ? Colors.black
          : colors.surfaceContainerLowest,
    );
    final text = base.textTheme;
    return base.copyWith(
      textTheme: text.copyWith(
        displaySmall: text.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: text.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        labelMedium: text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelSmall?.copyWith(
            color: selected ? colors.onSurface : colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 23,
            color: selected
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceContainerHighest,
        selectedColor: colors.primaryContainer,
        secondarySelectedColor: colors.primaryContainer,
        disabledColor: colors.surfaceContainerHighest.withValues(alpha: 0.4),
        labelStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        secondaryLabelStyle: text.labelMedium?.copyWith(
          color: colors.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant.withValues(alpha: 0.6),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceContainerLow,
        modalBackgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: colors.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final dynamicColorAvailable =
            lightDynamic != null || darkDynamic != null;
        final light = _settings.dynamicColor
            ? lightDynamic?.harmonized() ??
                  ColorScheme.fromSeed(seedColor: _seed)
            : ColorScheme.fromSeed(seedColor: _seed);
        final dark = _settings.dynamicColor
            ? darkDynamic?.harmonized() ??
                  ColorScheme.fromSeed(
                    seedColor: _seed,
                    brightness: Brightness.dark,
                  )
            : ColorScheme.fromSeed(
                seedColor: _seed,
                brightness: Brightness.dark,
              );
        return MaterialApp(
          title: 'PrépaHub',
          debugShowCheckedModeBanner: false,
          theme: _theme(light),
          darkTheme: _theme(dark, amoled: _settings.amoledBlack),
          themeMode: _settings.themeMode,
          home: AppLockGate(
            enabled: _settings.appLock,
            onDisable: () =>
                _updateSettings(_settings.copyWith(appLock: false)),
            child: RootPage(
              settings: _settings,
              onSettingsChanged: _updateSettings,
              dynamicColorAvailable: dynamicColorAvailable,
            ),
          ),
        );
      },
    );
  }
}

class RootPage extends StatefulWidget {
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;
  final bool dynamicColorAvailable;

  const RootPage({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    required this.dynamicColorAvailable,
  });

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> with WidgetsBindingObserver {
  late AppSection _current;
  Timer? _updateTimer;
  Timer? _refreshTimer;
  DateTime? _lastAutoRefresh;
  final ValueNotifier<DevoirDraft?> _devoirDraftRequest =
      ValueNotifier<DevoirDraft?>(null);

  @override
  void initState() {
    super.initState();
    _current = widget.settings.startSection;

    final initialTap = devoirNotificationTap.value;
    if (initialTap != null) {
      devoirNotificationTap.value = null;
      _current = AppSection.devoirs;
      if (initialTap.matiere != null) {
        _devoirDraftRequest.value = DevoirDraft(matiere: initialTap.matiere);
      }
    }
    devoirNotificationTap.addListener(_handleDevoirNotification);
    colleNotificationTap.addListener(_handleColleNotification);
    WidgetsBinding.instance.addObserver(this);
    _configureAutoRefresh();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(DevoirNotifications.instance.sync());
      if (widget.settings.autoRefresh &&
          widget.settings.startSection != AppSection.notes) {
        unawaited(_autoRefresh());
      } else {
        _lastAutoRefresh = DateTime.now();
      }
    });

    if (kReleaseMode) {
      _updateTimer = Timer(const Duration(seconds: 4), _checkUpdate);
    }
  }

  @override
  void dispose() {
    devoirNotificationTap.removeListener(_handleDevoirNotification);
    colleNotificationTap.removeListener(_handleColleNotification);
    WidgetsBinding.instance.removeObserver(this);
    _devoirDraftRequest.dispose();
    _updateTimer?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _handleColleNotification() {
    if (colleNotificationTap.value != true) return;
    colleNotificationTap.value = false;
    if (!mounted) return;
    final target = widget.settings.isAvailable(AppSection.planning)
        ? AppSection.planning
        : AppSection.devoirs;
    if (!widget.settings.isAvailable(target)) return;
    setState(() => _current = target);
  }

  void _configureAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    if (!widget.settings.autoRefresh) return;
    _refreshTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      unawaited(_autoRefresh());
    });
  }

  Future<void> _autoRefresh() async {
    _lastAutoRefresh = DateTime.now();
    await refreshNotesInBackground(notify: widget.settings.notifyNewGrades);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !widget.settings.autoRefresh) {
      return;
    }
    final last = _lastAutoRefresh;
    if (last == null ||
        DateTime.now().difference(last) >= const Duration(minutes: 5)) {
      unawaited(_autoRefresh());
    }
  }

  void _openSection(AppSection section) {
    if (!widget.settings.isAvailable(section)) return;
    setState(() => _current = section);
  }

  void _handleDevoirNotification() {
    final tap = devoirNotificationTap.value;
    if (tap == null) return;
    devoirNotificationTap.value = null;
    if (!mounted) return;
    setState(() => _current = AppSection.devoirs);
    if (tap.matiere != null) {
      _devoirDraftRequest.value = DevoirDraft(matiere: tap.matiere);
    }
  }

  void _syncDevoirNotifications() {
    unawaited(DevoirNotifications.instance.sync());
  }

  Future<void> _checkUpdate() async {
    final u = await checkForUpdate();
    if (u == null || !mounted) return;
    showUpdateSnack(context, u);
  }

  @override
  void didUpdateWidget(RootPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.settings.isAvailable(_current)) {
      _current = widget.settings.startSection;
    }
    if (oldWidget.settings.autoRefresh != widget.settings.autoRefresh) {
      _configureAutoRefresh();
      if (widget.settings.autoRefresh) unawaited(_autoRefresh());
    }
  }

  Future<void> _openMenu() async {
    final sections = widget.settings.navMenu;
    if (sections.isEmpty) return;
    final picked = await showModalBottomSheet<AppSection>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Menu', style: Theme.of(ctx).textTheme.titleLarge),
            ),
            for (final section in sections)
              ListTile(
                leading: Icon(section.icon),
                title: Text(section.label),
                selected: section == _current,
                onTap: () => Navigator.pop(ctx, section),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _current = picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final bar = settings.navBar;
    var selectedIndex = bar.indexOf(_current);
    if (selectedIndex < 0) {
      selectedIndex = settings.navMenu.contains(_current) ? bar.length : 0;
    }

    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.55),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: NavigationBar(
              onDestinationSelected: (int index) {
                if (index >= bar.length) {
                  unawaited(_openMenu());
                  return;
                }
                setState(() => _current = bar[index]);
              },
              selectedIndex: selectedIndex,
              destinations: [
                for (final section in bar)
                  NavigationDestination(
                    selectedIcon: Icon(section.selectedIcon),
                    icon: Icon(section.icon),
                    label: section.label,
                  ),
                if (settings.navMenu.isNotEmpty)
                  const NavigationDestination(
                    icon: Icon(Icons.menu),
                    label: 'Menu',
                  ),
              ],
            ),
          ),
        ),
      ),
      body: switch (_current) {
        AppSection.today => TodayPage(onOpenSection: _openSection),
        AppSection.notes => NotesPage(
          layout: settings.notesLayout,
          sort: settings.notesSort,
          sortDirection: settings.notesSortDirection,
          showNormalDistribution: settings.showNormalDistribution,
          histogramStep: settings.histogramStep,
          notifyNewGrades: settings.notifyNewGrades,
        ),
        AppSection.planning => EDTPage(
          onTimetableChanged: _syncDevoirNotifications,
        ),
        AppSection.devoirs => DevoirsPage(draftRequest: _devoirDraftRequest),
        AppSection.settings => SettingsPage(
          settings: settings,
          onSettingsChanged: widget.onSettingsChanged,
          dynamicColorAvailable: widget.dynamicColorAvailable,
        ),
      },
    );
  }
}
