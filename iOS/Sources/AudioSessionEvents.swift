import AVFoundation

/// What iOS does to the sound that the Mac never does: a call or Siri takes it (and may give it back), and
/// headphones come out. AVPlayer stops by itself; the player is told, so its button and Now Playing agree.
@MainActor
enum AudioSessionEvents {
    /// Whether an interruption paused a song that was playing, so its end may resume it.
    private static var pausedByInterruption = false

    static func watch(_ player: Player) {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { note in
            let info = note.userInfo ?? [:]
            let type = (info[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(rawValue: info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated {
                switch type {
                case .began?:
                    pausedByInterruption = player.isPlaying
                    if player.isPlaying { player.togglePlay() }
                case .ended?:
                    if pausedByInterruption, options.contains(.shouldResume), !player.isPlaying { player.togglePlay() }
                    pausedByInterruption = false
                default: break
                }
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init)
            MainActor.assumeIsolated {
                // Headphones out: music apps pause rather than play on through the speaker.
                if reason == .oldDeviceUnavailable, player.isPlaying { player.togglePlay() }
            }
        }
    }
}
