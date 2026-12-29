import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import 'basaer_audio_handler.dart';

BasaerAudioHandler? _globalAudioHandler;

Future<BasaerAudioHandler> initBasaerAudioService() async {
  if (_globalAudioHandler != null) return _globalAudioHandler!;
  try {
    _globalAudioHandler = await AudioService.init(
      builder: () => BasaerAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.basaer.audio.channel',
        androidNotificationChannelName: 'مشغّل صوتيات بصائر',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (e) {
    debugPrint('AudioService fallback to direct handler: $e');
    _globalAudioHandler = BasaerAudioHandler();
  }
  return _globalAudioHandler!;
}

class AudioPlayerState {
  final BasaerTrack? currentTrack;
  final List<BasaerTrack> queue;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double speed;
  final Duration? sleepTimerRemaining;
  final String? error;

  const AudioPlayerState({
    this.currentTrack,
    this.queue = const [],
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.sleepTimerRemaining,
    this.error,
  });

  AudioPlayerState copyWith({
    BasaerTrack? currentTrack,
    bool clearTrack = false,
    List<BasaerTrack>? queue,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    double? speed,
    Duration? sleepTimerRemaining,
    bool clearSleepTimer = false,
    String? error,
    bool clearError = false,
  }) {
    return AudioPlayerState(
      currentTrack: clearTrack ? null : (currentTrack ?? this.currentTrack),
      queue: queue ?? this.queue,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      sleepTimerRemaining:
          clearSleepTimer ? null : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AudioController extends StateNotifier<AudioPlayerState> {
  final ApiClient _api;
  BasaerAudioHandler? _handler;
  Timer? _sleepTimer;
  final List<StreamSubscription> _subs = [];

  AudioController(this._api) : super(const AudioPlayerState()) {
    _attach();
  }

  Future<void> _attach() async {
    _handler = await initBasaerAudioService();
    final player = _handler!.player;

    _subs.add(
      player.playingStream.listen((playing) {
        state = state.copyWith(isPlaying: playing);
      }),
    );
    _subs.add(
      player.processingStateStream.listen((ps) {
        state = state.copyWith(
          isBuffering:
              ps == ProcessingState.loading || ps == ProcessingState.buffering,
        );
        if (ps == ProcessingState.completed) {
          playNext();
        }
      }),
    );
    _subs.add(
      player.positionStream.listen((pos) {
        state = state.copyWith(position: pos);
      }),
    );
    _subs.add(
      player.durationStream.listen((dur) {
        if (dur != null) state = state.copyWith(duration: dur);
      }),
    );
  }

  Future<void> playTrack(BasaerTrack track, {List<BasaerTrack>? queue}) async {
    _handler ??= await initBasaerAudioService();

    // التحقق من وجود نسخة محمّلة محليًا للاستماع الأوفلاين
    BasaerTrack effectiveTrack = track;
    if (!kIsWeb && track.backendAudioId != null && !track.isLocalFile) {
      final localPath =
          await AppDatabase.instance.getDownloadedAudioPath(track.backendAudioId!);
      if (localPath != null && await File(localPath).exists()) {
        effectiveTrack = BasaerTrack(
          id: track.id,
          title: track.title,
          subtitle: '${track.subtitle} (محفوظ محليًا)',
          url: localPath,
          isLocalFile: true,
          backendAudioId: track.backendAudioId,
        );
      }
    }

    state = state.copyWith(
      currentTrack: effectiveTrack,
      queue: queue ?? state.queue,
      isBuffering: true,
      position: Duration.zero,
      duration: Duration.zero,
      clearError: true,
    );

    try {
      await _handler!.playTrack(effectiveTrack);
      await _handler!.setSpeed(state.speed);

      if (track.backendAudioId != null) {
        // تسجيل مرة الاستماع في الباك اند بصمت
        unawaited(
          _api.post('/audios/${track.backendAudioId}/played').catchError((_) {}),
        );
      }
    } catch (e) {
      state = state.copyWith(
        isBuffering: false,
        isPlaying: false,
        error: 'تعذّر تشغيل الملف الصوتي. تحقق من اتصالك بالإنترنت.',
      );
    }
  }

  Future<void> togglePlayPause() async {
    if (_handler == null) return;
    if (state.isPlaying) {
      await _handler!.pause();
    } else {
      await _handler!.play();
    }
  }

  Future<void> seek(Duration position) async {
    await _handler?.seek(position);
  }

  Future<void> skipForward15() async {
    await _handler?.fastForward();
  }

  Future<void> skipBackward15() async {
    await _handler?.rewind();
  }

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    await _handler?.setSpeed(speed);
  }

  Future<void> playNext() async {
    final current = state.currentTrack;
    if (current == null || state.queue.isEmpty) return;
    final idx = state.queue.indexWhere((t) => t.id == current.id);
    if (idx >= 0 && idx + 1 < state.queue.length) {
      await playTrack(state.queue[idx + 1]);
    }
  }

  Future<void> playPrevious() async {
    final current = state.currentTrack;
    if (current == null || state.queue.isEmpty) return;
    final idx = state.queue.indexWhere((t) => t.id == current.id);
    if (idx > 0) {
      await playTrack(state.queue[idx - 1]);
    }
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      state = state.copyWith(clearSleepTimer: true);
      return;
    }
    var remaining = duration;
    state = state.copyWith(sleepTimerRemaining: remaining);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      remaining -= const Duration(seconds: 1);
      if (remaining <= Duration.zero) {
        timer.cancel();
        state = state.copyWith(clearSleepTimer: true);
        _handler?.pause();
      } else {
        state = state.copyWith(sleepTimerRemaining: remaining);
      }
    });
  }

  Future<void> stop() async {
    _sleepTimer?.cancel();
    await _handler?.stop();
    state = const AudioPlayerState();
  }

  /// تحميل صوتية للاستماع بدون إنترنت
  Future<String> downloadAudio({
    required int audioId,
    required String title,
    required String url,
    int? duration,
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'basaer_audios'));
    if (!await folder.exists()) await folder.create(recursive: true);
    final filePath = p.join(folder.path, 'audio_$audioId.mp3');

    await Dio().download(
      url,
      filePath,
      onReceiveProgress: (received, total) {
        if (total > 0 && onProgress != null) {
          onProgress(received / total);
        }
      },
    );

    await AppDatabase.instance.saveDownloadedAudio(
      audioId: audioId,
      title: title,
      localPath: filePath,
      duration: duration,
    );

    return filePath;
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}

final audioControllerProvider =
    StateNotifierProvider<AudioController, AudioPlayerState>((ref) {
  return AudioController(ref.watch(apiClientProvider));
});
