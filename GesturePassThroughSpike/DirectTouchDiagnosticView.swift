import UIKit

private struct TouchTrack {
    let id: ObjectIdentifier
    let shortID: String
    let startTime: TimeInterval
    var endTime: TimeInterval?
    var points: [CGPoint]
    var ended = false
    var cancelled = false

    var start: CGPoint {
        points.first ?? .zero
    }

    var end: CGPoint {
        points.last ?? .zero
    }

    var displacement: CGVector {
        CGVector(dx: end.x - start.x, dy: end.y - start.y)
    }

    var distance: CGFloat {
        hypot(displacement.dx, displacement.dy)
    }

    var maxMovementFromStart: CGFloat {
        points.reduce(CGFloat.zero) { partial, point in
            max(partial, hypot(point.x - start.x, point.y - start.y))
        }
    }

    var duration: TimeInterval {
        (endTime ?? startTime) - startTime
    }
}

final class DirectTouchDiagnosticView: UIView {
    var onGestureClassified: ((Cue) -> Void)?
    var onUnclassifiedTouch: (() -> Void)?

    private let activeCountLabel = UILabel()
    private let lastGestureLabel = UILabel()
    private let logTextView = UITextView()

    private var tracks: [ObjectIdentifier: TouchTrack] = [:]
    private var touchIDs: [ObjectIdentifier: String] = [:]
    private var nextTouchNumber = 1
    private var recentLogLines: [String] = []
    private var completedPaths: [[CGPoint]] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureView()
        configureAccessibilityDirectTouch()
        configureOverlay()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
        configureAccessibilityDirectTouch()
        configureOverlay()
    }

    func appendLog(_ line: String) {
        recentLogLines.append(line)
        if recentLogLines.count > 80 {
            recentLogLines.removeFirst(recentLogLines.count - 80)
        }

        logTextView.text = recentLogLines.suffix(26).joined(separator: "\n")
        let bottom = NSRange(location: max(logTextView.text.count - 1, 0), length: 1)
        logTextView.scrollRangeToVisible(bottom)
        print(line)
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let safe = safeAreaInsets
        let margin: CGFloat = 16
        let top = safe.top + margin
        let left = safe.left + margin
        let right = safe.right + margin
        let bottom = safe.bottom + margin

        activeCountLabel.frame = CGRect(x: left, y: top, width: 260, height: 34)
        lastGestureLabel.frame = CGRect(
            x: bounds.midX - 260,
            y: top,
            width: 520,
            height: 42
        )
        logTextView.frame = CGRect(
            x: left,
            y: bounds.height - bottom - 220,
            width: min(620, bounds.width - left - right),
            height: 220
        )
    }

    override func draw(_ rect: CGRect) {
        super.draw(rect)

        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }

        context.setLineCap(.round)
        context.setLineJoin(.round)

        for (index, path) in completedPaths.suffix(24).enumerated() {
            drawPath(
                path,
                color: UIColor.systemTeal.withAlphaComponent(0.25 + CGFloat(index) / 96.0),
                width: 5,
                in: context
            )
        }

        let activePaths = tracks.values
            .filter { !$0.ended }
            .sorted { $0.shortID < $1.shortID }

        for (index, track) in activePaths.enumerated() {
            let palette: [UIColor] = [.systemYellow, .systemPink, .systemGreen, .systemOrange]
            let color = palette[index % palette.count]
            drawPath(track.points, color: color, width: 8, in: context)

            if let point = track.points.last {
                color.setFill()
                UIBezierPath(ovalIn: CGRect(x: point.x - 13, y: point.y - 13, width: 26, height: 26)).fill()
            }
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        for touch in touches {
            let id = ObjectIdentifier(touch)
            let shortID = touchIDs[id] ?? makeTouchID(for: id)
            let point = touch.location(in: self)
            tracks[id] = TouchTrack(id: id, shortID: shortID, startTime: touch.timestamp, points: [point])
        }

        logTouches(touches, phase: "began")
        updateActiveTouchLabel()
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesMoved(touches, with: event)
        for touch in touches {
            let id = ObjectIdentifier(touch)
            let point = touch.location(in: self)
            tracks[id]?.points.append(point)
        }

        logTouches(touches, phase: "moved")
        updateActiveTouchLabel()
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        for touch in touches {
            finish(touch, cancelled: false)
        }

        logTouches(touches, phase: "ended")
        updateActiveTouchLabel()
        finishSessionIfNeeded()
        setNeedsDisplay()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        for touch in touches {
            finish(touch, cancelled: true)
        }

        logTouches(touches, phase: "cancelled")
        updateActiveTouchLabel()
        finishSessionIfNeeded()
        setNeedsDisplay()
    }

    private func configureView() {
        backgroundColor = UIColor(red: 0.015, green: 0.018, blue: 0.022, alpha: 1)
        isMultipleTouchEnabled = true
        contentMode = .redraw
    }

    private func configureAccessibilityDirectTouch() {
        isAccessibilityElement = true
        accessibilityLabel = "Silent direct touch diagnostic region"
        accessibilityTraits = [.allowsDirectInteraction]

        var options: UIAccessibility.DirectTouchOptions = [.silentOnTouch]
        options.remove(.requiresActivation)
        accessibilityDirectTouchOptions = options
    }

    private func configureOverlay() {
        for label in [activeCountLabel, lastGestureLabel] {
            label.textColor = .white
            label.font = .monospacedSystemFont(ofSize: 18, weight: .semibold)
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.75
            label.isAccessibilityElement = false
            label.isUserInteractionEnabled = false
            addSubview(label)
        }

        lastGestureLabel.textAlignment = .center
        lastGestureLabel.text = "Last: none"

        logTextView.textColor = UIColor(white: 0.9, alpha: 1)
        logTextView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        logTextView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        logTextView.layer.cornerRadius = 6
        logTextView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        logTextView.isEditable = false
        logTextView.isSelectable = false
        logTextView.isScrollEnabled = true
        logTextView.isUserInteractionEnabled = false
        logTextView.isAccessibilityElement = false
        addSubview(logTextView)

        updateActiveTouchLabel()
    }

    private func makeTouchID(for id: ObjectIdentifier) -> String {
        let shortID = "T\(nextTouchNumber)"
        nextTouchNumber += 1
        touchIDs[id] = shortID
        return shortID
    }

    private func finish(_ touch: UITouch, cancelled: Bool) {
        let id = ObjectIdentifier(touch)
        let point = touch.location(in: self)
        tracks[id]?.points.append(point)
        tracks[id]?.endTime = touch.timestamp
        tracks[id]?.ended = true
        tracks[id]?.cancelled = cancelled
    }

    private func logTouches(_ touches: Set<UITouch>, phase: String) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            let shortID = touchIDs[id] ?? makeTouchID(for: id)
            let point = touch.location(in: self)
            let count = activeTouchCount
            appendLog(String(
                format: "%.3f %@ count=%d %@ loc=(%.0f, %.0f)",
                touch.timestamp,
                phase,
                count,
                shortID,
                point.x,
                point.y
            ))
        }
    }

    private var activeTouchCount: Int {
        tracks.values.filter { !$0.ended }.count
    }

    private func updateActiveTouchLabel() {
        activeCountLabel.text = "Active touches: \(activeTouchCount)"
    }

    private func finishSessionIfNeeded() {
        guard !tracks.isEmpty, activeTouchCount == 0 else {
            return
        }

        let sessionTracks = Array(tracks.values).sorted { $0.shortID < $1.shortID }
        for track in sessionTracks where track.points.count > 1 {
            completedPaths.append(track.points)
        }
        if completedPaths.count > 40 {
            completedPaths.removeFirst(completedPaths.count - 40)
        }

        if sessionTracks.contains(where: { $0.cancelled }) {
            lastGestureLabel.text = "Last: cancelled"
            appendLog("session cancelled")
        } else if let cue = classify(sessionTracks) {
            lastGestureLabel.text = "Last: \(cue.displayName)"
            appendLog("classified: \(cue.displayName)")
            onGestureClassified?(cue)
        } else {
            lastGestureLabel.text = "Last: unclassified touch"
            appendLog("classified: unclassified touch")
            onUnclassifiedTouch?()
        }

        tracks.removeAll()
        touchIDs.removeAll()
        nextTouchNumber = 1
        updateActiveTouchLabel()
    }

    private func classify(_ tracks: [TouchTrack]) -> Cue? {
        if let tap = classifyTap(tracks) {
            return tap
        }

        if let chord = classifyChord(tracks) {
            return chord
        }

        if let oneFinger = classifyOneFinger(tracks) {
            return oneFinger
        }

        return classifyTwoFingerSwipe(tracks)
    }

    private func classifyTap(_ tracks: [TouchTrack]) -> Cue? {
        guard tracks.count == 2 || tracks.count == 3 else {
            return nil
        }

        let maxDuration = tracks.map(\.duration).max() ?? 0
        let maxMovement = tracks.map(\.maxMovementFromStart).max() ?? 0
        let startSpread = spread(of: tracks.map(\.start))

        guard maxDuration <= 0.34, maxMovement <= 28, startSpread <= 240 else {
            return nil
        }

        return tracks.count == 2 ? .twoFingerTap : .threeFingerTap
    }

    private func classifyOneFinger(_ tracks: [TouchTrack]) -> Cue? {
        guard tracks.count == 1, let track = tracks.first else {
            return nil
        }

        if let drag = classifyBottomRightOutwardDrag(track) {
            return drag
        }

        guard track.duration <= 0.55, track.distance >= 80 else {
            return nil
        }

        let dx = track.displacement.dx
        let dy = track.displacement.dy
        if abs(dx) > abs(dy) * 1.35 {
            return dx > 0 ? .flickRight : .flickLeft
        }

        if abs(dy) > abs(dx) * 1.35 {
            return dy > 0 ? .flickDown : .flickUp
        }

        return nil
    }

    private func classifyBottomRightOutwardDrag(_ track: TouchTrack) -> Cue? {
        let cornerInset = min(bounds.width, bounds.height) * 0.18
        let startsInBottomRight = track.start.x >= bounds.width - cornerInset
            && track.start.y >= bounds.height - cornerInset
        guard startsInBottomRight, track.distance >= 70 else {
            return nil
        }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let outward = CGVector(dx: track.start.x - center.x, dy: track.start.y - center.y)
        let movement = track.displacement
        let dot = outward.dx * movement.dx + outward.dy * movement.dy

        if dot > 0 || movement.dx > 42 || movement.dy > 42 {
            return .bottomRightOutwardDrag
        }

        return nil
    }

    private func classifyTwoFingerSwipe(_ tracks: [TouchTrack]) -> Cue? {
        guard tracks.count == 2 else {
            return nil
        }

        let first = tracks[0]
        let second = tracks[1]
        let maxDuration = max(first.duration, second.duration)
        let minMovement = min(first.distance, second.distance)
        guard maxDuration <= 0.9, minMovement >= 60 else {
            return nil
        }

        let startDistance = distance(first.start, second.start)
        let endDistance = distance(first.end, second.end)
        let delta = endDistance - startDistance

        if delta <= -90 {
            return .twoFingerSwipeInward
        }

        if delta >= 90 {
            return .twoFingerSwipeOutward
        }

        return nil
    }

    private func classifyChord(_ tracks: [TouchTrack]) -> Cue? {
        guard tracks.count == 2 else {
            return nil
        }

        let ordered = tracks.sorted { $0.startTime < $1.startTime }
        let first = ordered[0]
        let second = ordered[1]

        guard second.startTime - first.startTime >= 0.10,
              first.duration >= 0.22,
              first.maxMovementFromStart <= 36,
              startsInAnyCorner(first.start),
              second.duration <= 0.65,
              second.distance >= 80 else {
            return nil
        }

        let dx = abs(second.displacement.dx)
        let dy = abs(second.displacement.dy)
        guard dx > dy * 1.25 || dy > dx * 1.25 else {
            return nil
        }

        return .cornerHoldSecondFingerFlick
    }

    private func startsInAnyCorner(_ point: CGPoint) -> Bool {
        let inset = min(bounds.width, bounds.height) * 0.18
        let left = point.x <= inset
        let right = point.x >= bounds.width - inset
        let top = point.y <= inset
        let bottom = point.y >= bounds.height - inset
        return (left || right) && (top || bottom)
    }

    private func spread(of points: [CGPoint]) -> CGFloat {
        guard points.count > 1 else {
            return 0
        }

        var maxDistance: CGFloat = 0
        for first in points {
            for second in points {
                maxDistance = max(maxDistance, distance(first, second))
            }
        }
        return maxDistance
    }

    private func distance(_ first: CGPoint, _ second: CGPoint) -> CGFloat {
        hypot(first.x - second.x, first.y - second.y)
    }

    private func drawPath(_ points: [CGPoint], color: UIColor, width: CGFloat, in context: CGContext) {
        guard points.count > 1 else {
            return
        }

        context.beginPath()
        context.move(to: points[0])
        for point in points.dropFirst() {
            context.addLine(to: point)
        }
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.strokePath()
    }
}
