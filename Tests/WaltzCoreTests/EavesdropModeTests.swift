import Foundation
import WaltzCore

final class EavesdropModeTests {
    let db = try! GuideDatabase.bundled()
    let upper = TextBox(text: "凑近看看", confidence: 1, rect: UnitRect(x: 0.73, y: 0.50, width: 0.24, height: 0.025))
    let lower = TextBox(text: "悄悄离开", confidence: 1, rect: UnitRect(x: 0.73, y: 0.62, width: 0.24, height: 0.025))
    var event: Observation { Observation(scene: .eavesdrop, buttons: [lower, upper]) }
    func testAllListenAndAllDeclineUseMeasuredPositions() {
        var listen = Engine(database: db)
        listen.eavesdropMode = .listen
        XCTAssertEqual(listen.next(event).point, upper.center)
        var decline = Engine(database: db)
        XCTAssertEqual(decline.next(event).point, lower.center)
        _ = decline.next(Observation(scene: .dialogue))
        decline.eavesdropMode = .decline
        XCTAssertEqual(decline.next(event).point, lower.center)
    }
    func testAlternatingCountsEventsRatherThanRetriesOrTextChanges() {
        var engine = Engine(database: db)
        engine.eavesdropMode = .alternating
        XCTAssertEqual(engine.next(event).point, upper.center)
        engine.eavesdropMode = .alternating
        XCTAssertEqual(engine.next(event).point, upper.center)
        var animated = event
        animated.text = "时钟与对白变化"
        animated.buttons[0].text = "另一种不偷听的说法"
        XCTAssertEqual(engine.next(animated).point, upper.center)
        _ = engine.next(Observation(scene: .unknown))
        XCTAssertEqual(engine.next(event).point, upper.center)
        for expected in [lower.center, upper.center, lower.center] {
            _ = engine.next(Observation(scene: .dialogue))
            XCTAssertEqual(engine.next(event).point, expected)
            XCTAssertEqual(engine.next(event).point, expected)
        }
        var fresh = Engine(database: db)
        fresh.eavesdropMode = .alternating
        XCTAssertEqual(fresh.next(event).point, upper.center)
    }
    func testMissingListenChoiceWaitsWithoutConsumingAlternation() {
        let no = TextBox(text: "不偷听", confidence: 1, rect: lower.rect)
        let partial = Observation(scene: .eavesdrop, buttons: [no])
        for mode in [EavesdropMode.listen, .alternating] {
            var engine = Engine(database: db)
            engine.eavesdropMode = mode
            XCTAssertEqual(engine.next(partial).kind, .wait)
            XCTAssertNil(engine.next(partial).point)
            XCTAssertEqual(engine.next(event).point, upper.center)
        }
        var decline = Engine(database: db)
        XCTAssertEqual(decline.next(partial).point, no.center)
    }
    func testChangingModeAppliesToNextEventAndQuizStillWaits() {
        var engine = Engine(database: db)
        XCTAssertEqual(engine.next(event).point, lower.center)
        engine.eavesdropMode = .listen
        XCTAssertEqual(engine.next(event).point, lower.center)
        _ = engine.next(Observation(scene: .dialogue))
        XCTAssertEqual(engine.next(event).point, upper.center)
        engine.eavesdropMode = .alternating
        XCTAssertEqual(engine.next(event).point, upper.center)
        _ = engine.next(Observation(scene: .dialogue))
        XCTAssertEqual(engine.next(event).point, upper.center)
        _ = engine.next(Observation(scene: .dialogue))
        XCTAssertEqual(engine.next(event).point, lower.center)
        for mode in EavesdropMode.allCases {
            var quiz = Engine(database: db)
            quiz.eavesdropMode = mode
            let start = TextBox(text: "好感度问答", confidence: 1, rect: UnitRect(x: 0.1, y: 0.5, width: 0.2, height: 0.03))
            _ = quiz.next(Observation(scene: .menu, character: "兰达尔", hearts: 3, buttons: [start]))
            XCTAssertEqual(quiz.next(event).kind, .wait)
            XCTAssertNil(quiz.next(event).point)
        }
    }
    func testAttachedEventSupportsAllThreeModes() {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures")
        let observation = try! VisionReader(database: db).read(loadImage(root.appendingPathComponent("eavesdrop-variant.png").path), preferOptions: false)
        XCTAssertEqual(observation.buttons.map(\.text), ["有点好奇", "不关我事"])
        for (mode, index) in [(EavesdropMode.listen, 0), (.decline, 1), (.alternating, 0)] {
            var engine = Engine(database: db)
            engine.eavesdropMode = mode
            XCTAssertEqual(engine.next(observation).point, observation.buttons[index].center)
        }
    }
    func testExplicitDeclineLabelKeepsUpperChoiceWithoutHeroBadge() {
        let no = TextBox(text: "不偷听", confidence: 1, rect: lower.rect)
        for wide in [false, true] {
            let o = SceneClassifier(database: db).classify(lines: [upper, no], heartScores: [], skip: false, wideLayout: wide)
            XCTAssertEqual(o.scene, .eavesdrop)
            var engine = Engine(database: db)
            engine.eavesdropMode = .listen
            XCTAssertEqual(engine.next(o).point, upper.center)
        }
    }
}
