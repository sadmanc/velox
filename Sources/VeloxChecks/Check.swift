import Foundation

// Minimal assertion harness — CLT ships neither XCTest nor Swift Testing,
// so checks run as a plain executable: `swift run velox-checks`.

nonisolated(unsafe) var checkFailures = 0
nonisolated(unsafe) var checkCount = 0

func check(
    _ condition: Bool, _ message: String,
    file: StaticString = #fileID, line: UInt = #line
) {
    checkCount += 1
    if !condition {
        checkFailures += 1
        print("FAIL [\(file):\(line)] \(message)")
    }
}

func checkEqual<T: Equatable>(
    _ a: T, _ b: T, _ message: String,
    file: StaticString = #fileID, line: UInt = #line
) {
    checkCount += 1
    if a != b {
        checkFailures += 1
        print("FAIL [\(file):\(line)] \(message): \(a) != \(b)")
    }
}
