import AppKit

final class Audio {
  enum Cue: String, CaseIterable {
    case tap = "in"
    case done, stop, tick
  }

  private var start = 0.0
  private let bank = Dictionary(
    uniqueKeysWithValues: Cue.allCases.compactMap { cue in
      Bundle.main.url(forResource: cue.rawValue, withExtension: "wav")
        .flatMap { NSSound(contentsOf: $0, byReference: false) }.map { (cue, $0) }
    })

  private func play(_ cue: Cue) {
    guard let clip = bank[cue] else { return }
    #if QA
      print("Sound", cue.rawValue, clip.duration)
    #else
      if clip.isPlaying { clip.stop() }
      clip.currentTime = 0
      clip.play()
    #endif
  }
  func pick() {
    play(.tick)
  }
  func begin() {
    start = CACurrentMediaTime()
    play(.tap)
  }
  func end(_ ok: Bool) {
    if CACurrentMediaTime() - start > 0.4 { play(ok ? .done : .stop) }
  }
  #if QA
    func check() {
      must(bank.count == Cue.allCases.count)
      for (cue, clip) in bank {
        must((cue == .tick ? 0.06...0.12 : 0.15...0.3).contains(clip.duration))
      }
    }
  #endif
}
