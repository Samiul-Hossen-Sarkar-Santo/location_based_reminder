import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../editor/editor_screen.dart';
import '../../reminders/model/reminder.dart';
import '../domain/voice_parser.dart';

/// Listens, then opens the editor filled in with what was said.
Future<void> startVoiceReminder(BuildContext context) async {
  final cmd = await showVoiceSheet(context);
  if (cmd == null || !context.mounted) return;
  await EditorScreen.open(context, voice: cmd, kind: ReminderKind.time);
}

/// Bottom sheet that records one sentence (English or Bangla) and returns
/// it parsed. Null if cancelled.
Future<VoiceCommand?> showVoiceSheet(BuildContext context) {
  return showModalBottomSheet<VoiceCommand>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const _VoiceSheet(),
  );
}

enum _Phase { starting, listening, heard, failed }

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet();

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  final _speech = SpeechToText();
  final _parser = const VoiceParser();
  _Phase _phase = _Phase.starting;
  String _words = '';
  String _error = '';
  double _level = 0;
  late String _lang;

  @override
  void initState() {
    super.initState();
    _lang = AppScope.read(context).settings.language.code;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  String get _localeId => _lang == 'bn' ? 'bn_BD' : 'en_US';

  Future<void> _start() async {
    final s = S.of(context);
    setState(() {
      _phase = _Phase.starting;
      _words = '';
      _error = '';
    });
    bool ok;
    try {
      ok = await _speech.initialize(onError: _onError, onStatus: _onStatus);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _phase = _Phase.failed;
        _error = _error.isNotEmpty ? _error : s.voiceUnavailable;
      });
      return;
    }
    setState(() => _phase = _Phase.listening);
    await _speech.listen(
      onResult: _onResult,
      onSoundLevelChange: (l) => mounted ? setState(() => _level = l) : null,
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        partialResults: true,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        listenMode: ListenMode.dictation,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted) return;
    setState(() {
      _words = r.recognizedWords;
      if (r.finalResult) _phase = _words.trim().isEmpty ? _Phase.failed : _Phase.heard;
      if (_phase == _Phase.failed) _error = S.of(context).voiceHeardNothing;
    });
  }

  void _onStatus(String status) {
    if (!mounted) return;
    if ((status == 'done' || status == 'notListening') && _phase == _Phase.listening) {
      setState(() {
        if (_words.trim().isEmpty) {
          _phase = _Phase.failed;
          _error = S.of(context).voiceHeardNothing;
        } else {
          _phase = _Phase.heard;
        }
      });
    }
  }

  void _onError(SpeechRecognitionError e) {
    if (!mounted) return;
    final s = S.of(context);
    setState(() {
      _phase = _Phase.failed;
      _error = e.errorMsg.contains('permission') ? s.voiceNoMic : s.voiceHeardNothing;
    });
  }

  void _switchLanguage(String lang) {
    if (lang == _lang) return;
    _speech.cancel();
    setState(() => _lang = lang);
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final cmd = _words.isEmpty ? null : _parser.parse(_words, DateTime.now());
    final listening = _phase == _Phase.listening;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'en', label: Text('English')),
              ButtonSegment(value: 'bn', label: Text('বাংলা')),
            ],
            selected: {_lang},
            onSelectionChanged: (v) => _switchLanguage(v.first),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: listening ? _speech.stop : _start,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 96 + (listening ? (_level.clamp(0, 10) * 4) : 0),
              height: 96 + (listening ? (_level.clamp(0, 10) * 4) : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening ? scheme.primary : scheme.primaryContainer,
                boxShadow: listening
                    ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: 4)]
                    : null,
              ),
              child: Icon(
                listening ? Icons.mic : Icons.mic_none,
                size: 44,
                color: listening ? scheme.onPrimary : scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            switch (_phase) {
              _Phase.starting => s.tapToSpeak,
              _Phase.listening => _words.isEmpty ? s.listening : _words,
              _Phase.heard => _words,
              _Phase.failed => _error,
            },
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: _phase == _Phase.failed ? scheme.error : null,
                ),
          ),
          if (_phase == _Phase.listening && _words.isEmpty) ...[
            const SizedBox(height: 8),
            Text(s.voiceExample, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
          if (_phase == _Phase.heard && cmd != null) ...[
            const SizedBox(height: 16),
            Card(
              color: scheme.surfaceContainerHigh,
              child: ListTile(
                leading: Icon(cmd.when != null ? Icons.schedule : Icons.notes, color: scheme.primary),
                title: Text(cmd.title.isNotEmpty ? cmd.title : cmd.heard),
                subtitle: cmd.when != null ? Text(app.format.dateTime(cmd.when!)) : null,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: _start, icon: const Icon(Icons.refresh), label: Text(s.tryAgain)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(cmd),
                    icon: const Icon(Icons.check),
                    label: Text(s.useThis),
                  ),
                ),
              ],
            ),
          ],
          if (_phase == _Phase.failed) ...[
            const SizedBox(height: 16),
            FilledButton.tonalIcon(onPressed: _start, icon: const Icon(Icons.refresh), label: Text(s.tryAgain)),
          ],
        ],
      ),
    );
  }
}
