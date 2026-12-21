import Foundation
import WaltzCore

extension EngineTests {
    func testHeartProgress() {
        let intel = button("打听情报", 0.48), quiz = button("好感度问答", 0.4)
        for name in ["凌格兰", "巴尔菲", "阿伦"] {
            let topic = button(db.character(named: name)!.topics.first!)
            let topics = Observation(scene: .topics, character: name, buttons: [topic])
            var engine = Engine(database: db)
            engine.autoSwitch = true
            for _ in 0..<2 {
                XCTAssertEqual(engine.next(menu(name, hearts: 2)).point, button("和他聊聊").center)
                XCTAssertEqual(engine.next(topics).kind, .tapAndSkip)
                XCTAssertEqual(engine.next(menu(name, hearts: 3, extra: [intel])).point, intel.center)
                _ = engine.next(Observation(scene: .reward, text: "获得情报"))
            }
            _ = engine.next(menu(name, hearts: 2))
            _ = engine.next(topics)
            _ = engine.next(Observation(scene: .danceScene))
            XCTAssertEqual(engine.next(menu(name, hearts: 3, extra: [intel, quiz])).point, quiz.center)
            XCTAssertEqual(engine.next(menu(name, hearts: 3, extra: [intel])).point, button("一会儿再见", 0.72).center)
            XCTAssertEqual(engine.next(menu(name, hearts: 2)).kind, .wait)
            XCTAssertEqual(engine.next(menu("吉当", hearts: 3, extra: [intel])).point, intel.center)

            for auto in [true, false] {
                var stalled = Engine(database: db)
                stalled.autoSwitch = auto
                for hearts in [1, 1, 2, 2, 2] {
                    XCTAssertEqual(stalled.next(menu(name, hearts: hearts)).point, button("和他聊聊").center)
                    XCTAssertEqual(stalled.next(topics).kind, .tapAndSkip)
                }
                XCTAssertEqual(stalled.next(menu(name, hearts: nil)).kind, .wait)
                let result = stalled.next(menu(name, hearts: 2))
                XCTAssertEqual(result.kind, auto ? .tap : .pause)
                XCTAssertEqual(result.point, auto ? button("一会儿再见", 0.72).center : nil)
            }
        }
    }
}

extension EngineTests {
    func testDiagnosticExport() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("operations.log"), out = dir.appendingPathComponent("test.txt")
        let observation = Observation(scene: .menu, character: "凌格兰", hearts: 2, text: "不导出的对白", heartScores: [0.1, 1, 1])
        let row = DiagnosticLog.reading(observation, width: 600, height: 1300)
        let history = "旧记录\n" + String(repeating: row + "\n", count: 3000)
        try history.write(to: source, atomically: true, encoding: .utf8)
        try DiagnosticLog.export(from: source, to: out, header: "测试")
        let text = try String(contentsOf: out, encoding: .utf8)
        XCTAssertEqual(text.split(separator: "\n").count, 3001)
        XCTAssertEqual(text.contains("旧记录"), false)
        XCTAssertEqual(text.contains("不导出的对白"), false)
        XCTAssertEqual(text.contains("凌格兰 爱心=2/3 红色覆盖率="), true)
        XCTAssertEqual(try String(contentsOf: source, encoding: .utf8), history)
    }
}
