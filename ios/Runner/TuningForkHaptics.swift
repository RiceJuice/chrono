import CoreHaptics
import Flutter

/// Haptik, die sich wie eine angeschlagene Stimmgabel anfühlt: ein harter,
/// heller Anschlag, danach ein schnelles Schwirren, das allmählich ausschwingt.
final class TuningForkHapticsChannel {
  private let channel: FlutterMethodChannel
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "chrono/tuning_fork_haptics", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(false); return }
      switch call.method {
      case "prepare":
        result(self.startedEngine() != nil)
      case "strike":
        let args = call.arguments as? [String: Any] ?? [:]
        let level = (args["level"] as? NSNumber)?.doubleValue ?? 1
        let decay = (args["decaySeconds"] as? NSNumber)?.doubleValue ?? 1.15
        result(self.strike(level: level, decaySeconds: decay))
      case "stop":
        self.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  deinit { channel.setMethodCallHandler(nil) }

  private func startedEngine() -> CHHapticEngine? {
    guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
    do {
      if engine == nil {
        let created = try CHHapticEngine()
        created.playsHapticsOnly = true
        created.isAutoShutdownEnabled = true
        created.resetHandler = { [weak self] in self?.player = nil }
        created.stoppedHandler = { [weak self] _ in self?.player = nil }
        engine = created
      }
      try engine?.start()
      return engine
    } catch {
      engine = nil
      return nil
    }
  }

  private func strike(level: Double, decaySeconds: Double) -> Bool {
    guard let engine = startedEngine() else { return false }
    do {
      let pattern = try Self.pattern(
        level: min(max(level, 0), 1),
        decaySeconds: min(max(decaySeconds, 0.5), 2)
      )
      let next = try engine.makePlayer(with: pattern)
      // Ein neuer Anschlag ersetzt das Ausschwingen des vorigen.
      try? player?.stop(atTime: CHHapticTimeImmediate)
      try next.start(atTime: CHHapticTimeImmediate)
      player = next
      return true
    } catch {
      return false
    }
  }

  private func stop() {
    try? player?.stop(atTime: CHHapticTimeImmediate)
    player = nil
  }

  /// Die Hüllkurve folgt einer echten Gabel: Das Klirren des Anschlags fällt
  /// in wenigen Hundertstelsekunden ab, die Grundschwingung klingt langsam
  /// aus. Ein leichtes Wogen lässt das Schwingen spüren.
  private static func pattern(level: Double, decaySeconds: Double) throws -> CHHapticPattern {
    let duration = min(max(decaySeconds * 1.8, 1.0), 2.6)
    let clangSeconds = 0.06
    let ringSeconds = decaySeconds * 0.6

    func envelope(_ time: Double) -> Double {
      0.45 * exp(-time / clangSeconds) + 0.55 * exp(-time / ringSeconds)
    }

    var events = [
      // Der Anschlag selbst: kurz, hart und hell.
      CHHapticEvent(
        eventType: .hapticTransient,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(max(level, 0.45))),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: 1),
        ],
        relativeTime: 0
      ),
      // Die Schwingung der Zinken.
      CHHapticEvent(
        eventType: .hapticContinuous,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(0.4 + 0.6 * level)),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55),
        ],
        relativeTime: 0.004,
        duration: duration
      ),
    ]
    // Die Zinken federn nach dem Aufprall noch zweimal spürbar nach.
    for (offset, strength) in [(0.045, 0.55), (0.1, 0.3)] {
      events.append(
        CHHapticEvent(
          eventType: .hapticTransient,
          parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(strength * max(level, 0.45))),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9),
          ],
          relativeTime: offset
        )
      )
    }

    // Stützstellen alle 1/16 s; das Wogen wechselt an jeder Stützstelle.
    let step = 1.0 / 16
    var intensity: [CHHapticParameterCurve.ControlPoint] = []
    var sharpness: [CHHapticParameterCurve.ControlPoint] = []
    var time = 0.0
    var index = 0
    while time <= duration + 0.0001 {
      let swell = min(1, time / 0.15)
      let wobble = 1 + 0.12 * swell * (index.isMultiple(of: 2) ? 1 : -1)
      let fadeOut = time >= duration - step ? 0 : 1.0
      intensity.append(.init(relativeTime: time, value: Float(min(1, envelope(time) * wobble) * fadeOut)))
      // Erst hell und schnell, dann weicher.
      sharpness.append(.init(relativeTime: time, value: Float(0.45 - 0.7 * (1 - exp(-time / 0.25)))))
      time += step
      index += 1
    }

    return try CHHapticPattern(
      events: events,
      parameterCurves: curves(.hapticIntensityControl, intensity)
        + curves(.hapticSharpnessControl, sharpness)
    )
  }

  /// Eine Kurve fasst höchstens 16 Stützstellen; längere Verläufe werden
  /// in aneinander anschließende Kurven geteilt.
  private static func curves(
    _ parameter: CHHapticDynamicParameter.ID,
    _ points: [CHHapticParameterCurve.ControlPoint]
  ) -> [CHHapticParameterCurve] {
    stride(from: 0, to: points.count, by: 15).map { start in
      // Jede Kurve beginnt mit dem letzten Punkt der vorigen, damit keine
      // Lücke entsteht.
      let chunk = Array(points[start..<min(start + 16, points.count)])
      let origin = chunk[0].relativeTime
      return CHHapticParameterCurve(
        parameterID: parameter,
        controlPoints: chunk.map { .init(relativeTime: $0.relativeTime - origin, value: $0.value) },
        relativeTime: origin
      )
    }
  }
}
