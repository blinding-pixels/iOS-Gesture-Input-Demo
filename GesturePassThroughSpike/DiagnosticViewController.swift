import UIKit

final class DiagnosticViewController: UIViewController {
    private let cuePlayer = AudioCuePlayer()
    private var diagnosticView: DirectTouchDiagnosticView {
        guard let view = view as? DirectTouchDiagnosticView else {
            fatalError("DiagnosticViewController must own a DirectTouchDiagnosticView")
        }
        return view
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .landscape
    }

    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
        .landscapeRight
    }

    override var shouldAutorotate: Bool {
        true
    }

    override func loadView() {
        let view = DirectTouchDiagnosticView()
        view.onGestureClassified = { [weak self] cue in
            self?.cuePlayer.play(cue)
        }
        view.onUnclassifiedTouch = { [weak self] in
            self?.cuePlayer.play(.unclassifiedTouch)
        }
        self.view = view
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        cuePlayer.preload()
        diagnosticView.appendLog("Ready. Direct touch options: silentOnTouch only; requiresActivation is not set.")
    }
}
