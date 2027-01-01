import Foundation
import Testing
@testable import Archive_Pro

@Suite(.timeLimit(.minutes(1)))
struct ToolRunnerTests {
    private let shell = URL(filePath: "/bin/sh")
    
    @Test
    func returnsStatusAndOutput() async throws {
        let result = try await ToolRunner.run(shell, ["-c", "echo out; echo problem >&2; exit 3"])
        
        #expect(result.status == 3)
        #expect(result.contains("out"))
        #expect(result.contains("problem"))
        #expect(throws: ArchiveError.self) { try result.requireSuccess() }
    }
    
    @Test
    func passesInput() async throws {
        let result = try await ToolRunner.run(URL(filePath: "/bin/cat"), [], input: "секрет")
        #expect(result.output == "секрет")
    }
    
    @Test
    func doesNotWaitForMissingInput() async throws {
        let result = try await ToolRunner.run(URL(filePath: "/bin/cat"), [])
        #expect(result.output.isEmpty)
    }
    
    @Test
    func readsLargeOutput() async throws {
        let result = try await ToolRunner.run(shell, ["-c", "yes | head -c 1000000"])
        #expect(result.output.utf8.count == 1_000_000)
    }
    
    @Test
    func reportsProgress() async throws {
        var values: [Double] = []
        
        _ = try await ToolRunner.run(
            shell,
            ["-c", "printf ' 10%%'; sleep 0.2; printf '\\b\\b\\b\\b 55%% 1 + file'; sleep 0.2; printf '\\b100%%'"]
        ) {
            values.append($0)
        }
        
        #expect(values == [0.1, 0.55, 1])
    }
    
    @Test
    func cancelStopsTheTool() async throws {
        let start = ContinuousClock.now
        
        let job = Task {
            try await ToolRunner.run(URL(filePath: "/bin/sleep"), ["30"])
        }
        
        try await Task.sleep(for: .milliseconds(200))
        job.cancel()
        
        await #expect(throws: CancellationError.self) { try await job.value }
        #expect(ContinuousClock.now - start < .seconds(10))
    }
    
    @Test
    func throwsForMissingTool() async {
        await #expect(throws: (any Error).self) {
            try await ToolRunner.run(URL(filePath: "/usr/bin/does-not-exist"), [])
        }
    }
}
