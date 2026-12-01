import Foundation
import CoreGraphics
import WaltzCore

final class Dec01Tests {
    let db = try! GuideDatabase.bundled()
    func box(_ text: String, x: Double = 0.08, y: Double) -> TextBox {
        TextBox(text: text, confidence: 0.3, rect: UnitRect(x: x, y: y, width: 0.22, height: 0.025))
    }
    func read(_ fixture: Int, width: Int, focused: Bool) -> Observation {
        print("READ dec01-\(fixture) width=\(width) focused=\(focused)")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures")
        let image = try! loadImage(root.appendingPathComponent("dec01-\(fixture).png").path)
        let height = Int(Double(width) * Double(image.height) / Double(image.width))
        let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        c.interpolationQuality = .high
        c.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try! VisionReader(database: db).read(c.makeImage()!, preferOptions: focused)
    }
    func testBadgeAndOppositeColumnNoiseAreNotFifthAnswers() {
        let classifier = SceneClassifier(database: db)
        let answers = ["荒唐可笑", "文明开化", "平民的胜利", "权力博弈"].enumerated().map { box($0.element, y: 0.325 + Double($0.offset) * 0.095) }
        let badge = box("自星", x: 0.70, y: 0.68)
        let o = classifier.classify(lines: answers + [badge, box("任务信息", x: 0.6, y: 0.05), box("选举权", y: 0.80)], heartScores: [1,1,1], skip: false, wideLayout: true)
        XCTAssertEqual(o.character, "白星")
        XCTAssertEqual(o.scene, .answers)
        XCTAssertEqual(o.buttons.map(\.text), ["荒唐可笑", "文明开化", "平民的胜利", "权力博弈"])
        let colors = ["黑色", "蓝色", "绿色", "红色"].enumerated().map { box($0.element, y: 0.325 + Double($0.offset) * 0.095) }
        let liu = classifier.classify(lines: colors + [box("琉·巴伐伦卡", x: 0.65, y: 0.68), box("2Q", x: 0.75, y: 0.69)], heartScores: [1,1,1], skip: false, wideLayout: true)
        XCTAssertEqual(liu.scene, .answers)
        XCTAssertEqual(liu.buttons.map(\.text), ["黑色", "蓝色", "绿色", "红色"])
        let right = answers.map { TextBox(text: $0.text, confidence: $0.confidence, rect: UnitRect(x: 0.73, y: $0.rect.y, width: 0.22, height: 0.025)) }
        XCTAssertEqual(classifier.classify(lines: right + [box("玛格达", y: 0.68)], heartScores: [], skip: false, wideLayout: true).buttons.map(\.text), ["荒唐可笑", "文明开化", "平民的胜利", "权力博弈"])
    }
    func testActualNativeQuizzesChooseAnswersInsteadOfAdvancingDialogue() {
        for (fixture, name, expected, answer) in [(2, "白星", ["荒唐可笑", "文明开化", "平民的胜利", "权力博弈"], 0), (3, "琉", ["黑色", "蓝色", "绿色", "红色"], 3)] {
            for width in [469, 788] {
                for focused in [false, true] {
                    let o = read(fixture, width: width, focused: focused)
                    XCTAssertEqual(o.scene, .answers)
                    XCTAssertEqual(o.character, name)
                    XCTAssertEqual(o.buttons.map(\.text), expected)
                    var engine = Engine(database: db)
                    _ = engine.next(Observation(scene: .menu, character: name, hearts: 3, buttons: [box("好感度问答", y: 0.5)]))
                    let action = engine.next(o)
                    XCTAssertEqual(action.kind, .tap)
                    XCTAssertEqual(action.point, o.buttons.indices.contains(answer) ? o.buttons[answer].center : nil)
                }
            }
        }
    }
    func testPetSingleCharactersAreRecoveredAcrossBothCaptureLayouts() {
        for (fixture, name, widths) in [(1, "冈萨洛", [380, 575, 788]), (4, "汉密尔顿", [300, 690, 900])] {
            for width in widths {
                let o = read(fixture, width: width, focused: true)
                XCTAssertEqual(o.scene, .answers)
                XCTAssertEqual(o.character, name)
                XCTAssertEqual(o.buttons.map(\.text), ["狗", "鸟", "猫", "马"])
                XCTAssertEqual(db.answer(character: name, text: o.text, options: o.buttons.map(\.text))?.index, 1)
                var engine = Engine(database: db)
                _ = engine.next(Observation(scene: .menu, character: name, hearts: 3, buttons: [box("好感度问答", y: 0.5)]))
                let action = engine.next(o)
                XCTAssertEqual(action.kind, .tap)
                XCTAssertEqual(action.point, o.buttons.count == 4 ? o.buttons[1].center : nil)
            }
        }
        XCTAssertNil(db.answer(character: "冈萨洛", text: "宠物", options: ["狗", "乌", "猫", "马"]))
    }
    func testDukeLeavesWithoutAChatGuideAndKeepsFamilyMembersSeparate() {
        let bye = box("一会儿再见", y: 0.7)
        let o = SceneClassifier(database: db).classify(lines: [box("巴伐伦卡大公", x: 0.6, y: 0.725), bye], heartScores: [], skip: false)
        XCTAssertEqual(o.character, "巴伐伦卡大公")
        XCTAssertEqual(o.scene, .menu)
        var engine = Engine(database: db)
        engine.autoSwitch = true
        let action = engine.next(o)
        XCTAssertEqual(action.kind, .tap)
        XCTAssertEqual(action.point, bye.center)
        XCTAssertNil(engine.lockedCharacter)
        let wander = box("闲逛", x: 0.73, y: 0.5)
        XCTAssertEqual(engine.next(Observation(scene: .hub, buttons: [wander])).point, wander.center)
        XCTAssertEqual(db.badgeName(from: "琉·巴伐伦卡"), "琉")
        XCTAssertEqual(db.badgeName(from: "雷斯林·巴伐伦卡"), "雷斯林")
        XCTAssertNil(db.badgeName(from: "巴伐伦卡"))
        XCTAssertNil(db.badgeName(from: "巴伐伦卡大公来访"))
    }
}
