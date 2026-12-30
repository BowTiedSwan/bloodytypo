import XCTest
@testable import TypingCore

final class CoreTests: XCTestCase {
    func course(_ layout: Layout) throws -> Course {
        let url = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources/BloodyTypo/Resources/en.json")
        return Course(try JSONDecoder().decode(Language.self, from: Data(contentsOf: url)), layout: layout)
    }

    func testPhysicalMaps() throws {
        for layout in Layout.allCases {
            let board = Board(layout)
            XCTAssertEqual(board.byCode.count, 48)
            XCTAssertEqual(board.byLetter.count, 95)
            XCTAssertEqual(board.byCode[3]?.base, layout == .qwerty ? "f" : "u")
            XCTAssertEqual(board.byCode[38]?.base, layout == .qwerty ? "j" : "h")
            XCTAssertEqual(board.byCode[38]?.hand, "Right index")
            XCTAssertEqual(board.byLetter[" "]?.hand, "Either thumb")
            XCTAssertEqual(board.byCode[18]?.shifted, "!")
            XCTAssertEqual(board.byLetter["Q"]?.hand, layout == .qwerty ? "Left little" : "Left ring")
        }
    }

    func testGeometryAndCorrection() {
        let k = Board(.qwerty).byLetter
        let goal = k["f"]!
        XCTAssertEqual(goal.correction(from: k["d"]!).band, .near)
        XCTAssertEqual(goal.correction(from: k["r"]!).band, .near)
        XCTAssertEqual(goal.correction(from: k["h"]!).band, .middle)
        XCTAssertEqual(goal.correction(from: k["p"]!).band, .far)
        XCTAssertEqual(goal.correction(from: k["p"]!).direction, "move down + left")
        XCTAssertEqual(goal.correction(from: k["p"]!).vertical, "down")
        XCTAssertEqual(goal.correction(from: k["v"]!).vertical, "up")
        XCTAssertLessThan(goal.correction(from: k["p"]!).pan, 0)
        XCTAssertGreaterThan(goal.correction(from: k["s"]!).pan, 0)
        XCTAssertEqual(goal.correction(from: goal).direction, "check Shift")
        XCTAssertEqual(k[" "]!.correction(from: k["b"]!).band, .near)
    }

    func testCurriculumCoverage() throws {
        for layout in Layout.allCases {
            let course = try course(layout)
            print(layout, course.lessons.count, "lessons,", course.drills.count, "drills")
            let board = Board(layout)
            XCTAssertEqual(Set(course.drills.map(\.id)).count, course.drills.count)
            XCTAssertEqual(Set(course.lessons.first!.learned), Set(board.keys.filter(\.bump).map(\.base)))
            XCTAssertEqual(Set(course.lessons.last!.learned).count, 26)
            for lesson in course.lessons {
                for drill in lesson.drills {
                    if lesson.id < 13 {
                        XCTAssertTrue(Set(drill.text).isSubset(of: Set(lesson.learned + " ")), drill.id)
                    }
                    var session = Session(drill)
                    for (n,c) in drill.text.enumerated() {
                        XCTAssertNotNil(board.byLetter[c], String(c))
                        XCTAssertTrue(session.enter(c, at: Double(n)))
                    }
                    XCTAssertTrue(session.finished(200))
                    XCTAssertEqual(session.accuracy, 1)
                }
                for seconds in [nil,30,60] {
                    let practice = course.practice(learned: lesson.learned, weak: ["f","u","z"], seconds: seconds)
                    XCTAssertTrue(Set(practice.text).isSubset(of: Set(lesson.learned + " ")))
                }
            }
        }
    }

    func testSessionAndHistory() throws {
        var s = Session(Drill(id: "a", title: "Test", text: "ff jj"))
        XCTAssertFalse(s.enter("d", at: 1))
        XCTAssertEqual(s.expected, "f")
        XCTAssertEqual(s.wrong, "d")
        s.enter("f", at: 2)
        XCTAssertNil(s.wrong)
        s.pause(3)
        XCTAssertEqual(s.elapsed(43), 2)
        s.resume(43)
        for c in "f jj" { s.enter(c, at: 47) }
        XCTAssertFalse(s.enter("a", at: 48))
        let run = s.result(at: 51)
        XCTAssertEqual(run.duration, 6)
        XCTAssertEqual(run.accuracy, 5.0/6)
        XCTAssertEqual(run.speed, 10)
        XCTAssertEqual(run.points, 4)
        var history = History()
        history.runs = [run,run]
        let copy = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(history))
        XCTAssertEqual(copy.completed, ["a"])
        XCTAssertEqual(copy.trouble.first?.value, 2)
        XCTAssertEqual(copy.accuracy, run.accuracy)
        XCTAssertEqual(copy.speed, run.speed)
        XCTAssertEqual(copy.streak(), 1)
    }

    func testSprintDeadline() {
        var session = Session(Drill(id: "time", title: "Time", text: "abc", seconds: 30))
        XCTAssertFalse(session.finished(1000))
        session.enter("a", at: 1001)
        XCTAssertFalse(session.finished(1030.9))
        XCTAssertFalse(session.enter("b", at: 1031))
        XCTAssertTrue(session.finished(1033))
        XCTAssertEqual(session.result(at: 1034).duration, 30)
        XCTAssertEqual(session.cursor, 1)
    }

    func testRehearseMistakesInContext() throws {
        var s = Session(Drill(id: "test", title: "Test", text: "Hello you!"))
        for c in "hHello you.!" { s.enter(c, at: 1) }
        let repair = try XCTUnwrap(s.repair(prefix: "test."))
        XCTAssertTrue(repair.text.contains("Hello"))
        XCTAssertTrue(repair.text.contains("you!"))
        XCTAssertTrue(repair.text.contains("HH"))
        XCTAssertTrue(repair.text.contains("!!"))
    }
}
