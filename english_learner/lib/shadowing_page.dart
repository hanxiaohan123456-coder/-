import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'models.dart';
import 'pronounceable_text.dart';
import 'shadow_score.dart';
import 'tts.dart';

enum ShadowStatus { ready, recording, playing, listening }

/// 与 UI 解耦的跟读状态：词序、语速、状态切换。可单元测试。
class ShadowingSession {
  final List<Word> words;
  int index = 0;
  double rate = 0.45; // flutter_tts 语速：慢速
  ShadowStatus status = ShadowStatus.ready;

  ShadowingSession(this.words);

  String get current => words.isEmpty ? '' : words[index].word;
  Word? get currentWord => words.isEmpty ? null : words[index];
  bool get hasNext => index < words.length - 1;
  bool get hasPrevious => index > 0;

  void next() {
    if (hasNext) index++;
    status = ShadowStatus.ready;
  }

  void previous() {
    if (hasPrevious) index--;
    status = ShadowStatus.ready;
  }

  void restart() {
    index = 0;
    status = ShadowStatus.ready;
  }

  void setSlow(bool slow) => rate = slow ? 0.45 : 1.0;
  bool get isSlow => rate < 1.0;
}

/// 听原音 → 跟读录音 → 回放对比 → 语音识别打分（0–100）。
class ShadowingPage extends StatefulWidget {
  final List<Word> words;
  final String title;
  const ShadowingPage({super.key, required this.words, this.title = '跟读练习'});
  @override
  State<ShadowingPage> createState() => _ShadowingPageState();
}

class _ShadowingPageState extends State<ShadowingPage> {
  late final ShadowingSession _session = ShadowingSession(widget.words);
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final SpeechToText _speech = SpeechToText();
  String? _recordPath;
  bool _hasPermission = false;
  bool _speechAvailable = false;
  bool _busy = false;
  String _recognized = '';
  int? _score;

  @override
  void initState() {
    super.initState();
    _initPermission();
    _initSpeech();
  }

  Future<void> _initPermission() async {
    bool ok = false;
    try {
      ok = await _recorder.hasPermission();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _hasPermission = ok);
  }

  /// 系统语音识别是否可用；不可用时只保留听音/录音/回放（优雅降级）。
  Future<void> _initSpeech() async {
    bool ok = false;
    try {
      ok = await _speech.initialize(
        onStatus: (s) {
          if (!mounted) return;
          if (s == 'done' || s == 'notListening' || s == 'listening') {
            setState(() {
              if (s == 'done' || s == 'notListening') {
                if (_session.status == ShadowStatus.listening) {
                  _session.status = ShadowStatus.ready;
                }
              }
            });
          }
        },
        onError: (_) {
          if (!mounted) return;
          if (_session.status == ShadowStatus.listening) {
            setState(() => _session.status = ShadowStatus.ready);
          }
        },
      );
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _speechAvailable = ok);
  }

  @override
  void dispose() {
    Speaker.stop();
    _player.dispose();
    _recorder.dispose();
    _speech.cancel();
    super.dispose();
  }

  void _toast(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _listen() async {
    if (_session.current.isEmpty) return;
    setState(() {
      _session.status = ShadowStatus.playing;
      _busy = true;
    });
    try {
      await Speaker.speak(_session.current, rate: _session.rate);
    } catch (_) {
      _toast('系统语音不可用，请检查设备 TTS 设置');
    }
    if (!mounted) return;
    setState(() {
      _session.status = ShadowStatus.ready;
      _busy = false;
    });
  }

  Future<void> _toggleRecord() async {
    if (!_hasPermission) {
      _toast('没有麦克风权限，请在系统设置里允许录音');
      return;
    }
    if (_session.status == ShadowStatus.recording) {
      try {
        final path = await _recorder.stop();
        await _player.stop();
        if (!mounted) return;
        setState(() {
          _session.status = ShadowStatus.ready;
          if (path != null) _recordPath = path;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() => _session.status = ShadowStatus.ready);
        _toast('录音失败：$e');
      }
      return;
    }
    await _player.stop();
    await Speaker.stop();
    final path = p.join(Directory.systemTemp.path,
        'shadow_${DateTime.now().millisecondsSinceEpoch}.m4a');
    try {
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (!mounted) return;
      setState(() {
        _recordPath = path;
        _score = null;
        _recognized = '';
        _session.status = ShadowStatus.recording;
      });
    } catch (e) {
      _toast('无法开始录音：$e');
    }
  }

  Future<void> _playMine() async {
    if (_recordPath == null || !File(_recordPath!).existsSync()) {
      _toast('还没有录音，先点「开始录音」');
      return;
    }
    try {
      await _player.play(DeviceFileSource(_recordPath!));
      if (!mounted) return;
      setState(() => _session.status = ShadowStatus.playing);
      _player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _session.status = ShadowStatus.ready);
      });
    } catch (e) {
      _toast('播放录音失败：$e');
    }
  }

  /// 用系统语音识别听一次，再与当前单词比对打分。
  Future<void> _scoreMyReading() async {
    final target = _session.current;
    if (target.isEmpty) return;
    if (!_speechAvailable) {
      _toast('本机没有可用的语音识别服务，可先「听我的」回放对比自评');
      return;
    }
    if (!_hasPermission) {
      _toast('没有麦克风权限，无法识别跟读');
      return;
    }
    await _player.stop();
    await Speaker.stop();
    if (!mounted) return;
    setState(() {
      _session.status = ShadowStatus.listening;
      _recognized = '';
      _score = null;
    });
    try {
      await _speech.listen(
        onResult: (result) {
          final words = result.recognizedWords;
          if (!mounted) return;
          setState(() {
            _recognized = words;
            if (result.finalResult && words.trim().isNotEmpty) {
              _score = ShadowScore.score(target, words);
              _session.status = ShadowStatus.ready;
            }
          });
          if (result.finalResult) _speech.stop();
        },
        listenFor: const Duration(seconds: 6),
        pauseFor: const Duration(seconds: 3),
        localeId: 'en_US',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _session.status = ShadowStatus.ready);
      _toast('语音识别不可用：$e');
    }
  }

  Widget _statusChip() {
    final label = switch (_session.status) {
      ShadowStatus.ready => '准备',
      ShadowStatus.recording => '录音中…',
      ShadowStatus.playing => '播放中…',
      ShadowStatus.listening => '识别中…',
    };
    final color = switch (_session.status) {
      ShadowStatus.ready => Colors.grey,
      ShadowStatus.recording => Colors.red,
      ShadowStatus.playing => Colors.green,
      ShadowStatus.listening => Colors.blue,
    };
    return Chip(
      avatar: CircleAvatar(backgroundColor: color, radius: 5),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _scoreCard() {
    final score = _score;
    if (score == null) {
      if (_session.status == ShadowStatus.listening) {
        return const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('请跟读当前单词…', style: TextStyle(color: Colors.blue)),
        );
      }
      if (_recognized.isNotEmpty) {
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: PronounceableText(
            '识别到：$_recognized',
            textAlign: TextAlign.center,
          ),
        );
      }
      return const SizedBox.shrink();
    }
    final band = ShadowScore.band(score);
    final color = switch (band) {
      ScoreBand.excellent => Colors.green,
      ScoreBand.good => Colors.blue,
      ScoreBand.pass => Colors.orange,
      ScoreBand.fail => Colors.red,
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: [
        Text('$score 分',
            style: TextStyle(
                fontSize: 32, fontWeight: FontWeight.bold, color: color)),
        Text('${ShadowScore.bandLabel(band)}（60 分及格）',
            style: TextStyle(color: color)),
        if (_recognized.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PronounceableText('识别到：$_recognized',
                style: TextStyle(
                    fontSize: 12, color: Theme.of(context).hintColor)),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PronounceableText(
            widget.title,
            style: const TextStyle(fontSize: 16),
          ),
          actions: [_statusChip()],
        ),
        body: widget.words.isEmpty
            ? const Center(child: Text('没有可练习的单词'))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text('${_session.index + 1} / ${widget.words.length}',
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  PronounceableText(_session.current,
                      style: Theme.of(context).textTheme.headlineLarge,
                      textAlign: TextAlign.center),
                  if (_session.currentWord != null &&
                      _session.currentWord!.translation.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(_session.currentWord!.firstMeaning,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).hintColor)),
                  ],
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    OutlinedButton.icon(
                        onPressed: _session.hasPrevious
                            ? () {
                                setState(() => _session.previous());
                                _player.stop();
                              }
                            : null,
                        icon: const Icon(Icons.skip_previous),
                        label: const Text('上一个')),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                        onPressed: _session.hasNext
                            ? () {
                                setState(() => _session.next());
                                _player.stop();
                              }
                            : null,
                        icon: const Icon(Icons.skip_next),
                        label: const Text('下一个')),
                  ]),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('语速  '),
                    ChoiceChip(
                        label: const Text('慢速'),
                        selected: _session.isSlow,
                        onSelected: (_) =>
                            setState(() => _session.setSlow(true))),
                    const SizedBox(width: 8),
                    ChoiceChip(
                        label: const Text('正常'),
                        selected: !_session.isSlow,
                        onSelected: (_) =>
                            setState(() => _session.setSlow(false))),
                  ]),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                      onPressed: _busy ? null : _listen,
                      icon: const Icon(Icons.volume_up),
                      label: const Text('听原音')),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _toggleRecord,
                    icon: Icon(_session.status == ShadowStatus.recording
                        ? Icons.stop
                        : Icons.mic),
                    label: Text(_session.status == ShadowStatus.recording
                        ? '停止录音'
                        : '开始录音（跟读）'),
                    style: FilledButton.styleFrom(
                        backgroundColor:
                            _session.status == ShadowStatus.recording
                                ? Colors.red
                                : null),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                      onPressed: _playMine,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('听我的（回放对比）')),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                      onPressed: (_session.status == ShadowStatus.listening ||
                              _speechAvailable == false)
                          ? null
                          : _scoreMyReading,
                      icon: const Icon(Icons.grade_outlined),
                      label: Text(_speechAvailable ? '语音识别打分' : '语音识别不可用')),
                  _scoreCard(),
                  if (!_hasPermission)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('麦克风未授权，录音不可用；听原音仍可用。',
                          style: TextStyle(color: Colors.orange, fontSize: 12)),
                    ),
                  if (!_speechAvailable)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('本机没有语音识别服务：可听原音、跟读录音、回放对比，评分功能自动降级。',
                          style: TextStyle(color: Colors.orange, fontSize: 12)),
                    ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _session.restart();
                        _score = null;
                        _recognized = '';
                      });
                      _player.stop();
                    },
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('重新开始'),
                  ),
                ]),
              ),
      );
}
