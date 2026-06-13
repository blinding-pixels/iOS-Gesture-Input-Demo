import AVFoundation
import Foundation

enum Cue: String, CaseIterable {
    case flickUp
    case flickDown
    case flickLeft
    case flickRight
    case bottomRightOutwardDrag
    case twoFingerSwipeInward
    case twoFingerSwipeOutward
    case twoFingerTap
    case threeFingerTap
    case cornerHoldSecondFingerFlick
    case unclassifiedTouch

    var displayName: String {
        switch self {
        case .flickUp:
            "single-finger flick up"
        case .flickDown:
            "single-finger flick down"
        case .flickLeft:
            "single-finger flick left"
        case .flickRight:
            "single-finger flick right"
        case .bottomRightOutwardDrag:
            "bottom-right outward drag"
        case .twoFingerSwipeInward:
            "two-finger swipe inward"
        case .twoFingerSwipeOutward:
            "two-finger swipe outward"
        case .twoFingerTap:
            "two-finger tap"
        case .threeFingerTap:
            "three-finger tap"
        case .cornerHoldSecondFingerFlick:
            "corner hold plus second-finger flick"
        case .unclassifiedTouch:
            "unclassified touch"
        }
    }

    var spokenAnnouncement: String {
        switch self {
        case .flickUp:
            "single finger flick up reached the app."
        case .flickDown:
            "single finger flick down reached the app."
        case .flickLeft:
            "single finger flick left reached the app."
        case .flickRight:
            "single finger flick right reached the app."
        case .bottomRightOutwardDrag:
            "bottom right outward drag reached the app."
        case .twoFingerSwipeInward:
            "two finger swipe inward reached the app."
        case .twoFingerSwipeOutward:
            "two finger swipe outward reached the app."
        case .twoFingerTap:
            "two finger tap reached the app."
        case .threeFingerTap:
            "three finger tap reached the app."
        case .cornerHoldSecondFingerFlick:
            "corner hold second finger flick reached the app."
        case .unclassifiedTouch:
            "unclassified touch reached the app."
        }
    }
}

final class AudioCuePlayer {
    private let synthesizer = AVSpeechSynthesizer()

    func preload() {
        configureSession()
    }

    func play(_ cue: Cue) {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: cue.spokenAnnouncement)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    private func configureSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            assertionFailure("Failed to configure audio session: \(error)")
        }
    }
}
