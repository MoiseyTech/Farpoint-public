import AppKit

/// Holds the cube on screen and plays turns one after another.
@MainActor
final class CubeAnimator: ObservableObject {
    @Published private(set) var cube = Cube()
    @Published private(set) var turning: (move: Move, progress: Double)?

    /// Nothing is animated while the window is closed.
    var isVisible = false { didSet { if !isVisible { finish() } } }

    private var queue: [(move: Move, seconds: Double)] = []
    private var startedAt = 0.0
    private var timer: Timer?

    func show(_ cube: Cube) {
        queue = []
        stopTimer()
        self.cube = cube
    }

    func play(_ moves: [Move], secondsPerMove: Double) {
        queue += moves.map { ($0, secondsPerMove) }
        if !isVisible || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            finish()
        } else if timer == nil {
            startedAt = CACurrentMediaTime()
            let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.frame() }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    private func finish() {
        var cube = cube
        queue.forEach { cube.apply($0.move) }
        show(cube)
    }

    private func frame() {
        guard let current = queue.first else { return stopTimer() }
        let time = (CACurrentMediaTime() - startedAt) / current.seconds
        if time < 1 {
            turning = (current.move, time * time * (3 - 2 * time))
        } else {
            cube.apply(current.move)
            queue.removeFirst()
            turning = nil
            startedAt = CACurrentMediaTime()
            if queue.isEmpty { stopTimer() }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        turning = nil
    }
}
