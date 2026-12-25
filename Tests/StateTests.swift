import Foundation
import CoreGraphics
@main struct Tests {
    static func main() {
        func snapshot(_ offset: CGFloat, _ remaining: CGFloat = 0, _ gap: CGFloat = 0, clipped: Bool = false) -> Layout {
            Layout(viewport: .init(x:460, y:100, width:770, height:956),
                   transcript: .init(x:471, y:100-offset, width:748, height:842+offset+remaining),
                   composer: .init(x:460, y:942, width:770, height:114+gap), firstEntryClipped: clipped)
        }
        precondition(snapshot(0).decision == .wait)
        precondition(snapshot(1).decision == .wait)
        precondition(snapshot(3).decision == .pause)
        precondition(snapshot(683).decision == .pause)
        precondition(snapshot(680,6).decision == .leaveAlone)
        precondition(snapshot(0,95).decision == .leaveAlone)
        precondition(snapshot(100,-42).decision == .wait)
        precondition(snapshot(100,0,150).decision == .wait)
        let long = snapshot(2800)
        precondition(long.points.allSatisfy { long.viewport.contains($0) && long.transcript.contains($0) && !long.composer.contains($0) })
        precondition(snapshot(0,0,0,clipped:true).decision == .pause)
        precondition(snapshot(0,6,0,clipped:true).decision == .leaveAlone)
        precondition(isCodexTranscript(["relative","flex","flex-col","gap-3","electron:transcript-description-color"]))
        precondition(isCodexTranscript(["relative","min-h-0","flex-1","electron:transcript-description-color"]))
        precondition(!isCodexTranscript(["flex","min-h-full","flex-1","flex-col","gap-1.5","pb-5"]))
        precondition(!isCodexTranscript(["relative","flex","flex-col","gap-3"]))
        precondition(!isCodexTranscript(["thread-scroll-container","peer/transcript"]))
        precondition(!isCodexTranscript(["flex","flex-col","electron:transcript-description-color"]))
        precondition(!isCodexTranscript([]))
        print("11 项布局测试和 7 项 Codex 与 Chat 区分测试通过")
        let view = snapshot(0,0,0,clipped:true)
        func bubble(_ y: CGFloat, _ h: CGFloat = 65) -> CGRect {
            .init(x:702,y:y,width:502,height:h)
        }
        var a = QuestionPlacement()
        precondition(a.next(layout:view,question:bubble(710),userIntervened:false,generating:true) == .scroll(6))
        precondition(a.next(layout:snapshot(0,6,0,clipped:true),question:bubble(716),userIntervened:false,generating:true) == .watch)
        precondition(a.next(layout:snapshot(0,114,0,clipped:true),question:bubble(716),userIntervened:false,generating:true) == .scroll(-78))
        precondition(a.next(layout:snapshot(0,114,0,clipped:true),question:bubble(716),userIntervened:false,generating:true) == .finish)
        var b = QuestionPlacement()
        precondition(b.next(layout:view,question:nil,userIntervened:false,generating:true) == .scroll(6))
        precondition(b.next(layout:snapshot(0,6,0,clipped:true),question:nil,userIntervened:false,generating:true) == .finish)
        var c = QuestionPlacement()
        precondition(c.next(layout:view,question:bubble(130),userIntervened:true,generating:true) == .finish)
        precondition(c.next(layout:snapshot(0),question:bubble(134),userIntervened:false,generating:true) == .watch)
        precondition(c.next(layout:view,question:bubble(180),userIntervened:false,generating:true) == .scroll(6))
        precondition(c.next(layout:snapshot(0,15,0,clipped:true),question:bubble(186),userIntervened:false,generating:true) == .watch)
        precondition(c.next(layout:snapshot(0,114,0,clipped:true),question:bubble(186),userIntervened:true,generating:true) == .finish)
        var d = QuestionPlacement()
        precondition(d.next(layout:view,question:bubble(155),userIntervened:false,generating:true) == .scroll(6))
        precondition(d.next(layout:view,question:bubble(100,45),userIntervened:false,generating:true) == .scroll(54))
        precondition(d.next(layout:snapshot(0,54,0,clipped:true),question:bubble(134),userIntervened:false,generating:true) == .finish)
        precondition(d.next(layout:view,question:bubble(134),userIntervened:false,generating:true) == .scroll(6))
        print("15 项暂停、手动接管与失效保护测试通过")
        // Test the actual sequence of reported geometry, including Chromium
        // clipping and much larger paragraph deltas than the sampling period.
        var count = 0
        for start in [134,145,200,400,690,800] {
            for burst in [1,8,24,86,260,1100] {
                var logic = QuestionPlacement()
                var y = CGFloat(start), space: CGFloat = 0
                var done = false, distance = 0
                for tick in 0..<1800 {
                    let layout = snapshot(0,min(space,114),0,clipped:true)
                    let action = logic.next(layout:layout,question:bubble(y),userIntervened:false,generating:true)
                    if tick == 0 { precondition(action == .scroll(6)) }
                    if case .scroll(let pixels) = action {
                        if pixels < 0 {
                            precondition(layout.remaining + CGFloat(pixels) >= 36)
                            distance -= Int(pixels)
                        }
                        y += CGFloat(pixels)
                        space += CGFloat(pixels)
                    }
                    if case .finish = action { done = true; break }
                    space += CGFloat(burst)
                }
                precondition(done && abs(y-134) <= 8 && distance <= start+6-134)
                count += 1
            }
        }
        print("\(count) 组长回答增长模拟通过，问题到顶后停止，未重新触底")
    }
}
