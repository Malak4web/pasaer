import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// عنصر صوتي موحّد (خطبة/درس، سورة قرآنية، أو إذاعة بث مباشر)
class BasaerTrack {
  final String id;
  final String title;
  final String subtitle;
  final String url;
  final bool isLive;
  final bool isLocalFile;
  final int? backendAudioId;

  const BasaerTrack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.url,
    this.isLive = false,
    this.isLocalFile = false,
    this.backendAudioId,
  });

  MediaItem toMediaItem() => MediaItem(
        id: id,
        title: title,
        artist: subtitle,
        album: isLive ? 'بث مباشر · بصائر' : 'منصة بصائر',
      );
}

/// محرك الصوت الموحّد بالخلفية مع دعم شاشة القفل، البلوتوث، والتحكم في السرعة
class BasaerAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player = AudioPlayer();

  BasaerAudioHandler() {
    _initSession();
    player.playbackEventStream.listen(_broadcastState);
  }

  Future<void> _initSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.rewind,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.fastForward,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  Future<void> playTrack(BasaerTrack track) async {
    mediaItem.add(track.toMediaItem());
    if (track.isLocalFile) {
      await player.setFilePath(track.url);
    } else {
      await player.setUrl(track.url);
    }
    await player.play();
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  @override
  Future<void> fastForward() =>
      player.seek(player.position + const Duration(seconds: 15));

  @override
  Future<void> rewind() {
    final next = player.position - const Duration(seconds: 15);
    return player.seek(next < Duration.zero ? Duration.zero : next);
  }

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}
