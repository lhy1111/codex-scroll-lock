import Foundation
import CoreGraphics

// Allow only the two local Codex transcript layouts seen in this desktop
// build. Chat shares the outer scroller, so that class alone is insufficient.
func isCodexTranscript(_ names: [String]) -> Bool {
    let classes = Set(names)
    guard classes.isSuperset(of: ["relative", "electron:transcript-description-color"]),
          !classes.contains("gap-1.5"), !classes.contains("min-h-full") else { return false }
    return classes.isSuperset(of: ["flex", "flex-col", "gap-3"]) ||
           classes.isSuperset(of: ["min-h-0", "flex-1"])
}

// All measurements are screen points from one accessibility snapshot.
struct Layout {
    let viewport: CGRect
    let transcript: CGRect
    let composer: CGRect

    let firstEntryClipped: Bool

    var offset: CGFloat { viewport.minY - transcript.minY }
    var remaining: CGFloat { transcript.maxY - composer.minY }
    var readingHeight: CGFloat { composer.minY - viewport.minY }
    // The desktop transcript begins 20 pt below the window's top. This leaves
    // the question 54 pt from the window edge, clear of the title bar.
    var targetY: CGFloat { viewport.minY + 34 }
    var canMoveUp: Bool { firstEntryClipped || offset >= 2 }
    var usable: Bool {
        viewport.width >= 180 && readingHeight > 120 &&
        transcript.width > 120 && viewport.intersects(transcript) &&
        abs(viewport.maxY - composer.maxY) <= 3 && remaining >= -3
    }
    var decision: Decision {
        guard usable else { return .wait }
        // Do nothing if the reader has already moved away from the end.
        if remaining > 3 { return .leaveAlone }
        return canMoveUp ? .pause : .wait
    }

    // Aim at the transcript's inner margin, outside embedded code blocks.
    var points: [CGPoint] {
        let y = (viewport.minY + composer.minY) / 2
        return [CGPoint(x: transcript.minX + 6, y: y),
                CGPoint(x: transcript.maxX - 6, y: y),
                CGPoint(x: transcript.minX + 6, y: y + 35)]
    }
}
enum Decision { case wait, pause, leaveAlone }

enum Placement: Equatable {
    case watch
    case scroll(Int32)
    case finish
}

// Detach before waiting for growth. Moving toward the answer is optional:
// each step must leave a gap from the live edge and stay within the distance
// from this question to the header. Never try to drive the native scrollbar
// to the bottom, even if the position measurement stops updating.
struct QuestionPlacement {
    private var locks = 0
    private var corrections = 0
    private var budget: CGFloat?
    private var height: CGFloat = 0
    private var previousAdvanceY: CGFloat?
    private var aligned = false
    private(set) var parked = false

    mutating func next(layout: Layout, question: CGRect?, userIntervened: Bool,
                       generating: Bool) -> Placement {
        guard !userIntervened, layout.usable else { return .finish }
        let atEnd = layout.remaining <= 3
        let wait: Placement = generating ? .watch : .finish
        let box = question.flatMap { r -> CGRect? in
            guard r.width > 2, r.height > 1.5, r.minY < layout.composer.minY,
                  r.maxX > layout.viewport.minX, r.minX < layout.viewport.maxX else { return nil }
            return r
        }
        if let q = box, q.minY > layout.viewport.minY + 1 { height = q.height }
        let gap = box.map { q -> CGFloat in
            let top = q.minY <= layout.viewport.minY + 1 ? min(q.minY, q.maxY - height) : q.minY
            return top - layout.targetY
        }
        // This step also works when no question element has been mounted yet.
        if atEnd {
            guard layout.canMoveUp else { return wait }
            guard locks < 4 else { return .finish }
            locks += 1
            previousAdvanceY = nil
            let up = min(layout.readingHeight, max(6, -(gap ?? 0)))
            return .scroll(Int32(up.rounded()))
        }
        parked = true
        guard let gap, let q = box else { return .finish }
        if abs(gap) <= 8 { aligned = true; return .finish }
        if gap < -8 {
            guard layout.canMoveUp, corrections < 2 else { return .finish }
            corrections += 1
            return .scroll(Int32(min(-gap,layout.readingHeight).rounded()))
        }
        if aligned { return .finish }
        if let oldY = previousAdvanceY, oldY - q.minY < 2 { return .finish }
        if budget == nil { budget = min(gap, layout.readingHeight) }
        let space = floor(layout.remaining - 36)
        let distance = floor(min(gap, budget ?? 0))
        guard distance > 0 else { return .finish }
        let amount = min(distance, space)
        guard amount >= min(48, distance) else { return wait }
        previousAdvanceY = q.minY
        budget = distance - amount
        return .scroll(-Int32(amount))
    }
}
