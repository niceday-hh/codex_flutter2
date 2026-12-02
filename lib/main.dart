import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'asr.dart';
import 'reminder.dart';
import 'reminder_search.dart';
import 'voice_parser.dart';
import 'task_batch.dart';
import 'scene_templates.dart';
import 'speech.dart';
import 'reminder_audio.dart';
import 'character_art.dart';
import 'speech_voices.dart';
import 'speech_options.dart';
import 'task_library.dart';
import 'voice_flow.dart';
import 'app_error.dart';
import 'design_tokens.dart';
import 'voice_page.dart';
import 'voice_groups_page.dart';
import 'app_style.dart';
import 'sheet_coordinator.dart';
import 'appearance.dart';
import 'settings_page.dart';
import 'voice_catalog.dart';
import 'vibration_picker.dart';
import 'widgets/widgets.dart';
export 'vibration_picker.dart' show chooseVibration, vibrationLabel;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // One channel round-trip before the first frame; without it the app would
  // paint in the default purple and then jump to the saved accent.
  await appearance.load();
  runApp(const MemoApp());
}

/// Platform text theme used as the merge base, so CJK/Arabic fallback keeps
/// working. `black` decides the baseline foreground: the dark theme starts from
/// white, so any style that does not set its own colour still reads.
TextTheme _platformTextTheme(Brightness brightness) {
  final typography = Typography.material2021(platform: defaultTargetPlatform);
  return brightness == Brightness.light ? typography.black : typography.white;
}

TextTheme _memoTextTheme(TextTheme base, MemoType t) => TextTheme(
  displayLarge: base.displayLarge?.merge(t.display),
  headlineLarge: base.headlineLarge?.merge(t.display),
  headlineSmall: base.headlineSmall?.merge(t.title),
  titleLarge: base.titleLarge?.merge(t.title),
  titleMedium: base.titleMedium?.merge(t.headline),
  bodyLarge: base.bodyLarge?.merge(t.subtitle),
  bodyMedium: base.bodyMedium?.merge(t.body),
  bodySmall: base.bodySmall?.merge(t.caption),
  labelLarge: base.labelLarge?.merge(t.button),
  labelMedium: base.labelMedium?.merge(t.overline),
  labelSmall: base.labelSmall?.merge(t.caption),
);

class MemoApp extends StatelessWidget {
  const MemoApp({super.key});

  ThemeData _theme(Brightness brightness, MemoAccent accent) {
    final tokens = MemoTokens.forAccent(accent, brightness);
    final c = tokens.colors;
    final t = tokens.text;
    final base = _platformTextTheme(brightness);
    // On a light brand fill the label is white; on the lighter dark-mode brand
    // fill it has to go dark, or it drops under 4.5:1.
    final onBrandFill = brightness == Brightness.dark ? c.canvas : Colors.white;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(seedColor: c.brand500, surface: c.surface, brightness: brightness),
      scaffoldBackgroundColor: c.canvas,
      extensions: [tokens],
      // Every token style is merged onto the platform text theme instead of
      // replacing it. A bare `TextStyle` has no `fontFamily`, and anything that
      // resolves a style straight into a `DefaultTextStyle` — buttons, dialogs,
      // chips — then falls back to the engine default, which in the test harness
      // has no CJK glyphs at all. Merging keeps the platform family while the
      // tokens keep control of size, weight, height and colour.
      textTheme: _memoTextTheme(base, t),
      appBarTheme: AppBarTheme(backgroundColor: c.canvas, foregroundColor: c.ink, centerTitle: true,
        elevation: 0, scrolledUnderElevation: 0,
        systemOverlayStyle: brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: base.titleLarge?.merge(t.headline)),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: c.brand50,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(MemoRadius.lg),
          borderSide: BorderSide(color: c.outline)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(MemoRadius.lg),
          borderSide: BorderSide(color: c.outline)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(MemoRadius.lg),
          borderSide: BorderSide(color: c.brand600, width: 1.6))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: c.brand500, foregroundColor: onBrandFill, elevation: 0,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MemoRadius.lg)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: c.brand700, side: BorderSide(color: c.brand200),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MemoRadius.md)))),
      // Overflow menus are part of the page, not a system panel: same lifted
      // surface, same hairline, same radius as a sheet. The default Material
      // menu is a near-black slab with a hard 4px corner, which on the hero
      // card looked like a context menu from another app.
      popupMenuTheme: PopupMenuThemeData(
        // No elevation: Material paints a black shadow that, on a dark page,
        // reads as a heavy black rim around the menu. A hairline does the same
        // job here and matches every other surface in the app.
        color: c.surfaceAlt, surfaceTintColor: Colors.transparent,
        elevation: 0, shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MemoRadius.md),
          side: BorderSide(color: c.line)),
        labelTextStyle: WidgetStatePropertyAll(base.labelLarge?.merge(t.label))),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, elevation: 0),
      dialogTheme: DialogThemeData(backgroundColor: c.surfaceAlt, elevation: 0),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surfaceAlt, surfaceTintColor: Colors.transparent),
    );
  }

  @override Widget build(BuildContext context) => ValueListenableBuilder<Appearance>(
    valueListenable: appearance,
    builder: (context, look, _) => _app(look));

  Widget _app(Appearance look) => MaterialApp(
    title: '超级提醒', debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    // One scroll physics for the whole app. Doing it here instead of per list
    // keeps every long page — detail sheets, settings, the editor — on the
    // same rubber band, including the ones built later.
    scrollBehavior: const MemoScrollBehavior(),
    theme: _theme(Brightness.light, look.accent),
    darkTheme: _theme(Brightness.dark, look.accent),
    themeMode: look.mode,
    // Status and navigation bar icons follow the theme instead of being fixed
    // to dark-on-light, which made them invisible once the page went dark.
    builder: (context, child) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: context.colors.canvas,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          systemNavigationBarDividerColor: Colors.transparent,
          systemStatusBarContrastEnforced: false, systemNavigationBarContrastEnforced: false),
        child: child!,
      );
    },
    home: const MemoHome(),
  );
}

class MemoHome extends StatefulWidget {
  const MemoHome({super.key});
  @override State<MemoHome> createState() => _MemoHomeState();
}

class _MemoHomeState extends State<MemoHome> with WidgetsBindingObserver, TickerProviderStateMixin {
  final store = MemoStore();
  int tab = 0;
  bool loading = true;
  String? error;
  late final voice = VoiceFlow(capture: OfflineVoiceCapture(asr), store: store,
    openVoicePage: () { if (mounted) setState(() => tab = 2); }, onSaved: reload, onBatch: _reviewBatch);
  DialogRoute<void>? _voiceDialog;
  bool _dialogScheduled = false, _wasPaused = false, _entryPending = true;
  bool _initialized = false, _foreground = true, _checkingEntry = false, _entryAgain = false, _suppressVoiceEntry = false;
  final SheetCoordinator _sheets = SheetCoordinator();
  bool get _taskLibraryOpen => _sheets.isOpen(MemoSheetKind.taskLibrary);
  set _taskLibraryOpen(bool open) => open ? _sheets.tryOpen(MemoSheetKind.taskLibrary) : _sheets.close(MemoSheetKind.taskLibrary);
  bool get _settingsSheetOpen => _sheets.isOpen(MemoSheetKind.settings);
  set _settingsSheetOpen(bool open) => open ? _sheets.tryOpen(MemoSheetKind.settings) : _sheets.close(MemoSheetKind.settings);
  bool get _detailOpen => _sheets.isOpen(MemoSheetKind.detail);
  set _detailOpen(bool open) => open ? _sheets.tryOpen(MemoSheetKind.detail) : _sheets.close(MemoSheetKind.detail);
  bool get _editorOpen => _sheets.isOpen(MemoSheetKind.editor);
  set _editorOpen(bool open) => open ? _sheets.tryOpen(MemoSheetKind.editor) : _sheets.close(MemoSheetKind.editor);
  bool _homeRefreshPending = false;
  ValueNotifier<Reminder>? _detailSelection;
  final _settingsMessenger = GlobalKey<ScaffoldMessengerState>();
  GlobalKey? _settingsTargetKey;
  String? _settingsTargetTitle;
  int _entryEpoch = 0;
  DateTime selectedDate = DateTime.now();
  DateTime calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  /// Ids picked in batch mode. Non-empty means the list is in selection
  /// mode: taps toggle instead of opening, and the app bar swaps to actions.
  /// A notifier, not a bare set: the history route shares this row builder and
  /// needs to repaint its own checkboxes without rebuilding the home page.
  final MemoSelection _selection = MemoSelection();
  /// Ids currently being re-armed, so a double tap on 开启 does not bump the
  /// generation twice and schedule two alarms.
  final Set<int> _reviving = <int>{};
  bool get _selecting => _selection.active;

  // Motion. One controller for the first screen, one for the tab switch. Both
  // are one-shot: the entrance resolves in half a second, the switch in 200ms,
  // and then nothing ticks.
  late final AnimationController _enter;
  late final AnimationController _tabMove;
  final Map<int, Animation<double>> _revealCache = {};
  bool _entered = false;

  /// A 1.6% lift on the incoming page, played once per switch.
  ///
  /// It is a `SlideTransition` over an `IndexedStack` whose four children are
  /// already wrapped in `RepaintBoundary`. Moving a layer only repaints the
  /// composite, not the list inside it — which is why this is allowed while a
  /// cross-fade (an `Opacity` over a scrolling page) is not.
  late final CurvedAnimation _tabCurve = CurvedAnimation(parent: _tabMove, curve: MemoMotion.curve);
  late Animation<Offset> _tabShift = Tween<Offset>(begin: const Offset(.042, 0), end: Offset.zero).animate(_tabCurve);

  Animation<double> _revealAt(int i) => _revealCache.putIfAbsent(i, () {
    final begin = (i.clamp(0, MemoMotion.enterMaxItems) * MemoMotion.enterStep)
      .clamp(0.0, 1.0 - MemoMotion.enterSpan);
    return CurvedAnimation(parent: _enter,
      curve: Interval(begin, begin + MemoMotion.enterSpan, curve: MemoMotion.curve));
  });

  Widget _reveal(int i, Widget child) =>
    _enter.isCompleted ? child : MemoReveal(animation: _revealAt(i), child: child);

  void _playEntrance() {
    if (_entered) return;
    _entered = true;
    _enter.forward(from: 0);
  }

  @override void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this);
    _enter = AnimationController(vsync: this, duration: MemoMotion.enter)
      ..addStatusListener((s) { if (s == AnimationStatus.completed && mounted) _refreshHome(); });
    _tabMove = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);
    asr.setForeground(true);
    voice.addListener(_voiceChanged);
    // The page-level chrome (action bar, FAB, hero slot) depends on whether a
    // selection exists, so a single listener keeps them in step. The rows read
    // the set through `_selection` and do not need a second subscription.
    _selection.addListener(_selectionChanged);
    native.setMethodCallHandler((call) async {
      if (call.method == 'openReminder') {
        _suppressVoiceEntry = true; _entryPending = false; _entryEpoch++;
        _pauseForNavigation(); await reload(); if (mounted) openById(call.arguments as int);
      }
      if (call.method == 'voiceEntry') {
        if (voice.active || voice.pending != null) return;
        _suppressVoiceEntry = false; _entryPending = true; _entryEpoch++;
        await _maybeStartHandsFree();
      }
      if (call.method == 'speechPreviewEnded') speech.previewEnded(call.arguments as int);
      if (call.method == 'speechPreviewFailed') speech.previewEnded(call.arguments as int, error: '音频播放失败，请重试');
      if (call.method == 'stateChanged') { await reload(); }
      if (call.method == 'prepareSpeech') { await speech.preparePending(retry: true); }
    });
    initialize();
  }
  Future<void> initialize() async {
    try { await native.invokeMethod('restore'); } catch (_) {}
    await reload();
    int? id;
    try { id = await native.invokeMethod<int>('initialReminderId'); } catch (_) {}
    if (!mounted) return;
    _initialized = true;
    if (id != null && id > 0) { _suppressVoiceEntry = true; _entryPending = false; openById(id); }
    else { await _maybeStartHandsFree(); }
    unawaited(speech.preparePending());
  }
  Future<void> _maybeStartHandsFree() async {
    if (_checkingEntry) { _entryAgain = true; return; }
    if (!_canStartHandsFree) return;
    _checkingEntry = true;
    final ticket = _entryEpoch;
    try {
      if (await native.invokeMethod<bool>('voiceEntryAllowed') == true &&
          ticket == _entryEpoch && _canStartHandsFree) {
        _entryPending = false;
        setState(() => tab = 0);
        // Entry authorization ends here; microphone readiness belongs to the
        // cancellable voice session, not to the next foreground-entry check.
        unawaited(voice.startCommands().catchError((Object e) { if (mounted) toast(niceError(e), error: true); }));
      }
    } catch (e) { toast(niceError(e), error: true); }
    finally {
      _checkingEntry = false;
      if (_entryAgain) {
        _entryAgain = false;
        if (_canStartHandsFree) unawaited(_maybeStartHandsFree());
      }
    }
  }
  bool get _canStartHandsFree => mounted && _initialized && _foreground && _entryPending &&
    !_suppressVoiceEntry && !_taskLibraryOpen && !_settingsSheetOpen && !_detailOpen && !_editorOpen && !voice.active && voice.pending == null &&
    store.defaults['handsFree'] == true && !Navigator.of(context).canPop();
  void _warmManualTab() {
    if (!mounted || !_foreground || tab != 2 || voice.active) return;
    unawaited(asr.prewarm().catchError((Object _) {}));
  }
  void _selectTab(int i) {
    if (i == tab) return;
    HapticFeedback.selectionClick();
    _entryPending = false; _entryEpoch++; speech.stopPreview();
    final stopped = voice.active || voice.pending != null ? voice.pause(keepDraft: false) : Future<void>.value();
    _selection.clear();
    final dir = i > tab ? 1.0 : -1.0;
    _tabShift = Tween<Offset>(begin: Offset(.042 * dir, 0), end: Offset.zero).animate(_tabCurve);
    setState(() { tab = i; });
    _tabMove.forward(from: 0);
    unawaited(stopped.then((_) async {
      if (!mounted || !_foreground || tab != i || voice.active) return;
      if (i == 2) _warmManualTab();
    }).catchError((Object e) { toast(niceError(e), error: true); }));
  }
  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() => calendarMonth = DateTime(calendarMonth.year, calendarMonth.month + delta));
  }
  Future<void> _pauseForBackground() async {
    asr.setForeground(false);
    try { await voice.pause(); } catch (_) {}
  }
  @override void dispose() {
    _sheets.dispose();
    voice.removeListener(_voiceChanged); voice.dispose();
    asr.setForeground(false); asr.release();
    for (final a in _revealCache.values) { if (a is CurvedAnimation) a.dispose(); }
    _revealCache.clear();
    _enter.dispose();
    _tabCurve.dispose();
    _tabMove.dispose();
    _selection.removeListener(_selectionChanged); _selection.dispose();
    WidgetsBinding.instance.removeObserver(this); native.setMethodCallHandler(null); super.dispose();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _foreground = false; _wasPaused = true; _suppressVoiceEntry = false;
      _entryPending = false; _entryEpoch++;
      unawaited(_pauseForBackground());
    }
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      asr.setForeground(true);
      if (_wasPaused) { _wasPaused = false; _entryPending = true; _entryEpoch++; }
      unawaited(reload().then((_) async { await _maybeStartHandsFree(); _warmManualTab(); }));
    }
  }
  @override void didHaveMemoryPressure() { asr.release(); }
  void _voiceChanged() {
    if (!mounted) return;
    _refreshHome();
    if (_dialogScheduled) return;
    _dialogScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _dialogScheduled = false;
      if (!mounted) return;
      if (voice.pending == null) {
        final route = _voiceDialog; _voiceDialog = null;
        if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
      } else if (_voiceDialog == null) {
        final route = DialogRoute<void>(context: context, barrierDismissible: false,
          barrierColor: context.colors.ink.withValues(alpha: .20),
          builder: (_) => VoiceConfirmation(flow: voice, onEdit: _editVoiceDraft));
        _voiceDialog = route;
        Navigator.of(context).push(route).whenComplete(() { if (identical(_voiceDialog, route)) _voiceDialog = null; });
      }
    });
  }
  Future<Reminder?> _editBatchDraft(BuildContext context, Reminder draft) => Navigator.push<Reminder>(context,
    MaterialPageRoute(builder: (_) => ReminderEditor(reminder: draft, store: store, draftOnly: true)));
  Future<void> _reviewBatch(String source, List<ParsedVoice> drafts) async {
    if (!mounted || _editorOpen) return;
    _editorOpen = true; _pauseForNavigation();
    try {
      final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, useSafeArea: true,
        isDismissible: false, enableDrag: false, clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MemoRadius.xxl)),
        builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * .94, child: TaskBatchPage(
          drafts: drafts, source: source, store: store, edit: _editBatchDraft, voiceSource: true)));
      if (created == true && mounted) {
        voice.text = ''; voice.hasRecordedDraft = false; voice.reference = null;
        await voice.pause(keepDraft: false, notice: '提醒已创建');
      }
      if (mounted) await reload();
    } finally { _editorOpen = false; }
  }
  Future<void> _openScenes() async {
    if (_editorOpen) return;
    _editorOpen = true; _pauseForNavigation();
    try {
      await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => SceneTemplatesPage(store: store, edit: _editBatchDraft)));
      if (mounted) await reload();
    } finally { _editorOpen = false; }
  }
  Future<void> _editVoiceDraft() async {
    final parsed = voice.pending;
    if (parsed == null || voice.phase == VoicePhase.saving) return;
    await voice.cancel();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) =>
      ReminderEditor(reminder: parsed.reminder, store: store, voice: parsed)));
    if (saved == true) await reload();
  }
  Future<void> reload() async {
    try {
      await store.load();
      asr.setBackgroundRetentionSeconds(store.defaults['asrBackgroundRetentionSeconds']);
      // A row can disappear between ticks (the native side finishes a task,
      // a repeat is cancelled); a stale id would keep the bar counting a
      // reminder that is no longer on the page.
      _selection.retain(store.reminders.map((r) => r.id));
      if (mounted) {
        if (_settingsSheetOpen) { loading = false; error = null; }
        else { loading = false; error = null; _refreshHome(); }
        _playEntrance();
      }
    } catch (e) {
      if (mounted) {
        if (_settingsSheetOpen) { loading = false; error = niceError(e); toast(error!, error: true); }
        else { loading = false; error = niceError(e); _refreshHome(); }
      }
    }
  }
  /// Data keeps updating while the modal is open. Only the covered home rebuild
  /// is deferred; acknowledgement, native events and the modal remain live.
  void _refreshHome() {
    if (_detailOpen) { _homeRefreshPending = true; return; }
    setState(() {});
  }
  Widget _selectionBar() {
    // A paused task has no occurrence to complete. Disabling the verb is
    // clearer than leaving it live so it can answer with a toast; a mixed
    // selection that contains at least one live task stays enabled.
    final canComplete = store.reminders.any((r) => _selection.contains(r.id)
      && !r.archived && !r.completed && (r.unread || r.enabled));
    return Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Material(color: context.colors.brand100, borderRadius: BorderRadius.circular(MemoRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          child: Row(children: [
            Text('已选 ${_selection.length} 条', style: context.text.label.copyWith(color: context.colors.brand800)),
            const Spacer(),
            TextButton(onPressed: canComplete ? _completePicked : null, child: const Text('完成本次')),
            TextButton(onPressed: _deletePicked,
              child:  Text('删除', style: TextStyle(color: context.colors.danger))),
            IconButton(tooltip: '取消选择', onPressed: _selection.clear,
              icon: const Icon(Icons.close_rounded, size: 20)),
          ]))));
  }
  void toast(String s, {bool error = false}) {
    if (!mounted) return;
    final local = _settingsMessenger.currentState;
    final messenger = local != null && ModalRoute.of(local.context)?.isCurrent == true
      ? local : ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(memoSnackBar(s, error: error, palette: context.colors));
  }
  void _pauseForNavigation() {
    _entryPending = false; _entryEpoch++; speech.stopPreview();
    unawaited(voice.pause(keepDraft: false).catchError((Object e) { toast(niceError(e), error: true); }));
  }
  void _selectionChanged() { if (mounted) _refreshHome(); }
  void _togglePick(Reminder r) {
    HapticFeedback.selectionClick();
    _selection.toggle(r.id);
  }
  Future<void> _completePicked() async {
    // Every live task can be completed once, not only the ones that already
    // rang: for a repeat, "完成本次" is "skip this occurrence", and for a
    // one-shot it is "I am done before the alarm". A paused task has no
    // occurrence to complete, so it stays out of the batch instead of
    // producing a "无需完成" toast for the whole selection.
    final rows = store.reminders.where((r) => _selection.contains(r.id)
      && !r.archived && !r.completed && (r.unread || r.enabled)).toList();
    if (rows.isEmpty) { toast('所选任务未启用提醒，无法完成本次'); return; }
    final ids = rows.map((r) => r.id).toSet();
    _selection.removeAll(ids);
    var done = 0, skipped = 0;
    try {
      for (final r in rows) {
        if (r.unread) { await store.ack(r); done++; }
        else {
          await store.skip(r);
          // A one-shot has nothing to advance to, so native retires it: that
          // is a completion, not a skip, and the toast should not lie.
          if (r.repeat == 'none') { done++; } else { skipped++; }
        }
      }
      await reload();
      toast([if (done > 0) '已完成 $done 条',
        if (skipped > 0) '$skipped 条循环任务已跳到下一次'].join('；'));
    } catch (e) { await reload(); toast(niceError(e), error: true); }
  }
  Future<void> _deletePicked() async {
    final ids = [..._selection.ids];
    if (ids.isEmpty) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text('删除 ${ids.length} 条提醒？'), content: const Text('删除后，这些提醒及剩余重提醒都会取消。'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除'))]));
    if (yes != true) return;
    HapticFeedback.mediumImpact();
    _selection.clear();
    try { await store.deleteAll(ids); await reload(); toast('已删除 ${ids.length} 条'); }
    catch (e) { toast(niceError(e), error: true); }
  }
  Future<void> _openSearch() async {
    if (!mounted) return;
    _pauseForNavigation();
    final picked = await Navigator.of(context).push<Reminder>(
      MaterialPageRoute(builder: (_) => ReminderSearchPage(reminders: store.reminders)));
    if (picked != null && mounted) await viewReminder(picked);
  }
  Future<void> edit([Reminder? existing]) async {
    if (!mounted || _editorOpen) return;
    _editorOpen = true; _pauseForNavigation();
    try {
      final draft = existing == null ? store.draft() : Reminder.fromJson({...existing.toJson()});
      if (existing == null && tab == 1) {
        draft.date = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, draft.date.hour, draft.date.minute);
      }
      draft.enabled = true;
      draft.completed = false;
      draft.archived = false;
      if (existing != null && (existing.archived || existing.completed) && draft.repeat == 'none' && !draft.date.isAfter(DateTime.now())) {
        draft.date = DateTime.now().add(const Duration(hours: 1));
      }
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ReminderEditor(reminder: draft, store: store)));
      if (saved == true) {
        HapticFeedback.lightImpact();
        if (mounted && existing != null && (existing.archived || existing.completed)) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          setState(() => tab = 0);
        }
        await reload();
        // Duplicate-time warning, not a block: people do schedule two things
        // for the same minute on purpose, they just do not want to find out
        // when both fire at once.
        final same = store.reminders.where((x) => !x.completed && !x.archived && x.enabled
          && x.date.year == draft.date.year && x.date.month == draft.date.month
          && x.date.day == draft.date.day && x.date.hour == draft.date.hour
          && x.date.minute == draft.date.minute).length;
        toast(same > 1 ? '提醒已保存 · 同一时间还有 ${same - 1} 条' : '提醒已保存');
      }
    } finally { _editorOpen = false; }
  }
  void openById(int id) {
    final matches = store.reminders.where((r) => r.id == id);
    if (matches.isEmpty) return;
    if (_editorOpen) { toast('请先完成当前编辑，再打开提醒'); return; }
    final selection = _detailSelection;
    if (selection != null) { selection.value = matches.first; return; }
    viewReminder(matches.first);
  }
  /// Tap feedback before a detail sheet. `lightImpact` is the lightest tick
  /// the platform has, which is what iOS puts on navigation like this; batch
  /// selection keeps its own `selectionClick`, so the two never stack.
  void _openDetail(Reminder r) {
    HapticFeedback.lightImpact();
    unawaited(viewReminder(r));
  }
  Future<void> viewReminder(Reminder r) async {
    if (!mounted || _detailOpen || _editorOpen) return;
    _detailOpen = true; _pauseForNavigation();
    final selection = _detailSelection = ValueNotifier(r);
    try {
      await showModalBottomSheet<void>(context: context, isScrollControlled: true,
        backgroundColor: Colors.transparent, showDragHandle: false,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(MemoRadius.xxl))),
        // Asymmetric on purpose: up in 260ms, down in 200ms. The default pair
        // (300/250, easeInOut) makes every sheet feel like a drawer being
        // pulled; this one feels thrown.
        sheetAnimationStyle: const AnimationStyle(
          duration: MemoMotion.sheet, reverseDuration: MemoMotion.sheetOut,
          curve: MemoMotion.curve, reverseCurve: Curves.easeInCubic),
        // A hair darker than Material's default black54: the page behind a
        // detail sheet should recede, not compete with the sheet's own text.
        barrierColor: Colors.black.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? .62 : .32),
        builder: (sheetContext) => ValueListenableBuilder<Reminder>(valueListenable: selection,
          builder: (_, current, _) => ReminderDetail(key: ValueKey(current.id), reminder: current, defaults: store.defaults, onAck: () async {
          HapticFeedback.lightImpact();
          await store.ack(current);
          if (sheetContext.mounted) Navigator.pop(sheetContext);
          await reload();
        }, onSkip: () async {
          HapticFeedback.lightImpact();
          await store.skip(current);
          if (sheetContext.mounted) Navigator.pop(sheetContext);
          await reload();
        }, onPostpone: (at) async {
          final landed = await store.postpone(current, at);
          // The sheet is bound to a snapshot; re-point it at the row the store
          // just wrote, or the next tap would postpone from the old time.
          for (final fresh in store.reminders) {
            if (fresh.id == current.id) { selection.value = fresh; break; }
          }
          return landed;
        }, onEdit: () { Navigator.pop(sheetContext); edit(current); })));
    } finally {
      _detailOpen = false; _detailSelection = null; selection.dispose();
      if (mounted && _homeRefreshPending) {
        _homeRefreshPending = false; setState(() {});
      }
    }
  }
  Future<void> remove(Reminder r) async {
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('删除提醒？'), content: const Text('删除后，本条提醒及剩余重提醒都会取消。'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除'))]));
    if (yes == true) {
      HapticFeedback.mediumImpact();
      try { await store.delete(r.id); await reload(); } catch (e) { toast(niceError(e), error: true); }
    }
  }
  Future<void> finishTask(Reminder r) async {
    final action = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      title: const Text('结束后如何处理？'),
      content: Text(r.repeat == 'none'
        ? '保留到历史会停止提醒并保留内容，以后可编辑复用；删除会移除这条任务。'
        : '保留或删除都会停止本次及以后的循环提醒；保留到历史后可编辑重新启用。'),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: const Text('删除任务')),
        FilledButton(onPressed: () => Navigator.pop(c, 'archive'), child: const Text('保留到历史'))]));
    if (action == null) return;
    HapticFeedback.mediumImpact();
    try {
      if (action == 'archive') { await store.archive(r.id); toast('已保留到历史任务，可编辑后复用'); }
      else { await store.delete(r.id); toast('任务已删除'); }
      await reload();
    } catch (e) { toast(niceError(e), error: true); }
  }
  /// Reopen an ended task from its row, without the editor.
  ///
  /// Only for tasks that still have a rule: a repeat derives its next
  /// occurrence from its own date fields, so `save` re-arms it. A one-shot
  /// cannot — its date is in the past — which is why its pill says 编辑 and
  /// this path is never taken for one.
  Future<void> revive(Reminder r) async {
    if (!_reviving.add(r.id)) return;
    try {
      await native.invokeMethod('requestNotifications');
      final draft = Reminder.fromJson({...r.toJson()})
        ..enabled = true ..archived = false ..completed = false;
      await store.save(draft);
      HapticFeedback.lightImpact();
      await reload();
      Reminder? next;
      for (final x in store.reminders) { if (x.id == r.id) { next = x; break; } }
      toast(next == null ? '已重新开启'
        : '已重新开启 · 下次提醒 ${dateLabel(next.displayDate)} ${next.displayTime}');
    } catch (e) {
      toast(niceError(e), error: true);
    } finally { _reviving.remove(r.id); }
  }
  /// Swipe-delete for an ended row. The Dismissible always snaps back and the
  /// row disappears because the store rebuilt without it — the same shape the
  /// live rows use for their archive sheet.
  Future<void> _deleteHistory(Reminder r) async {
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('删除这条历史任务？'),
      content: Text('「${r.text}」会从历史记录中移除，操作不可撤销。'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(c, true),
          child: Text('删除', style: TextStyle(color: context.colors.danger)))]));
    if (yes != true) return;
    HapticFeedback.mediumImpact();
    try { await store.delete(r.id); await reload(); toast('已删除这条历史任务'); }
    catch (e) { toast(niceError(e), error: true); }
  }
  /// The one-tap exit on an ended row. Equal width on both branches keeps the
  /// right edge of the list straight, which is the only reason the pills are
  /// not icon-only.
  Widget _historyAction(Reminder r) {
    final reopen = r.repeat == 'daily' || (r.repeat == 'weekly' && r.days.isNotEmpty);
    return MemoMiniButton(
      icon: reopen ? Icons.replay_rounded : Icons.edit_outlined,
      label: reopen ? '开启' : '编辑',
      tooltip: reopen ? '按原规则重新开启' : '编辑并复用',
      emphasized: reopen,
      onTap: () => reopen ? revive(r) : edit(r));
  }
  Future<void> taskLibrary() async {
    if (!mounted || _taskLibraryOpen) return;
    // Acquire before any await; the page must not wait for a cold ASR load.
    _taskLibraryOpen = true; _entryPending = false; _entryEpoch++;
    unawaited(voice.pause(keepDraft: false).catchError((Object e) { toast(niceError(e), error: true); }));
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => TaskLibraryPage(
        store: store, card: (r, selection) => reminderCard(r, selection: selection))));
    } finally { _taskLibraryOpen = false; }
    if (mounted) await reload();
  }
  Widget _voiceOverlayBanner(BuildContext context) {
    final show = voice.active && voice.pending == null && tab != 2;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      top: 8,
      left: 16,
      right: 16,
      child: RepaintBoundary(
        child: AnimatedSwitcher(
          duration: reduced ? Duration.zero : MemoMotion.base,
          reverseDuration: reduced ? Duration.zero : MemoMotion.fast,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            if (reduced) return child;
            final slide = Tween<Offset>(
              begin: const Offset(0, -1.15),
              end: Offset.zero,
            ).animate(animation);
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(position: slide, child: child),
            );
          },
          child: !show
              ? const SizedBox.shrink(key: ValueKey('voice-overlay-empty'))
              : Dismissible(
                  key: const ValueKey('voice-overlay-card'),
                  direction: DismissDirection.up,
                  onDismissed: (_) => voice.cancel(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(MemoRadius.xl),
                      boxShadow: MemoShadow.float,
                    ),
                    child: Material(
                      color: isDark ? c.surfaceAlt : c.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(MemoRadius.xl),
                        side: BorderSide(
                          color: isDark ? MemoColor.cardDarkRim : c.brand200,
                          width: 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                        child: Row(children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.brand100,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.mic_none_rounded, color: c.brand700, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              voice.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.label.copyWith(color: c.ink),
                            ),
                          ),
                          if (voice.phase == VoicePhase.commands) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: c.brand100,
                                borderRadius: BorderRadius.circular(MemoRadius.pill),
                              ),
                              child: ValueListenableBuilder<int>(
                                valueListenable: voice.countdown,
                                builder: (_, seconds, __) => Text(
                                  '剩余 $seconds 秒',
                                  style: context.text.caption.copyWith(
                                    color: c.brand700,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: MemoText.tabular,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          IconButton(
                            tooltip: '停止预听',
                            onPressed: voice.cancel,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.close_rounded, size: 19, color: c.muted),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  @override Widget build(BuildContext context) => Scaffold(
    body: MemoGlow(child: SafeArea(child: Column(children: [
      if (_selecting) _selectionBar(),
      Expanded(child: Stack(children: [
        loading ? const Center(child: CircularProgressIndicator())
        : error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(error!), TextButton(onPressed: reload, child: const Text('重新加载'))]))
        // A 16px lift on the incoming page, not a cross-fade. An `Opacity` below
        // 1 rasterises the whole page into an offscreen buffer every frame; a
        // transform over children that are already `RepaintBoundary` only
        // recomposites their layers. The switch therefore costs one layer move
        // (200ms) and repaints nothing inside the lists.
        //
        // Each tab keeps its own layer too: a banner or a snackbar appearing over
        // the list no longer repaints the calendar sitting behind it.
        : SlideTransition(position: _tabShift, child: IndexedStack(index: tab, children: [
          RepaintBoundary(child: homePage()),
          RepaintBoundary(child: calendarPage()),
          TickerMode(enabled: tab == 2, child: RepaintBoundary(child: VoicePage(flow: voice))),
          RepaintBoundary(child: settingsPage()),
        ])),
        _voiceOverlayBanner(context),
      ])),
    ]))),

    // The bar is not built while batch mode is on: the selection actions live
    // in the app bar, and a create disc under a screen where every tap toggles
    // a checkbox is a trap. One layout change, once per selection.
    bottomNavigationBar: _selecting ? null : SafeArea(top: false,
      child: MemoTabBar(index: tab, onSelect: _selectTab, onCreate: () => edit())),
  );
  Widget header(String title, String subtitle, {Widget? trailing}) =>
    MemoPageHeader(title: title, subtitle: subtitle, trailing: trailing);
  Widget homePage() {
    final list = store.reminders.where((r) => !r.archived).toList()..sort((a, b) {
      if (a.unread != b.unread) return a.unread ? -1 : 1;
      return a.displayDate.compareTo(b.displayDate);
    });
    final active = list.where((r) => !r.completed && (r.enabled || r.unread)).toList();
    final paused = list.where((r) => !r.enabled && !r.completed && !r.unread).toList();
    final now = DateTime.now();
    // The card summarises the next reminder; the list is the ledger and holds
    // every one of them, including that first task. v0.9.15 dropped the first
    // row to stop the card repeating the list, but that left the rows one
    // short of the count in the page header — on a three-item day you could
    // count two. The two shapes answer different questions ("what is next" vs
    // "how much is there"), and the count is the one people check.
    //
    // Selection mode still drops the card: the card has no checkbox, and on a
    // day with a single reminder hiding it left *nothing* to tick.
    final hero = active.isEmpty || _selecting ? null : active.first;
    // Warm the two backdrop layers for the next couple of taps while the home
    // page is idle. Opening a detail then starts on baked textures instead of
    // painting four full-screen gradients during the entrance animation.
    final media = MediaQuery.of(context);
    CharacterBackdropCache.instance.prewarm(
      speakers: active.take(2).map((r) => reminderArtSpeaker(r, store.defaults)).whereType<String>(),
      size: Size(media.size.width, (media.size.height * .94 - media.padding.bottom).clamp(1.0, double.infinity)),
      palette: context.colors, brightness: Theme.of(context).brightness);
    final rest = active;
    final historyCount = store.reminders.where((r) => r.archived || r.completed).length;
    final today = DateTime(now.year, now.month, now.day);
    // Day buckets instead of one long list. The section is the unit people
    // scan for ("what is left today"), and a pinned header keeps it on screen
    // while the group scrolls under it.
    String bucketOf(DateTime d) {
      final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
      if (diff <= 0) return '今天';
      if (diff == 1) return '明天';
      if (diff < 7) return '本周';
      return '更晚';
    }
    final groups = <String, List<Reminder>>{};
    for (final r in rest) { (groups[bucketOf(r.displayDate)] ??= []).add(r); }
    // "今天还有 N 条" means *behind the card*, so it skips the hero even though
    // the list below now repeats it. When the next reminder is already
    // tomorrow this stays 0 and the card shows nothing, which is honest.
    final todayLeft = rest.skip(hero == null ? 0 : 1)
      .where((r) => bucketOf(r.displayDate) == '今天').length;

    return RefreshIndicator(onRefresh: reload, child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(), slivers: [
      SliverList.list(children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('备忘录', style: context.text.display)),
              MemoIconButton(icon: Icons.search_rounded, tooltip: '搜索提醒', onTap: _openSearch),
              const SizedBox(width: MemoSpace.sm),
              MemoIconButton(icon: Icons.inventory_2_outlined, tooltip: '历史任务', onTap: taskLibrary),
            ]),
            SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Wrap(spacing: 8, children: [
                Text('${now.month}月${now.day}日 · 周${weekdays[now.weekday - 1]}', style: context.text.caption),
                if (active.isNotEmpty) Text('${active.length} 条待办', style: context.text.caption),
              ]),
              TextButton.icon(onPressed: _openScenes, icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('场景模板')),
            ])),
          ])),
        if (hero != null) _reveal(0, heroCard(hero, now, todayLeft)),
        if (store.status['notifications'] != true || store.status['exact'] != true) permissionBanner(),
        if (active.isEmpty) MemoEmptyState(art: const MemoEmptyArt(), icon: Icons.edit_note_rounded,
          title: '留一点空间，给重要的事', subtitle: '点击下方按钮，或用语音创建第一条提醒',
          actionLabel: '新建提醒', onAction: () => edit()),
      ]),
      for (final label in const ['今天', '明天', '本周', '更晚'])
        if (groups[label] case final items?) SliverMainAxisGroup(slivers: [
          SliverPersistentHeader(pinned: true, delegate: _GroupHeader(
            label, items.length, Theme.of(context).brightness, context.colors.accent)),
          SliverList.builder(itemCount: items.length,
            itemBuilder: (_, i) => _reveal(i + 1, reminderCard(items[i]))),
        ]),
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 0), child: MemoCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), onTap: taskLibrary, child: Row(children: [
         Icon(Icons.history_rounded, color: context.colors.brand500, size: 22),
        const SizedBox(width: MemoSpace.md),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('历史任务 · $historyCount 条', style: context.text.subtitle),
          const SizedBox(height: 2),
          Text('完成或主动保留的任务统一收纳，支持搜索和复用', style: context.text.caption),
        ])),
         Icon(Icons.chevron_right_rounded, color: context.colors.muted, size: 20),
      ])))),
      if (paused.isNotEmpty) SliverToBoxAdapter(child: section('未启用', '${paused.length} 条')),
      SliverList.builder(itemCount: paused.length, itemBuilder: (_, i) => _reveal(i + 1, reminderCard(paused[i]))),
      // The bar lives in the Scaffold's bottom slot, so the list ends above it
      // already. 56 clears the 10dp the create disc pokes above the capsule,
      // plus the usual breathing room.
      const SliverToBoxAdapter(child: SizedBox(height: 56)),
    ]));
  }
  /// The one gradient in the app. Its palette depends on the hour, so opening
  /// the app at 23:00 does not look identical to opening it at 09:00.
  Widget heroCard(Reminder r, DateTime now, int todayLeft) => Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
    child: MemoPressScale(scale: 0.982, child: Container(decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(MemoRadius.xxl),
      boxShadow: MemoShadow.heroFor(context.colors.brand600)),
      child: Material(type: MaterialType.transparency, child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: context.colors.heroGradientFor(now.hour)),
          border: Border.all(color: Colors.white.withValues(alpha: .18), width: 1),
          borderRadius: const BorderRadius.all(Radius.circular(MemoRadius.xxl))),
        // The two arcs are clipped by the card, not by their own box: a
        // 240dp disc parked off the top-right corner draws one crescent of
        // 6% white, which is what stops the gradient reading as a flat fill.
        // Same shape language as the logo-less hero in the reference: light
        // enters from the corner, the type sits in the dark half.
        child: ClipRRect(borderRadius: BorderRadius.circular(MemoRadius.xxl),
          child: InkWell(onTap: () => _selecting ? _togglePick(r) : _openDetail(r),
          onLongPress: () => _togglePick(r),
          borderRadius: BorderRadius.circular(MemoRadius.xxl),
          child: Stack(children: [
            // Light enters from outside the top-right corner. A radial wash
            // has no edge to follow, which is the point: two hard discs (the
            // first version) read as a watermark, not as light.
            Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
              gradient: RadialGradient(center: const Alignment(1.25, -1.55), radius: 1.45,
                colors: [Colors.white.withValues(alpha: .12), Colors.white.withValues(alpha: 0)],
                stops: [0, .96]))))),
            Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: const Alignment(0, .68),
                colors: [MemoColor.heroSheen, MemoColor.heroSheenEnd]))))),
            Padding(padding: const EdgeInsets.fromLTRB(22, 20, 22, 21),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(MemoRadius.pill),
                    border: Border.all(color: Colors.white.withValues(alpha: .22), width: .8),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(r.unread ? Icons.mark_email_unread_outlined : Icons.notifications_active_outlined,
                      color: context.colors.onBrand, size: 16),
                    const SizedBox(width: 6),
                    Text(r.unread ? '待确认提醒' : '下一条提醒',
                      style: context.text.label.copyWith(color: context.colors.onBrand)),
                  ]),
                ),
                const Spacer(),
                // The card is the only reminder on a one-item day, so it needs
                // the same exits a row has. The arrow promised "tap to open"
                // and delivered nothing else: no archive, no delete.
                SizedBox(width: 40, height: 40, child: PopupMenuButton<String>(
                  tooltip: '更多操作', padding: EdgeInsets.zero, iconSize: 20,
                  icon: Icon(Icons.more_horiz_rounded, color: context.colors.onBrand),
                  onSelected: (v) async {
                    if (v == 'edit') { await edit(r); }
                    else if (v == 'archive') { await finishTask(r); }
                    else { await remove(r); }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('编辑')),
                    PopupMenuItem(value: 'archive', child: Text('结束并保留')),
                    PopupMenuItem(value: 'delete', child: Text('删除')),
                  ]))]),
              const SizedBox(height: MemoSpace.md),
              // The clock is the one piece of text that changes when the next
              // reminder does. Swapping it instead of replacing it makes the
              // hero read as "the top moved on" rather than "the page blinked".
              //
              // The countdown sits on the clock's line, where the card had
              // nothing: "19:30" answers *when*, and the pill answers *how
              // long*. It is a child widget with its own minute timer, so the
              // gradient, the title and the menu are not rebuilt to move it.
              // Wrap, not Row: at 1.6× system type the clock and the pill are
              // wider than the card, and an ellipsised countdown is the one
              // thing on this card that must not be cut. The pill drops to its
              // own line instead, still left-aligned under the time.
              Wrap(crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10, runSpacing: 6, children: [
                MemoNumberSwap(r.displayTime, style: context.text.heroTime),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(MemoRadius.pill)),
                  child: MemoCountdown(target: r.displayDate,
                    pastPrefix: r.unread ? '已提醒 ' : '已过 ',
                    style: context.text.caption.copyWith(color: context.colors.onBrand,
                      fontSize: 12, height: 1.15, fontWeight: FontWeight.w500,
                      letterSpacing: .1))),
              ]),
              const SizedBox(height: 9),
              Text(r.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.heroTitle),
              const SizedBox(height: 13),
              // Left: when this one fires. Right: what the list cannot say by
              // itself — how much of today is still queued behind the card.
              Row(children: [
                Expanded(child: Text(dateLabel(r.displayDate) + (r.repeat != 'none' ? ' · ${r.repeatLabel}' : ''),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: context.text.caption.copyWith(color: context.colors.onBrandSoft, letterSpacing: .2))),
                if (todayLeft > 0) Padding(padding: const EdgeInsets.only(left: 10),
                  child: Text('今天还有 $todayLeft 条', style: context.text.caption.copyWith(
                    color: context.colors.onBrand, letterSpacing: .2))),
              ]),
            ])),
          ]))))))));
  Key? settingKey(String title) => title == _settingsTargetTitle ? _settingsTargetKey : null;
  Widget section(String title, String subtitle) =>
    KeyedSubtree(key: settingKey(title), child: MemoSectionHeader(title, trailing: subtitle));
  Widget permissionBanner() => Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    child: MemoBanner(icon: Icons.info_outline_rounded,
      text: '请在设置中开启通知与精确定时权限', onTap: () => _selectTab(3)));
  /// The facts that used to be one grey run-on sentence, now one chip each.
  ///
  /// Colour separates *kinds* of fact at a glance: brand means it repeats,
  /// amber means something is in flight, green means the audio is ready, red
  /// means a render failed, grey means paused or gone. A missing chip is also
  /// information — speech is off, so there is nothing to say about it.
  List<Widget> _statusChips(Reminder r, bool dim) {
    final chips = <Widget>[];
    if (dim) {
      // History describes the saved configuration, not today's audio cache or
      // whether a completed repeat is still scheduled. Reuse the home brand
      // tokens so both icons and text follow the user's accent in either theme.
      chips.add(MemoTag(r.repeatLabel, icon: r.repeat == 'none'
        ? Icons.event_outlined : Icons.repeat_rounded));
      chips.add(MemoTag(switch (r.speechMode) {
        'on' => '语音开启', 'inherit' => '语音跟随默认', _ => '语音关闭',
      }, icon: switch (r.speechMode) {
        'on' => Icons.volume_up_outlined,
        'inherit' => Icons.settings_voice_outlined,
        _ => Icons.volume_off_outlined,
      }));
      return chips;
    }
    // No "已结束" chip: this builder only meets an ended row inside the history
    // page, where every row is ended — a label repeated down the whole list is
    // noise, not information.
    if (!dim) {
      if (!r.enabled) {
        chips.add(const MemoTag('未启用', tone: MemoTagTone.neutral));
      } else if (r.unread) {
        chips.add(MemoTag('待确认 ${r.attempts}/${r.totalCount}', emphasized: true));
      }
    }
    if (!dim && r.repeat != 'none') {
      chips.add(MemoTag(r.repeatLabel, tone: MemoTagTone.brand, icon: Icons.repeat_rounded));
    }
    if (!dim) {
      switch (r.speechState) {
        case 'ready':
          chips.add(const MemoTag('语音就绪', tone: MemoTagTone.success, icon: Icons.check_rounded));
        case 'preparing':
          chips.add(const MemoTag('语音准备中', tone: MemoTagTone.warning, icon: Icons.graphic_eq_rounded));
        case 'error':
          chips.add(const MemoTag('语音失败', tone: MemoTagTone.danger, icon: Icons.error_outline_rounded));
        case 'missing':
          chips.add(const MemoTag('待生成语音', tone: MemoTagTone.neutral, icon: Icons.mic_none_rounded));
      }
    }
    return chips;
  }
  /// One row, not one card.
  ///
  /// The list used to be a stack of rounded boxes with a 3px status bar on each
  /// — eight reminders read as eight separate objects competing for attention,
  /// which is why the page felt heavy no matter how the type was tuned. A row
  /// over a hairline reads as one schedule: the clock column forms a single
  /// vertical line, the titles form another, and only the hero card is still a
  /// container. That single container is what gives the page a top.
  ///
  /// [selection] exists because the history route reuses this builder: the
  /// method's own `context` belongs to the home page, so the set cannot be
  /// discovered from the calling page's context. Passing it in keeps one row
  /// implementation for both screens with no shared mutable state.
  Widget reminderCard(Reminder r, {MemoSelection? selection}) {
    final dim = r.completed || r.archived;
    final pick = selection ?? _selection;
    final selecting = pick.active;
    final picked = pick.contains(r.id);
    // Unread keeps the amber, but on the clock only. A tinted word is enough
    // signal at this size and costs no extra chip; `amberInk` on light, because
    // the brighter amber only clears 3.1:1 against the page.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clockTint = dim ? context.colors.muted
      : r.unread ? (isDark ? context.colors.amber : context.colors.amberInk)
      : context.colors.ink;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MemoRadius.lg),
      side: picked
          ? BorderSide(color: context.colors.brand600, width: 1.5)
          : BorderSide(color: isDark ? MemoColor.cardDarkRim : context.colors.line, width: 1),
    );
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: MemoPressScale(
        scale: 0.982,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MemoRadius.lg),
            boxShadow: isDark ? null : MemoShadow.card,
          ),
          child: Material(
            color: picked ? context.colors.brand50 : context.colors.surface,
            shape: cardShape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: cardShape,
              onTap: selecting ? () { HapticFeedback.selectionClick(); pick.toggle(r.id); } : () => _openDetail(r),
              onLongPress: () { HapticFeedback.selectionClick(); pick.toggle(r.id); },
              child: Padding(
                padding: EdgeInsets.fromLTRB(selecting ? 14 : 14, 14, 8, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (selecting) Padding(padding: const EdgeInsets.only(right: 12, top: 3),
              child: Icon(picked ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: picked ? context.colors.brand600 : context.colors.outline, size: 22))
            else Padding(padding: const EdgeInsets.only(right: 10, top: 4),
              child: Container(
                width: 3.5, height: 34,
                decoration: BoxDecoration(
                  gradient: dim
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: r.unread
                              ? [context.colors.amber, context.colors.amberDeep]
                              : [context.colors.brand400, context.colors.brand500],
                        ),
                  color: dim ? context.colors.lineStrong : null,
                  borderRadius: BorderRadius.circular(MemoRadius.pill),
                ),
              )),
            // Fixed 56dp rail: the clocks line up down the page even when one
            // of them is "9:05" and the next is "23:45".
            SizedBox(width: 60, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // An ended row shows the time it was *scheduled* for. Reading
              // `displayDate` here printed "今天 17:16" next to a header dated
              // two days ago: nextTrigger is already 0, so it fell through to
              // the draft date.
              Text(dim ? r.time : r.displayTime, maxLines: 1, style: context.text.cardTime.copyWith(
                height: 1.1, color: clockTint)),
              const SizedBox(height: 3),
              Text(railDay(dim ? r.date : r.displayDate), maxLines: 1,
                style: context.text.caption.copyWith(
                fontSize: 12, height: 1.2, letterSpacing: .2)),
            ])),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.text, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: context.text.cardTitle.copyWith(color: dim ? context.colors.muted : context.colors.ink)),
              if (_statusChips(r, dim) case final chips when chips.isNotEmpty) ...[
                const SizedBox(height: 7),
                // Wrap, not Row: at 320dp three chips ("待确认 1/3" + "每天" +
                // "语音准备中") measure wider than the title column, and a Row
                // would clip the last one instead of putting it on a second
                // line. Chips are the point here — losing one defeats it.
                Wrap(spacing: 6, runSpacing: 5, children: chips),
              ],
            ])),
            if (selecting) const SizedBox(width: 10)
            // An ended row trades the ⋯ for a verb. It has exactly one useful
            // next step, and a menu that hides it behind two taps is the
            // reason "reuse an old task" felt like a search problem.
            else if (dim) Padding(padding: const EdgeInsets.only(top: 3, right: 2),
              child: _historyAction(r))
            else SizedBox(width: 34, height: 40, child: PopupMenuButton<String>(tooltip: '更多操作',
              padding: EdgeInsets.zero, iconSize: 18, onSelected: (v) async {
              if (v == 'edit') { await edit(r); }
              else if (v == 'archive') { await finishTask(r); }
              else { await remove(r); }
            }, itemBuilder: (_) => [PopupMenuItem(value: 'edit', child: Text(r.archived || r.completed ? '编辑并复用' : '编辑')),
              if (!r.archived && !r.completed) const PopupMenuItem(value: 'archive', child: Text('结束并保留')),
              const PopupMenuItem(value: 'delete', child: Text('删除'))])),
          ]),
        ))))));
    final lined = row;
    // Swipe is disabled while picking: a horizontal drag would otherwise fight
    // the selection gesture and dismiss rows the user meant to tick.
    if (selecting) return lined;
    // Ended rows swipe to a plain delete, not the archive sheet: they are
    // already archived or done, so the only destructive verb left is removal.
    if (dim) {
      return Dismissible(key: ValueKey('history-${r.id}'),
        direction: DismissDirection.endToStart,
        background: const SizedBox.shrink(),
        secondaryBackground: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          child: Container(alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: context.colors.dangerSurface,
              borderRadius: BorderRadius.circular(MemoRadius.lg),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.delete_outline_rounded, color: context.colors.danger, size: 20),
              const SizedBox(width: 6),
              Text('删除', style: context.text.label.copyWith(color: context.colors.danger)),
            ]))),
        confirmDismiss: (_) async { await _deleteHistory(r); return false; },
        child: lined);
    }
    return Dismissible(key: ValueKey('task-${r.id}-${r.activeOccurrence}-${r.attempts}'), direction: DismissDirection.endToStart,
      background: const SizedBox.shrink(),
      secondaryBackground: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
        child: Container(alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: context.colors.brand100,
            borderRadius: BorderRadius.circular(MemoRadius.lg),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.archive_outlined, color: context.colors.brand700, size: 20), const SizedBox(width: 6),
            Text('保留 / 删除', style: context.text.label.copyWith(color: context.colors.brand700)),
          ]))),
      confirmDismiss: (_) async {
        await finishTask(r);
        return false;
      }, child: lined);
  }
  // Marks for the visible month, computed once per (data, month) pair instead of
  // scanning every reminder inside all 42 grid cells on every rebuild.
  List<Reminder>? _marksSource;
  DateTime? _marksMonth;
  Set<int> _marks = const <int>{};
  Set<int> _monthMarks(DateTime first, int count) {
    if (identical(_marksSource, store.reminders) && _marksMonth == first) return _marks;
    final marks = <int>{};
    for (var d = 1; d <= count; d++) {
      final date = DateTime(first.year, first.month, d);
      if (store.reminders.any((r) => calendarOccursOn(r, date))) marks.add(d);
    }
    _marksSource = store.reminders; _marksMonth = first; _marks = marks;
    return marks;
  }
  Widget calendarPage() {
    final first = DateTime(calendarMonth.year, calendarMonth.month);
    final count = DateTime(first.year, first.month + 1, 0).day;
    final offset = first.weekday - 1;
    final marks = _monthMarks(first, count);
    final list = store.reminders.where((r) => calendarOccursOn(r, selectedDate)).toList()..sort((a, b) => a.time.compareTo(b.time));
    final active = list.where((r) => !r.completed && !r.archived).toList();
    final history = list.where((r) => r.completed || r.archived).toList();
    return CustomScrollView(slivers: [SliverList.list(children: [
      header('提醒日历', '每一天，都安排得刚刚好'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: MemoCard(child: Column(children: [
        Row(children: [Expanded(child: Align(alignment: Alignment.centerLeft,
            child: AnimatedSwitcher(duration: MemoMotion.fast, transitionBuilder: (child, t) =>
              FadeTransition(opacity: t, child: child),
              child: Text('${first.year}年${first.month}月', key: ValueKey('${first.year}-${first.month}'),
                style: context.text.title)))),
          IconButton(tooltip: '上个月', onPressed: () => _shiftMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
          IconButton(tooltip: '下个月', onPressed: () => _shiftMonth(1), icon: const Icon(Icons.chevron_right_rounded))]),
        Row(children: weekdays.map((s) => Expanded(child: Center(child: Text(s, style: context.text.caption)))).toList()),
        const SizedBox(height: MemoSpace.md),
        Material(type: MaterialType.transparency, child: GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 4),
          itemCount: ((count + offset) / 7).ceil() * 7,
          itemBuilder: (_, i) {
            final d = i - offset + 1;
            if (d < 1 || d > count) return const SizedBox.shrink();
            final date = DateTime(first.year, first.month, d);
            final selected = sameDay(date, selectedDate);
            final today = sameDay(date, DateTime.now());
            final has = marks.contains(d);
            final selectedInk = inkOn(context.colors.brand500);
            // The selected day is a disc, not a rounded square: at 44dp a
            // 14dp radius still reads as a tile, and a tile inside a 28dp card
            // is a second corner language on the same screen.
            final radius = BorderRadius.circular(selected ? MemoRadius.pill : MemoRadius.md);
            return Ink(
              decoration: BoxDecoration(
                color: selected ? context.colors.brand500 : Colors.transparent,
                borderRadius: radius,
              ),
              child: InkWell(
                onTap: () { HapticFeedback.selectionClick(); setState(() => selectedDate = date); },
                borderRadius: radius,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$d', style: TextStyle(
                      color: selected ? selectedInk : today ? context.colors.brand700 : context.colors.ink,
                      fontWeight: selected ? FontWeight.w600 : today ? FontWeight.w500 : FontWeight.w400,
                      fontSize: 14, fontFeatures: MemoText.tabular)),
                    const SizedBox(height: 3),
                    Container(width: 4, height: 4, decoration: BoxDecoration(shape: BoxShape.circle,
                      color: has ? selected ? selectedInk : context.colors.brand500 : Colors.transparent)),
                  ],
                ),
              ),
            );
          })),
      ]))),
      section('${selectedDate.month}月${selectedDate.day}日', '${list.length} 个提醒'),
      if (list.isEmpty) MemoEmptyState(art: const MemoEmptyArt(kind: MemoEmptyKind.history), icon: Icons.event_available_rounded,
        title: '这一天还没有提醒', subtitle: '点击 + 添加一件值得记住的事',
        actionLabel: '新建提醒', onAction: () => edit()),
    ]),
      if (active.isNotEmpty) SliverToBoxAdapter(child: section('待提醒与暂停', '')),
      SliverList.builder(itemCount: active.length, itemBuilder: (_, i) => reminderCard(active[i])),
      if (history.isNotEmpty) SliverToBoxAdapter(child: section('当天历史任务', '按保留的计划日期整理')),
      SliverList.builder(itemCount: history.length, itemBuilder: (_, i) => reminderCard(history[i])),
      // The bar lives in the Scaffold's bottom slot, so the list ends above it
      // already. 56 clears the 10dp the create disc pokes above the capsule,
      // plus the usual breathing room.
      const SliverToBoxAdapter(child: SizedBox(height: 56)),
    ]);
  }
  Widget settingsPage() => SettingsPage(onOpen: _openSettingsSection, currentValue: _settingValue,
    version: (store.status['version'] as String? ?? '').isEmpty ? '本机离线' : 'v${store.status['version']}');
  void _settingsAction(BuildContext sheetContext, String action) {
    if (ModalRoute.of(sheetContext)?.isCurrent == true) Navigator.pop(sheetContext, action);
  }
  Future<void> _openSettingsSection(SettingsSection section, {SettingsEntry? target}) async {
    if (!mounted || _settingsSheetOpen) return;
    _settingsSheetOpen = true; _entryPending = false; _entryEpoch++;
    _settingsTargetTitle = target?.anchor;
    _settingsTargetKey = target == null ? null : GlobalKey();
    if (voice.active || voice.pending != null) {
      unawaited(voice.pause(keepDraft: false).catchError((Object e) { toast(niceError(e), error: true); }));
    }
    String? action;
    try {
      action = await showModalBottomSheet<String>(context: context, isScrollControlled: true,
        useSafeArea: true, backgroundColor: Colors.transparent, barrierColor: context.colors.ink.withValues(alpha: .20),
        builder: (_) => SettingsSheet(section: section, changes: Listenable.merge([store, appearance]),
          messengerKey: _settingsMessenger, targetKey: _settingsTargetKey, target: target,
          items: (sheetContext) => _settingsItems(section.category, sheetContext)));
    } finally {
      _settingsSheetOpen = false; _entryPending = false; _entryEpoch++;
      _settingsTargetTitle = null; _settingsTargetKey = null;
      if (mounted) setState(() {});
    }
    if (!mounted) return;
    if (action == 'history') await taskLibrary();
    if (action == 'voice' && _foreground) { setState(() => tab = 0); await voice.startCommands(); }
  }
  String _settingValue(SettingsEntry entry) {
    final d = store.defaults, s = store.status;
    String toggle(bool value) => value ? '已开启' : '已关闭';
    return switch (entry.id) {
      'themeMode' => switch (appearance.value.mode) {
        ThemeMode.light => '浅色', ThemeMode.dark => '深色', _ => '跟随系统'},
      'accent' => appearance.value.accent.label,
      'presentation' => d['presentation'] == 'drawer' ? '仅通知栏' : '横幅和通知栏',
      'lockscreen' => d['lockscreen'] == 'hidden' ? '不在锁屏显示' : '隐藏正文',
      'vibration' => vibrationLabel(d['vibration'] as String? ?? 'three'),
      'sound' => toggle(d['sound'] as bool? ?? true),
      'ringtone' => (d['ringtone'] as String? ?? '').isEmpty ? '系统默认' : '已选择铃声',
      'interval' => '${d['intervalMinutes'] ?? 5} 分钟',
      'count' => '${d['totalCount'] ?? 3} 次（含首次）',
      'wake' => toggle(d['wakeScreen'] as bool? ?? true),
      'popup' => s['popupEnabled'] != true ? '已关闭' : s['popupPermission'] == true ? '已开启' : '等待悬浮窗授权',
      'handsFree' => toggle(d['handsFree'] as bool? ?? false),
      'autoStop' => toggle(d['voiceAutoStop'] as bool? ?? true),
      'silence' => '${d['voiceSilenceSeconds'] ?? 5} 秒',
      'asrRetention' => asrBackgroundRetentionLabel(d['asrBackgroundRetentionSeconds']),
      'offline' => '已内置 · 无需联网',
      'groups' => '${store.voiceGroups.length} 个角色组',
      'speechMode' => toggle(d['speechMode'] == 'on'),
      'speechVoice' => d['speechRandom'] == true ? '随机音色' : speechVoiceLabel(d['speechVoice'] as String? ?? '228'),
      'speechRandom' => toggle(d['speechRandom'] as bool? ?? false),
      'speechGroup' => (d['speechRandomGroup'] as String? ?? '').isEmpty ? '全部角色' : '已选择角色组',
      'speechSource' => voiceLanguages[d['speechRandomLanguage'] ?? 'all'] ?? '不限配音来源',
      'speechGender' => voiceGenders[d['speechRandomGender'] ?? 'all'] ?? '不限角色性别',
      'speechPreview' => d['speechRandom'] == true ? '试听随机音色' : '试听固定音色',
      'speechRate' => '${d['speechRate'] ?? 1.0} 倍速',
      'speechVariation' => '声音 ${d['speechNoiseScale'] ?? .6} · 节奏 ${d['speechNoiseScaleW'] ?? .668}',
      'speechLock' => d['speechHideLocked'] == false ? '允许播报正文' : '隐藏播报正文',
      'speechRepeat' => toggle(d['speechRepeat'] as bool? ?? true),
      'speechAnnounceRetry' => toggle(d['speechAnnounceRetry'] as bool? ?? false),
      'speechStatus' || 'prepareSpeech' => speech.status.value,
      'reliable' => toggle(s['reliableMode'] as bool? ?? true),
      'service' => s['guardianRunning'] == true ? '正在维护提醒' : '当前未运行',
      'notifications' => s['notifications'] == true ? '已授权' : '未授权',
      'exact' || 'schedule' => s['exact'] == true ? '精确定时已可用' : '需授权',
      'battery' => s['battery'] == true ? '不受电池优化' : '请检查系统设置',
      'history' => '${store.reminders.where((r) => r.archived || r.completed).length} 条记录',
      'cleanup' => toggle(s['cleanupPrompts'] as bool? ?? true),
      'testDelete' => toggle(s['testAutoDelete'] as bool? ?? true),
      'test' => '按当前默认样式测试一次',
      'lastReceived' => eventTime(s['lastReceived']),
      'lastRestored' => eventTime(s['lastRestored']),
      'styles' => '${(s['notificationStyles'] as List? ?? []).length} 种样式',
      'signing' => '固定签名 · 支持覆盖更新',
      _ => '点击前往查看',
    };
  }
  /// Two choices, not a colour wheel: four ramps × two brightness modes is
  /// enough to feel personal and still leaves every pair contrast-checked.
  List<Widget> _appearanceItems(BuildContext sheetContext) {
    final brightness = Theme.of(sheetContext).brightness;
    return [
      section('主题模式', '跟随系统时，深色由系统在夜间自动切换'),
      settingsGroup([
        for (final (mode, title, subtitle) in const [
          (ThemeMode.system, '跟随系统', '系统切到深色时自动跟随，无需手动'),
          (ThemeMode.light, '浅色', '白底，白天或强光下更清楚'),
          (ThemeMode.dark, '深色', '近黑底，夜间不刺眼'),
        ]) ListTile(
          key: mode == ThemeMode.system ? settingKey('主题模式') : null,
          title: Text(title), subtitle: Text(subtitle),
          trailing: Icon(appearance.value.mode == mode ? Icons.check_circle_rounded : Icons.circle_outlined,
            color: appearance.value.mode == mode ? context.colors.brand500 : context.colors.outline, size: 22),
          onTap: () { HapticFeedback.selectionClick(); appearance.setMode(mode); }),
      ]),
      section('强调色', '按钮、主卡渐变与强调文字跟随这个颜色'),
      settingsGroup([_accentPicker(brightness)]),
    ];
  }

  void _pickRandomAccent() {
    final others = MemoAccent.values.where((a) => a != appearance.value.accent).toList();
    if (others.isEmpty) return;
    HapticFeedback.selectionClick();
    appearance.setAccent(others[math.Random().nextInt(others.length)]);
  }

  Widget _accentSwatch(MemoAccent accent, Brightness brightness) {
    final active = appearance.value.accent == accent;
    final swatch = brandFor(accent, brightness).c500;
    return Expanded(child: GestureDetector(
      key: ValueKey('accent-${accent.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () { HapticFeedback.selectionClick(); appearance.setAccent(accent); },
      child: Column(children: [
        AnimatedContainer(duration: MemoMotion.fast, curve: MemoMotion.curve, height: 42,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: swatch,
            borderRadius: BorderRadius.circular(MemoRadius.md),
            border: Border.all(width: 2,
              color: active ? context.colors.ink : Colors.transparent)),
          child: active
            ? Icon(Icons.check_rounded, size: 20, color: inkOn(swatch)) : null),
        const SizedBox(height: 6),
        Text(accent.label, style: context.text.caption.copyWith(
          color: active ? context.colors.ink : context.colors.muted,
          fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
      ])));
  }

  Widget _accentPicker(Brightness brightness) {
    final all = MemoAccent.values;
    final firstRow = all.take(4).toList();
    final secondRow = all.skip(4).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(children: [
        Row(children: [for (final accent in firstRow) _accentSwatch(accent, brightness)]),
        if (secondRow.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [for (final accent in secondRow) _accentSwatch(accent, brightness)]),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('accent-random-button'),
            onPressed: _pickRandomAccent,
            icon: const Icon(Icons.shuffle_rounded, size: 18),
            label: const Text('随机换一套美术色卡'),
          ),
        ),
      ]),
    );
  }

  List<Widget> _settingsItems(SettingsCategory category, BuildContext sheetContext) => switch (category) {
    SettingsCategory.appearance => _appearanceItems(sheetContext),
    SettingsCategory.reminders => [
    section('默认提醒', '新提醒使用这些设置'),
    settingsGroup([
      NotificationDisplayOptions(defaultSettings: true,
        presentation: store.defaults['presentation'] as String? ?? 'banner',
        lockscreen: store.defaults['lockscreen'] as String? ?? 'private',
        onPresentationChanged: (v) async { store.defaults['presentation'] = v; await persistDefaults(); },
        onLockscreenChanged: (v) async { store.defaults['lockscreen'] = v; await persistDefaults(); }),
      settingRow(Icons.tune_rounded, '默认样式的系统设置', '管理此样式的横幅与锁屏权限',
        () => store.openNotificationSettings(store.draft())),
      settingRow(Icons.vibration, '振动模式', vibrationLabel(store.defaults['vibration'] as String? ?? 'three'), () async {
        final v = await chooseVibration(context, store.defaults['vibration'] as String? ?? 'three');
        if (v != null) { store.defaults['vibration'] = v; await persistDefaults(); }
      }),
      SwitchListTile(key: settingKey('铃声'), title: const Text('铃声'), subtitle: const Text('到时播放系统通知铃声'),
        value: store.defaults['sound'] as bool? ?? true, onChanged: (v) async { store.defaults['sound'] = v; await persistDefaults(); }),
      settingRow(Icons.music_note_outlined, '选择系统铃声', (store.defaults['ringtone'] as String? ?? '').isEmpty ? '系统默认' : '已选择', () async {
        try {
          final uri = await native.invokeMethod<String>('pickRingtone', store.defaults['ringtone'] ?? '');
          if (uri != null) { store.defaults['ringtone'] = uri; await persistDefaults(); }
        } catch (e) { toast(niceError(e), error: true); }
      }),
      settingRow(Icons.timer_outlined, '未读再次提醒间隔', '${store.defaults['intervalMinutes'] ?? 5} 分钟', () async {
        final n = await numberDialog(context, '再次提醒间隔（分钟）', store.defaults['intervalMinutes'] as int? ?? 5, 1, 1440);
        if (n != null) { store.defaults['intervalMinutes'] = n; await persistDefaults(); }
      }),
      settingRow(Icons.repeat_rounded, '提醒总次数', '${store.defaults['totalCount'] ?? 3} 次（含首次）', () async {
        final n = await numberDialog(context, '提醒总次数（包含第一次）', store.defaults['totalCount'] as int? ?? 3, 1, 20);
        if (n != null) { store.defaults['totalCount'] = n; await persistDefaults(); }
      }),
      SwitchListTile(key: settingKey('尝试亮屏'), title: const Text('尝试亮屏'), subtitle: const Text('不解锁屏幕，受手机系统设置影响'),
        value: store.defaults['wakeScreen'] as bool? ?? true, onChanged: (v) async { store.defaults['wakeScreen'] = v; await persistDefaults(); }),
    ]),
    section('亮屏弹窗', '在其他应用或桌面也显示提醒小卡片'),
    settingsGroup([
      SwitchListTile(key: settingKey('亮屏弹窗增强'), title: const Text('亮屏弹窗增强'),
        subtitle: Text(store.status['popupEnabled'] == true
          ? store.status['popupPermission'] == true ? '已授权：仅解锁亮屏显示，10秒自动收起，未读仍会重试' : '等待悬浮窗授权：请重新开启并在系统页面允许'
          : '开启后需允许“显示在其他应用上层”；锁屏不显示浮窗正文'),
        value: store.status['popupEnabled'] as bool? ?? false,
        onChanged: (enabled) async {
          try { await native.invokeMethod('popupMode', enabled); await reload(); }
          catch (e) { await reload(); toast(niceError(e), error: true); return; }
          toast(enabled ? store.status['popupPermission'] == true ? '亮屏弹窗增强已开启' : '已保存，请在系统页面允许悬浮窗权限' : '亮屏弹窗增强已关闭');
        }),
      const ListTile(subtitle: Text('适用于“横幅和通知栏”提醒。点击已读或横向滑动确认；收起及自动消失均保持未读。系统横幅仍需在对应通知样式中允许，部分应用可限制悬浮窗。')),
      if ((store.status['popupError'] as String? ?? '').isNotEmpty)
        Padding(padding: const EdgeInsets.all(16), child: Text(store.status['popupError'] as String)),
    ]),
    ],
    SettingsCategory.voiceInput => [
    section('免手操作', ''), settingsGroup([
      SwitchListTile(key: settingKey('打开应用后预听'), title: const Text('打开应用后预听'),
        subtitle: const Text('从桌面或其他应用返回后预听15秒'),
        value: store.defaults['handsFree'] as bool? ?? false,
        onChanged: (v) async { store.defaults['handsFree'] = v; await persistDefaults(); }),
    ]),
    settingsHint('可连续说“开始录音，多任务模式，时间和事情”；未指定模式时按单任务录入。切换Tab不会重新开麦。'),
    section('录音', ''), settingsGroup([
      SwitchListTile(key: settingKey('静音后自动结束'), title: const Text('静音后自动结束'),
        subtitle: const Text('说完后自动进入确认'),
        value: store.defaults['voiceAutoStop'] as bool? ?? true,
        onChanged: (v) async { store.defaults['voiceAutoStop'] = v; await persistDefaults(); }),
      settingRow(Icons.timer_outlined, '自动停录等待', "${store.defaults['voiceSilenceSeconds'] ?? 5} 秒", () async {
        final seconds = await showDialog<int>(context: context, builder: (c) => SimpleDialog(title: const Text('连续无声多久后停录'),
          children: [for (var i = 3; i <= 10; i++) SimpleDialogOption(onPressed: () => Navigator.pop(c, i), child: Text('$i 秒'))]));
        if (seconds != null) { store.defaults['voiceSilenceSeconds'] = seconds; await persistDefaults(); }
      }),
    ]),
    settingsHint('单次录音最长45秒，确认过程不播放语音。'),
    section('模型与性能', ''), settingsGroup([
      settingRow(Icons.memory_outlined, '离线识别模型后台保留时长',
        asrBackgroundRetentionLabel(store.defaults['asrBackgroundRetentionSeconds']), () async {
        final seconds = await showDialog<int>(context: context, builder: (c) => SimpleDialog(
          title: const Text('离线识别模型后台保留时长'),
          children: [for (final value in asrBackgroundRetentionOptions) SimpleDialogOption(
            onPressed: () => Navigator.pop(c, value), child: Text(asrBackgroundRetentionLabel(value)))]));
        if (seconds != null) {
          store.defaults['asrBackgroundRetentionSeconds'] = seconds;
          await persistDefaults();
        }
      }),
    ]),
    settingsHint('默认保留30秒，返回时可复用已加载的模型。后台立即关闭麦克风；内存紧张、生成播报语音或系统回收进程时可能提前释放。'),
    section('识别方式', ''), settingsGroup([
      ListTile(key: settingKey('本机离线'), leading:  Icon(Icons.shield_outlined, color: context.colors.brand500), title: const Text('本机离线'),
        subtitle: const Text('录音只在本机识别'), trailing: const MemoTag('已内置')),
    ]),
    settingsHint('无需联网。首次准备或从后台返回时，可能需要稍候。'),
    Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 4), child: FilledButton.tonalIcon(key: settingKey('试用免手输入'),
      onPressed: () => _settingsAction(sheetContext, 'voice'),
      style: FilledButton.styleFrom(backgroundColor: context.colors.brand100, foregroundColor: context.colors.brand500),
      icon: const Icon(Icons.mic_none_rounded), label: const Text('试用免手输入'))),
    ],
    SettingsCategory.speech => [
    section('离线语音播报', 'VITS-MNN · 804个音色条目'), settingsGroup([
      settingRow(Icons.groups_outlined, '我的角色组', '${store.voiceGroups.length} 个组 · 创建专属随机音色范围', () async {
        await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => VoiceGroupsPage(store: store)));
        await reload();
      }),
      defaultSpeechOptions(),
      ValueListenableBuilder<String>(valueListenable: speech.status, builder: (_, value, child) => ListTile(key: settingKey('语音准备状态'),
        leading:  Icon(Icons.graphic_eq, color: context.colors.brand500), title: const Text('语音准备状态'), subtitle: Text(value))),
      settingRow(Icons.refresh, '重新准备提醒语音', '补齐未完成的音频，不改变提醒时间', () async {
        await speech.preparePending(retry: true); await reload(); toast(speech.status.value);
      }),
      if (((store.status['speech'] as Map?)?['error'] as String? ?? '').isNotEmpty)
        ListTile(subtitle: Text((store.status['speech'] as Map)['error'] as String)),
    ]),
    ],
    SettingsCategory.background => [
    section('后台可靠性', '增强最近任务关闭后的提醒维护'),
    settingsGroup([
      SwitchListTile(key: settingKey('可靠提醒模式'), title: const Text('可靠提醒模式'),
        subtitle: const Text('有待触发任务时显示静默常驻通知，提高后台可靠性；不能绕过系统强行停止'),
        value: store.status['reliableMode'] as bool? ?? true,
        onChanged: (enabled) async {
          try { await native.invokeMethod('reliableMode', enabled); await reload(); toast(enabled ? '可靠提醒模式已开启' : '可靠提醒模式已关闭'); }
          catch (e) { await reload(); toast(niceError(e), error: true); }
        }),
      ListTile(leading:  Icon(Icons.shield_outlined, color: context.colors.brand500), key: settingKey('提醒服务状态'), title: const Text('提醒服务状态'),
        subtitle: Text(store.status['reliableMode'] == false ? '可靠模式已关闭，仍保留系统闹钟'
          : store.status['guardianRunning'] == true ? '正在维护待触发提醒'
          : ((store.status['pending'] as Map?)?['count'] as int? ?? 0) == 0 ? '没有待触发任务，无需常驻运行'
          : '尚未检测到运行，请检查下方系统提示')),
      if ((store.status['guardianError'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.all(16),
        child: Text(store.status['guardianError'] as String, style:  TextStyle(color: context.colors.muted, fontSize: 12))),
    ]),
    section('隐私与提醒权限', ''),
    settingsGroup([
      ListTile(leading:  Icon(Icons.notifications_none, color: context.colors.brand500), key: settingKey('通知权限'), title: const Text('通知权限'),
        subtitle: Text(store.status['notifications'] == true ? '已开启' : '未开启，请在提醒自检中授权')),
      ListTile(key: settingKey('锁屏内容保护'), leading:  Icon(Icons.lock_outline, color: context.colors.brand500), title: const Text('锁屏内容保护'),
        subtitle: const Text('使用系统锁屏隐私保护，解锁自动显示正文；不使用全屏通知')),
      settingRow(Icons.alarm_on_rounded, '精确定时权限', store.status['exact'] == true ? '已开启' : '需开启', () => native.invokeMethod('requestExact')),
      settingRow(Icons.battery_saver_outlined, '后台运行', store.status['battery'] == true ? '不受电池优化' : '检查电池优化', () => native.invokeMethod('batterySettings')),
      settingRow(Icons.phonelink_setup_rounded, '应用系统设置', '荣耀应用启动管理', () => native.invokeMethod('appSettings')),
    ]),
    ],
    SettingsCategory.data => [
    section('任务整理', '完成记录自动收起，保留以后使用'),
    settingsGroup([
      ListTile(key: settingKey('历史任务'), title: const Text('历史任务'), subtitle: const Text('完成与主动保留的记录合并显示；编辑保存后重新启用'),
        leading:  Icon(Icons.inventory_2_outlined, color: context.colors.brand500), trailing: const Icon(Icons.chevron_right), onTap: () => _settingsAction(sheetContext, 'history')),
      SwitchListTile(key: settingKey('划掉通知后询问整理方式'), title: const Text('划掉通知后询问整理方式'),
        subtitle: const Text('划掉通知先结束本轮，再询问保留或删除；不选择时保留记录与循环，自检自动清理时不再询问'),
        value: store.status['cleanupPrompts'] as bool? ?? true, onChanged: (v) async {
          try { await native.invokeMethod('cleanupPrompts', v); await reload(); toast('整理方式设置已保存'); } catch (e) { toast(niceError(e), error: true); }
        }),
    ]),
    section('数据迁移', ''), settingsGroup([
      settingRow(Icons.file_upload_outlined, '导出备忘录', '保存到你选择的位置', () async {
        final ok = await native.invokeMethod<bool>('exportBackup');
        if (ok == true) { toast('备份已保存，包含提醒内容，请妥善保管'); }
      }),
      settingRow(Icons.file_download_outlined, '合并导入备忘录', '保留现有数据，过期的单次任务转入历史', () async {
        final proceed = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: const Text('合并导入备忘录'),
          content: const Text('导入会新增记录，不覆盖现有提醒。过去的单次任务会归入历史任务；铃声使用新手机的系统默认。重复导入会新增重复记录。'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('选择文件'))]));
        if (proceed != true) { return; }
        await native.invokeMethod('requestNotifications');
        final count = await native.invokeMethod<int>('importBackup');
        if (count != null) { unawaited(speech.preparePending()); await reload(); toast('已合并导入 $count 条提醒'); }
      }),
    ]),
    ],
    SettingsCategory.help => [
    section('提醒自检', ''), settingsGroup([
      settingRow(Icons.view_agenda_outlined, '检查系统通知与锁屏设置', '查看应用通知总开关；各样式可在下方单独管理', () async {
        if (store.status['notifications'] != true) { await native.invokeMethod('requestNotifications'); }
        await native.invokeMethod('notificationSettings');
      }),
      SwitchListTile(key: settingKey('测试提醒完成后自动删除'), title: const Text('测试提醒完成后自动删除'),
        subtitle: const Text('仅作用于新建的15秒自检提醒；确认或划掉通知后删除，未确认时保留。普通备忘录不受影响。'),
        value: store.status['testAutoDelete'] as bool? ?? true, onChanged: (v) async {
          try { await native.invokeMethod('testAutoDelete', v); await reload(); toast('测试提醒清理设置已保存'); } catch (e) { toast(niceError(e), error: true); }
        }),
      settingRow(Icons.notifications_active_outlined, '15秒后发送测试提醒', '使用当前默认样式；语音未就绪时使用备用提醒', () async {
        final allowed = await native.invokeMethod<bool>('requestNotifications');
        if (allowed == false) { toast('请先开启通知权限后再测试'); return; }
        await native.invokeMethod('testReminder');
        toast('测试提醒已设置，请返回桌面等待15秒');
        await reload();
      }),
      ListTile(key: settingKey('系统闹钟排程'), leading:  Icon(Icons.alarm_on, color: context.colors.brand500), title: const Text('系统闹钟排程'),
        subtitle: Text(store.status['exact'] == true ? '精确定时已可用，状态栏可能显示下一闹钟' : '尚未允许精确定时，提醒不会静默降级')),
      ListTile(key: settingKey('最近实际触发'), leading:  Icon(Icons.schedule, color: context.colors.brand500), title: const Text('最近实际触发'),
        subtitle: Text(eventTime(store.status['lastReceived']))),
      ListTile(key: settingKey('最近恢复排程'), leading:  Icon(Icons.restart_alt, color: context.colors.brand500), title: const Text('最近恢复排程'),
        subtitle: Text(eventTime(store.status['lastRestored']))),
      settingRow(Icons.bug_report_outlined, '导出提醒诊断', '包含排程、启动前快照与进程退出原因；不含备忘正文', () async {
        final ok = await native.invokeMethod<bool>('exportDiagnostics');
        if (ok == true) { toast('诊断已导出，可用于排查后台提醒问题'); }
      }),
      notificationStylesList(),
      ListTile(key: settingKey('固定发布签名'), leading:  Icon(Icons.security, color: context.colors.brand500), title: const Text('固定发布签名'),
        subtitle: const Text('同一固定签名的版本可覆盖更新，数据保存在本机')),
    ]),
    section('使用提示', ''), Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: MemoCard(child:  Text(
      '• 手动划掉系统通知或点击已读后结束本轮重提醒；App 中结束并保留会停用后续提醒。点开通知、横幅自动收起不算已读。\n\n'
      '• 达到总次数后停止再次提醒，但仍保留未读状态。下一次每日／每周提醒重新计数。\n\n'
      '• 荣耀手机请检查应用启动管理，允许自启动与后台运行。系统休眠、勿扰模式、强行停止会影响提醒和亮屏。\n\n'
      '• 提醒使用系统闹钟排程；从最近任务划掉不需要重新打开 App。系统强行停止会阻止提醒，需要手动再打开。\n\n'
      '• 横幅和锁屏通知最终受系统通道设置控制。请用提醒自检测试，并检查允许横幅、锁屏通知和勿扰设置。',
      style: TextStyle(color: context.colors.muted, fontSize: 13, height: 1.7)))),
    if ((store.status['lastError'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.all(24),
      child: Text('最近的系统提示：${store.status['lastError']}', style:  TextStyle(color: context.colors.muted, fontSize: 12))),
    ],
  };
  Widget defaultSpeechOptions() {
    final config = Reminder(
      speechMode: store.defaults['speechMode'] as String? ?? 'off',
      speechVoice: store.defaults['speechVoice'] as String? ?? '228',
      speechRate: (store.defaults['speechRate'] as num?)?.toDouble() ?? 1.0,
      speechNoiseScale: (store.defaults['speechNoiseScale'] as num?)?.toDouble() ?? .6,
      speechNoiseScaleW: (store.defaults['speechNoiseScaleW'] as num?)?.toDouble() ?? .668,
      speechHideLocked: store.defaults['speechHideLocked'] as bool? ?? true,
      speechRepeat: store.defaults['speechRepeat'] as bool? ?? true,
      speechAnnounceRetry: store.defaults['speechAnnounceRetry'] as bool? ?? false,
      speechRandom: store.defaults['speechRandom'] as bool? ?? false,
      speechRandomLanguage: store.defaults['speechRandomLanguage'] as String? ?? 'all',
      speechRandomGender: store.defaults['speechRandomGender'] as String? ?? 'all',
      speechRandomGroup: store.defaults['speechRandomGroup'] as String? ?? '');
    return SpeechOptions(groups: store.voiceGroups, defaultSettings: true, reminder: config, defaults: store.defaults, onChanged: () async {
      store.defaults.addAll({'speechMode': config.speechMode, 'speechVoice': config.speechVoice,
        'speechNoiseScale': config.speechNoiseScale, 'speechNoiseScaleW': config.speechNoiseScaleW,
        'speechRate': config.speechRate, 'speechHideLocked': config.speechHideLocked, 'speechRepeat': config.speechRepeat, 'speechAnnounceRetry': config.speechAnnounceRetry,
        'speechRandom': config.speechRandom, 'speechRandomLanguage': config.speechRandomLanguage, 'speechRandomGender': config.speechRandomGender, 'speechRandomGroup': config.speechRandomGroup});
      await persistDefaults();
    });
  }
  Future<void> persistDefaults() async {
    try { await store.saveDefaults(); await reload(); toast('设置已保存'); }
    catch (e) { await reload(); toast(niceError(e), error: true); }
  }
  Widget notificationStylesList() {
    final styles = (store.status['notificationStyles'] as List? ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map)).toList()
      ..sort((a, b) => (b['isDefault'] == true ? 1 : 0).compareTo(a['isDefault'] == true ? 1 : 0));
    final hidden = store.status['hiddenChannelCount'] as int? ?? 0;
    return ExpansionTile(key: settingKey('通知样式') ?? const PageStorageKey('notification-styles'),
      leading:  Icon(Icons.tune_rounded, color: context.colors.brand500),
      title: Text('通知样式（${styles.length}种）'), subtitle: const Text('按展示、振动和铃声分组'),
      children: [
         Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Text('同一样式共用系统设置，修改会影响关联的所有备忘。', style: TextStyle(color: context.colors.muted, fontSize: 12))),
        ...styles.map((style) => settingRow(Icons.notifications_outlined, style['name'] as String? ?? '通知样式',
          '${style['isDefault'] == true ? '新建默认 · ' : ''}关联 ${style['count'] ?? 0} 条备忘\n'
          '${style['systemOverridden'] == true ? '系统设置与应用偏好不同' : channelImportanceLabel(style['importance'] as int? ?? 0)}'
          '${style['actualVibration'] is String ? '\n${style['actualVibration']}' : ''}'
          '${style['vibrationMismatch'] == true ? '\n振动节奏有差异，请打开本组系统设置检查' : ''}',
          () => native.invokeMethod('channelSettings', style['id']))),
        if (hidden > 0) Padding(padding: const EdgeInsets.all(16), child: Text(
          '已隐藏 $hidden 个无引用的历史通道，手机系统中的原设置仍保留。',
          style:  TextStyle(color: context.colors.muted, fontSize: 12))),
      ]);
  }
  Widget settingsGroup(List<Widget> children) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20),
    child: MemoCard(shadow: false, padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: children)));
  Widget settingsHint(String text) => MemoHint(text, padding: const EdgeInsets.fromLTRB(24, 10, 24, 0));
  Widget settingRow(IconData icon, String title, String value, Future<void> Function() action) => SettingsActionTile(
    key: settingKey(title), icon: icon, title: title, value: value, highlighted: title == _settingsTargetTitle,
    action: () async {
      try { await action(); } catch (e) { toast(niceError(e), error: true); }
    });
}

String eventTime(dynamic stamp) {
  if (stamp is! int || stamp <= 0) { return '暂无记录'; }
  final d = DateTime.fromMillisecondsSinceEpoch(stamp);
  return '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
}
String dateLabel(DateTime d) => '${d.month}月${d.day}日';

/// The compact date under a row's clock. The rail is 56dp wide, so "10月31日"
/// would either wrap or shrink; "今天 / 明天 / 11/2" always fits on one line and
/// is what people actually read at that size.
String railDay(DateTime d, [DateTime? now]) {
  final ref = now ?? DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(DateTime(ref.year, ref.month, ref.day)).inDays;
  if (diff == 0) return '今天';
  if (diff == 1) return '明天';
  if (diff == -1) return '昨天';
  return '${d.month}/${d.day}';
}
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
bool occursOn(Reminder r, DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  final anchor = DateTime(r.date.year, r.date.month, r.date.day);
  if (r.repeat == 'none') return sameDay(r.date, d);
  if (!r.enabled || day.isBefore(anchor)) return false;
  return r.repeat == 'daily' || r.days.contains(d.weekday);
}
const presentations = {'banner': '横幅和通知栏', 'drawer': '仅通知栏'};
const lockscreens = {'private': '隐藏正文', 'hidden': '不在锁屏显示'};
String channelImportanceLabel(int importance) => switch (importance) {
  0 => '系统通道已关闭',
  >= 4 => '系统通道：横幅优先级',
  3 => '系统通道：通知栏优先级',
  _ => '系统通道：静默或低重要性',
};
Future<String?> chooseNotificationOption(BuildContext context, String title, Map<String, String> options, String current) =>
  showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (c) => SafeArea(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(padding: const EdgeInsets.all(12), child: Text(title, style: context.text.title)),
      ...options.entries.map((e) => ListTile(title: Text(e.value),
        trailing: e.key == current ?  Icon(Icons.check_rounded, color: context.colors.brand500) : null,
        onTap: () => Navigator.pop(c, e.key))),
    ])));

class NotificationDisplayOptions extends StatelessWidget {
  final String presentation, lockscreen;
  final bool defaultSettings;
  final ValueChanged<String> onPresentationChanged, onLockscreenChanged;
  const NotificationDisplayOptions({super.key, required this.presentation, required this.lockscreen,
    required this.onPresentationChanged, required this.onLockscreenChanged, this.defaultSettings = false});
  @override Widget build(BuildContext context) => Column(children: [
    ListTile(leading:  Icon(Icons.view_agenda_outlined, color: context.colors.brand500),
      title: Text(defaultSettings ? '默认展示方式' : '展示方式'),
      subtitle: Text(presentations[presentation] ?? presentations['banner']!), trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final v = await chooseNotificationOption(context, '通知展示方式', presentations, presentation);
        if (v != null && context.mounted) { onPresentationChanged(v); }
      }),
    ListTile(leading:  Icon(Icons.lock_outline, color: context.colors.brand500),
      title: Text(defaultSettings ? '默认锁屏显示' : '锁屏显示'),
      subtitle: Text(lockscreens[lockscreen] ?? lockscreens['private']!), trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final v = await chooseNotificationOption(context, '锁屏显示方式', lockscreens, lockscreen);
        if (v != null && context.mounted) { onLockscreenChanged(v); }
      }),
     Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Text('实际显示受系统设置控制。隐藏正文时，请同时在系统通知设置中关闭“显示敏感内容”；解锁后由系统显示正文。', style: TextStyle(color: context.colors.muted, fontSize: 12))),
  ]);
}
Future<int?> numberDialog(BuildContext context, String title, int current, int min, int max) async {
  final controller = TextEditingController(text: '$current');
  String? error;
  final value = await showDialog<int>(context: context, builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
    title: Text(title), content: TextField(controller: controller, keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(helperText: '$min–$max', errorText: error)),
    actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('取消')),
      TextButton(onPressed: () {
        final n = int.tryParse(controller.text);
        if (n == null || n < min || n > max) { set(() => error = '请输入 $min–$max'); return; }
        Navigator.pop(c, n);
      }, child: const Text('确定'))])));
  // Let the dialog finish its reverse transition before disposing its controller.
  Future<void>.delayed(const Duration(milliseconds: 400), controller.dispose);
  return value;
}

class ReminderDetail extends StatefulWidget {
  final Reminder reminder;
  final Map<String, dynamic> defaults;
  final Future<void> Function() onAck;

  /// "完成本次" for a task that has not rung yet: skip a repeat's next
  /// occurrence, or retire a one-shot early.
  final Future<void> Function() onSkip;

  /// Move a not-yet-rung task later. Returns the instant the engine armed, so
  /// the toast reports the engine's time rather than the button's arithmetic.
  final Future<DateTime?> Function(DateTime at) onPostpone;
  final VoidCallback onEdit;
  const ReminderDetail({super.key, required this.reminder, required this.onAck,
    required this.onSkip, required this.onPostpone, required this.onEdit, this.defaults = const {}});
  @override State<ReminderDetail> createState() => _ReminderDetailState();
}
class _ReminderDetailState extends State<ReminderDetail> {
  bool busy = false;
  Future<void> _ack() async {
    if (busy) return;
    setState(() => busy = true);
    try { await widget.onAck(); } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true));
      }
    }
  }
  Future<void> _skip() async {
    if (busy) return;
    setState(() => busy = true);
    try { await widget.onSkip(); } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true));
      }
    }
  }
  Future<void> _postpone(DateTime at) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final landed = await widget.onPostpone(at);
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(landed == null
        ? '这条提醒已经不需要延后'
        : '已延后到 ${memoTimeLabel(landed)}'));
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true));
      }
    }
  }
  Future<void> _changeTime() async {
    final picked = await showMemoTimeSheet(context, initial: widget.reminder.displayDate);
    if (picked != null) await _postpone(picked);
  }
  @override Widget build(BuildContext context) {
    final r = widget.reminder;
    final ended = r.archived || r.completed;
    final needsAck = !ended && r.unread;
    final canSkip = !ended && !needsAck && r.enabled;
    final canPostpone = canSkip && r.displayDate.isAfter(DateTime.now());
    final scheduledAt = ended ? historyCalendarDate(r) : r.displayDate;
    final time = '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')}';
    final speaker = reminderArtSpeaker(r, widget.defaults);
    final speakerIndex = int.tryParse(speaker ?? '');
    final voiceName = speakerIndex == null ? null : speechVoiceNames[speakerIndex];
    return FractionallySizedBox(heightFactor: .94, child: SafeArea(top: false,
      child: CharacterDetailBackdrop(speaker: speaker, builder: (context, art) => Column(children: [
        SizedBox(height: 28, child: Center(child: Container(width: 36, height: 4,
          decoration: BoxDecoration(color: context.colors.lineStrong, borderRadius: BorderRadius.circular(MemoRadius.pill))))),
        Expanded(child: SingleChildScrollView(
          key: const ValueKey('reminder-detail-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ConstrainedBox(constraints: BoxConstraints(minHeight: art == null ? 0 : 228),
              child: Align(alignment: Alignment.topLeft, child: FractionallySizedBox(
                widthFactor: art == null ? 1 : .58,
                child: Padding(padding: const EdgeInsets.fromLTRB(4, 8, 0, 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(time, style: context.text.detailTime),
                    const SizedBox(height: 6),
                    Text('${dateLabel(scheduledAt)} · ${r.repeatLabel}',
                      style: context.text.body.copyWith(color: context.colors.muted)),
                    const SizedBox(height: MemoSpace.lg),
                    ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .28),
                      child: SingleChildScrollView(key: const ValueKey('reminder-text-scroll'), primary: false,
                        child: Text(r.text, key: const ValueKey('detail-reminder-text'), style: context.text.detailTitle))),
                    if (voiceName != null) ...[
                      const SizedBox(height: 12),
                      Row(children: [Icon(Icons.graphic_eq_rounded, size: 16, color: context.colors.brand700),
                        const SizedBox(width: 6), Expanded(child: Text('播报音色 · $voiceName',
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: context.text.caption.copyWith(color: context.colors.brand700)))]),
                    ],
                  ])),
              ))),
            MemoCard(shadow: false, padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: needsAck ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('已提醒 ${r.attempts}/${r.totalCount} 次', style: context.text.caption),
                const SizedBox(height: MemoSpace.sm),
                MemoSlideToConfirm(label: '向右滑动，确认已读', icon: Icons.done_all_rounded,
                  enabled: !busy, onConfirm: _ack),
              ]) : Row(children: [
                Icon(Icons.notifications_none_rounded, size: 18, color: context.colors.brand700),
                const SizedBox(width: 8),
                Expanded(child: Text(ended ? '已结束 · 可编辑后重新开启'
                  : !r.enabled ? '已暂停 · 可编辑后重新启用' : '到时会通过系统通知提醒你',
                  style: context.text.label)),
                if (canSkip) TextButton(
                  onPressed: busy ? null : _skip, child: const Text('完成本次')),
              ])),
            if (canPostpone) ...[
              const SizedBox(height: 12),
              MemoCard(shadow: false, padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Column(children: [
                  Row(children: [Icon(Icons.schedule_rounded, size: 18, color: context.colors.brand700),
                    const SizedBox(width: 8), Expanded(child: Text('延后提醒', style: context.text.label)),
                    TextButton(onPressed: busy ? null : _changeTime,
                      child: const Text('改到指定时间'))]),
                  MemoQuickTimeChips(base: r.displayDate, compact: true, enabled: !busy, onPicked: _postpone),
                ])),
            ],
            const SizedBox(height: 12),
            ReminderAudioPanel(key: ValueKey('audio-${r.id}'), reminder: r),
          ]))),
        // This stays outside the scroller: artwork and a long reminder cannot
        // push the exit below the screen or intercept its hit target.
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton.icon(key: const ValueKey('detail-edit-button'), onPressed: busy ? null : widget.onEdit,
            style: FilledButton.styleFrom(backgroundColor: context.colors.brand200,
              foregroundColor: context.colors.brand800, minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MemoRadius.lg))),
            icon: const Icon(Icons.edit_outlined, size: 20), label: const Text('编辑提醒'))),
      ]))));
  }
}

class ReminderEditor extends StatefulWidget {
  final Reminder reminder;
  final MemoStore store;
  final ParsedVoice? voice;
  final bool draftOnly;
  const ReminderEditor({super.key, required this.reminder, required this.store, this.voice, this.draftOnly = false});
  @override State<ReminderEditor> createState() => _ReminderEditorState();
}
class _ReminderEditorState extends State<ReminderEditor> {
  late final TextEditingController text;
  bool saving = false, manualTime = false, _showArtTune = false;
  double _artVeil = 0.78, _cardOpacity = 0.88;
  DateTime? countdownReference;
  Reminder get r => widget.reminder;
  @override void initState() { super.initState(); text = TextEditingController(text: r.text); countdownReference = widget.voice?.reference; }
  @override void dispose() { text.dispose(); super.dispose(); }
  Future<void> save() async {
    if (saving) return;
    r.text = text.text.trim();
    r.enabled = true;
    r.completed = false;
    String? error;
    if (r.text.isEmpty) { error = '请输入提醒内容'; }
    else if (!r.dateConfirmed) { error = '识别的日期无效，请点选日期确认'; }
    else if (!r.timeConfirmed) { error = '请点选时间确认，系统不会替你设置默认时间'; }
    else if (r.repeat == 'weekly' && r.days.isEmpty) { error = '请选择重复星期'; }
    else if (r.repeat == 'none' && !r.date.isAfter(DateTime.now())) { error = '请选择未来的日期和时间'; }
    if (error != null) { ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(error, error: true)); return; }
    if (widget.draftOnly) { Navigator.pop(context, r); return; }
    setState(() => saving = true);
    try {
      await native.invokeMethod('requestNotifications');
      if (r.repeat == 'none' && !r.date.isAfter(DateTime.now())) { throw StateError('确认期间时间已到，请重新选择时间或明确重新计时'); }
      await widget.store.save(r);
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) { setState(() => saving = false); ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true)); }
    }
  }
  Future<void> pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context,
      initialDate: r.date.isBefore(now) ? now : r.date,
      firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 10, 12, 31));
    if (d != null && mounted) setState(() { r.date = DateTime(d.year, d.month, d.day, r.date.hour, r.date.minute, r.date.second, r.date.millisecond); r.dateConfirmed = true; manualTime = true; });
  }
  Future<void> pickTime() async {
    final picked = await showMemoTimeSheet(context, initial: r.date);
    if (picked != null && mounted) {
      setState(() {
        r.date = picked;
        r.dateConfirmed = true; r.timeConfirmed = true; manualTime = true;
      });
    }
  }
  Widget _editorCharacterBackdrop(CharacterArt art) => Positioned.fill(
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: LayoutBuilder(builder: (context, box) {
            final size = box.biggest;
            final canvasColor = context.colors.canvas;
            final veil = _artVeil.clamp(0.50, 0.96);
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fromRect(
                rect: art.placement(size),
                child: Image(
                  image: CharacterImageCache.instance.provider(art),
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.contain,
                  alignment: Alignment.topRight,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.28, 0.62, 1.0],
                      colors: [
                        canvasColor.withValues(alpha: (veil - 0.36).clamp(0.28, 0.90)),
                        canvasColor.withValues(alpha: (veil - 0.10).clamp(0.55, 0.96)),
                        canvasColor.withValues(alpha: veil),
                        canvasColor,
                      ],
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    ),
  );

  @override Widget build(BuildContext context) {
    final speaker = reminderArtSpeaker(r, widget.store.defaults);
    return FutureBuilder<CharacterArtCatalog>(
      future: speaker == null ? null : CharacterArtCatalog.load(),
      initialData: CharacterArtCatalog.cached,
      builder: (context, snapshot) {
        final art = speaker == null ? null : snapshot.data?.entries[speaker];
        final cardColor = art == null ? null : context.colors.surface.withValues(alpha: _cardOpacity);
        return Scaffold(
          appBar: AppBar(
            title: Text(r.id == 0 ? '新建提醒' : '编辑提醒'),
            actions: [
              if (art != null)
                IconButton(
                  tooltip: '调节背景浓度',
                  onPressed: () => setState(() => _showArtTune = !_showArtTune),
                  icon: Icon(_showArtTune ? Icons.tune_rounded : Icons.opacity_rounded, size: 20),
                ),
              TextButton(onPressed: saving ? null : save, child: const Text('保存')),
            ],
          ),
          body: Stack(children: [
            if (art != null) _editorCharacterBackdrop(art),
            ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
              if (art != null && _showArtTune) ...[
                MemoCard(
                  color: context.colors.surface.withValues(alpha: _cardOpacity),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.opacity_rounded, size: 16, color: context.colors.brand500),
                      const SizedBox(width: 8),
                      Expanded(child: Text('背景遮罩浓度', style: context.text.label)),
                      Text('${(_artVeil * 100).round()}%', style: context.text.caption.copyWith(fontFeatures: MemoText.tabular)),
                    ]),
                    Slider(
                      min: 0.50,
                      max: 0.96,
                      value: _artVeil,
                      onChanged: (v) => setState(() => _artVeil = v),
                    ),
                    Row(children: [
                      Icon(Icons.layers_outlined, size: 16, color: context.colors.brand500),
                      const SizedBox(width: 8),
                      Expanded(child: Text('卡片不透明度（透出人物）', style: context.text.label)),
                      Text('${(_cardOpacity * 100).round()}%', style: context.text.caption.copyWith(fontFeatures: MemoText.tabular)),
                    ]),
                    Slider(
                      min: 0.68,
                      max: 1.0,
                      value: _cardOpacity,
                      onChanged: (v) => setState(() => _cardOpacity = v),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
              ],
      if (widget.voice != null) ...[
        MemoCard(color: cardColor, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(!r.dateConfirmed ? '日期无效，请手动选择日期' : !r.timeConfirmed ? '请手动选择有效时间' : r.repeat == 'none' && !r.date.isAfter(DateTime.now()) ? '目标时间已过期，请修改或明确重新计时' : '请确认识别出的时间和内容', style:  TextStyle(color: context.colors.danger)),
          if (widget.voice!.settings.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.voice!.settings.join(' · '))),
          if (widget.voice!.relativeDelay != null) ...[
            Text(manualTime ? '已手动修改，按下方日期和时间提醒' : '以 ${countdownReference!.hour}:${countdownReference!.minute.toString().padLeft(2, '0')}:${countdownReference!.second.toString().padLeft(2, '0')} 为基准计时，目标为 ${r.date.year}年${r.date.month}月${r.date.day}日 ${r.preciseTime}'),
            TextButton(onPressed: () => setState(() { countdownReference = DateTime.fromMillisecondsSinceEpoch(DateTime.now().millisecondsSinceEpoch); r.date = countdownReference!.add(widget.voice!.relativeDelay!); r.dateConfirmed = true; r.timeConfirmed = true; manualTime = false; }), child: const Text('从现在起重新计时')),
          ],
        ])), const SizedBox(height: 14),
      ],
      MemoCard(color: cardColor, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('提醒内容', style: TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 12),
        TextField(controller: text, minLines: 2, maxLines: 5, maxLength: 2000,
          decoration: const InputDecoration(hintText: '写下一件重要的事…')),
      ])), const SizedBox(height: 14),
      MemoCard(color: cardColor, padding: const EdgeInsets.symmetric(vertical: 5), child: Column(children: [
        ListTile(leading:  Icon(Icons.calendar_today_outlined, color: context.colors.brand500), title: const Text('日期'),
          trailing: Text(r.dateConfirmed ? '${r.date.year}年${r.date.month}月${r.date.day}日' : '请选择有效日期'), onTap: pickDate),
        ListTile(leading:  Icon(Icons.schedule_rounded, color: context.colors.brand500), title: const Text('时间'), trailing: Text(r.timeConfirmed ? r.preciseTime : '请选择时间'), onTap: pickTime),
        // The dial was the complaint: a needle to drag, five-minute jumps, and
        // a gesture that kept losing to the sheet around it. These steps answer
        // the common case (+15, +30, +1h, tomorrow) without opening anything.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: MemoQuickTimeChips(base: r.date, enabled: !saving, onPicked: (at) => setState(() {
            r.date = at; r.dateConfirmed = true; r.timeConfirmed = true; manualTime = true;
          })),
        ),
      ])), const SizedBox(height: 14),
      MemoCard(color: cardColor, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('重复', style: context.text.subtitle), const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: SegmentedButton<String>(showSelectedIcon: false,
          segments: const [ButtonSegment(value: 'none', label: Text('仅一次')), ButtonSegment(value: 'daily', label: Text('每天')), ButtonSegment(value: 'weekly', label: Text('每周'))],
          selected: {r.repeat}, onSelectionChanged: (v) => setState(() { r.repeat = v.first; if (r.repeat == 'weekly' && r.days.isEmpty) r.days = [r.date.weekday]; }))),
        if (r.repeat == 'weekly') ...[const SizedBox(height: 16), Wrap(spacing: 8, runSpacing: 8, children: List.generate(7, (i) => FilterChip(
          label: Text(weekdays[i]), selected: r.days.contains(i + 1), onSelected: (v) => setState(() { if (v) { r.days.add(i + 1); } else { r.days.remove(i + 1); } }))))],
      ])), const SizedBox(height: 14),
      MemoCard(color: cardColor, padding: const EdgeInsets.symmetric(vertical: 5), child: Column(children: [
        ListTile(title: Text('提醒方式', style: context.text.subtitle)),
        NotificationDisplayOptions(presentation: r.presentation, lockscreen: r.lockscreen,
          onPresentationChanged: (v) => setState(() => r.presentation = v),
          onLockscreenChanged: (v) => setState(() => r.lockscreen = v)),
        ListTile(leading:  Icon(Icons.tune_rounded, color: context.colors.brand500), title: const Text('这条提醒的系统通知设置'),
          subtitle: const Text('请选择允许横幅／悬浮通知；相同样式共用系统设置。亮屏卡片增强可在设置开启'), trailing: const Icon(Icons.open_in_new_rounded),
          onTap: () async {
            try { await widget.store.openNotificationSettings(r); }
            catch (e) { if (context.mounted) { ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true)); } }
          }),
        SwitchListTile(title: const Text('尝试亮屏'), subtitle: const Text('保持锁屏，遵循手机系统限制'), value: r.wakeScreen, onChanged: (v) => setState(() => r.wakeScreen = v)),
        ListTile(leading:  Icon(Icons.vibration, color: context.colors.brand500), title: const Text('振动'), subtitle: Text(vibrationLabel(r.vibration)),
          trailing: const Icon(Icons.chevron_right), onTap: () async {
            final v = await chooseVibration(context, r.vibration); if (v != null && mounted) setState(() => r.vibration = v);
          }),
        SwitchListTile(title: const Text('铃声'), value: r.sound, onChanged: (v) => setState(() => r.sound = v)),
        if (r.sound) ListTile(leading:  Icon(Icons.music_note_outlined, color: context.colors.brand500), title: const Text('从系统选择铃声'),
          subtitle: Text(r.ringtone.isEmpty ? '系统默认' : '已选择系统铃声'), trailing: const Icon(Icons.chevron_right), onTap: () async {
            try { final v = await native.invokeMethod<String>('pickRingtone', r.ringtone); if (v != null && mounted) setState(() => r.ringtone = v); }
            catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(memoSnackBar(niceError(e), error: true)); }
          }),
      ])), const SizedBox(height: 14),
      MemoCard(color: cardColor, padding: const EdgeInsets.symmetric(vertical: 5), child: Column(children: [
        ListTile(title: Text('语音播报', style: context.text.subtitle)),
        SpeechOptions(groups: widget.store.voiceGroups, reminder: r, defaults: widget.store.defaults, onChanged: () async { if (mounted) setState(() {}); }),
      ])), const SizedBox(height: 14),
      MemoCard(color: cardColor, padding: const EdgeInsets.symmetric(vertical: 5), child: Column(children: [
        ListTile(title: Text('未读再次提醒', style: context.text.subtitle), subtitle: Text('手动划掉通知或滑动确认后停止')),
        ListTile(leading:  Icon(Icons.timer_outlined, color: context.colors.brand500), title: const Text('时间间隔'), trailing: Text('${r.intervalMinutes} 分钟'), onTap: () async {
          final n = await numberDialog(context, '再次提醒间隔（分钟）', r.intervalMinutes, 1, 1440);
          if (n != null && mounted) setState(() => r.intervalMinutes = n);
        }),
        ListTile(leading:  Icon(Icons.repeat_rounded, color: context.colors.brand500), title: const Text('总次数（含首次）'), trailing: Text('${r.totalCount} 次'), onTap: () async {
          final n = await numberDialog(context, '提醒总次数（包含第一次）', r.totalCount, 1, 20);
          if (n != null && mounted) setState(() => r.totalCount = n);
        }),
      ])), const SizedBox(height: 24),
      FilledButton(onPressed: saving ? null : save, child: Text(saving ? '正在保存…' : '保存提醒')),
      const SizedBox(height: 14),  Text('到达次数上限后仍保留未读状态。编辑会重新安排这条提醒。', textAlign: TextAlign.center, style: context.text.caption),
            ]),
          ]),
        );
      },
    );
  }
}


bool calendarOccursOn(Reminder r, DateTime date) => r.completed || r.archived ? sameDay(historyCalendarDate(r), date) : occursOn(r, date);

DateTime historyCalendarDate(Reminder r) => r.historyScheduledAt > 0 ? DateTime.fromMillisecondsSinceEpoch(r.historyScheduledAt) : r.activeOccurrence > 0 ? DateTime.fromMillisecondsSinceEpoch(r.activeOccurrence) : r.date;

/// Pinned day header. It is opaque on purpose: a translucent header would let
/// cards scroll through it, and `context.colors.canvas` matches the page behind.
///
/// It used to be a full-width band of `ink` text at w700, which in dark mode
/// made the pinned strip the brightest thing on screen — a white caption on a
/// black bar, cutting through the hero card as it scrolled. It is now a rule,
/// not a heading: muted caption weight, a 12px brand dash, and a hairline that
/// runs to the right edge so the group reads as a section.
class _GroupHeader extends SliverPersistentHeaderDelegate {
  final String label;
  final int count;
  /// The delegate caches its built child, so a theme change has to be part of
  /// the rebuild key. Without these two, switching to light mode left the
  /// header painted with the dark canvas and dark inkSoft — a black band with
  /// pale text sitting in the middle of a white page.
  final Brightness brightness;
  final MemoAccent accent;
  const _GroupHeader(this.label, this.count, this.brightness, this.accent);

  static const _height = 46.0;

  @override double get minExtent => _height;
  @override double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
    height: _height,
    decoration: BoxDecoration(color: context.colors.canvas,
      // The rule only appears once the header is pinned. At the top of its own
      // group the page edge already separates it; the moment rows start
      // sliding underneath, the bottom edge has to hold the line instead.
      border: Border(bottom: BorderSide(
        color: overlapsContent ? context.colors.lineStrong : Colors.transparent, width: 1))),
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
    alignment: Alignment.bottomLeft,
    child: Row(children: [
      // Solid, not 75%: at 2px the transparency read as a smudge rather than a
      // marker, and this dash plus the label are now the only structure the
      // row list has left.
      Container(width: 14, height: 2, decoration: BoxDecoration(
        color: context.colors.brand500, borderRadius: BorderRadius.circular(1))),
      const SizedBox(width: 8),
      Text(label, style: context.text.groupLabel),
      const SizedBox(width: 8),
      Text('$count', style: context.text.groupLabel.copyWith(
        fontFeatures: MemoText.tabular, color: context.colors.muted)),
      const SizedBox(width: 12),
      Expanded(child: Container(height: 1, color: context.colors.lineStrong)),
    ]));

  @override bool shouldRebuild(_GroupHeader old) => old.label != label || old.count != count ||
    old.brightness != brightness || old.accent != accent;
}
