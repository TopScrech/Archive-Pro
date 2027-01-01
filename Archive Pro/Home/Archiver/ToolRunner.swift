import Foundation

/// Runs command line tools without blocking the main actor
struct ToolRunner {
    /// - Parameters:
    ///   - input: Small text written to stdin, keeps secrets out of the process arguments
    ///   - outputURL: File that receives stdout
    ///   - onProgress: Receives values from 0 to 1 for tools that print percentages
    static func run(
        _ toolURL: URL,
        _ arguments: [String],
        in directoryURL: URL? = nil,
        input: String? = nil,
        outputURL: URL? = nil,
        onProgress: ((Double) -> Void)? = nil
    ) async throws -> ToolResult {
        
        try Task.checkCancellation()
        
        let process = Process()
        process.executableURL = toolURL
        process.arguments = arguments
        process.currentDirectoryURL = directoryURL
        
        // GUI apps have no locale, tools need UTF-8 for passwords and file names
        process.environment = ProcessInfo.processInfo.environment.merging(["LC_ALL": "en_US.UTF-8"]) { $1 }
        
        let outputPipe = Pipe()
        process.standardError = outputPipe
        process.standardOutput = outputPipe
        
        var outputFile: FileHandle?
        
        if let outputURL {
            try Data().write(to: outputURL)
            let file = try FileHandle(forWritingTo: outputURL)
            process.standardOutput = file
            outputFile = file
        }
        
        defer {
            try? outputFile?.close()
        }
        
        if let input {
            // Fits into the pipe buffer, so it can be written before launch
            let inputPipe = Pipe()
            try inputPipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
            try inputPipe.fileHandleForWriting.close()
            process.standardInput = inputPipe
        } else {
            // Tools must fail instead of waiting for an answer nobody can give
            process.standardInput = FileHandle.nullDevice
        }
        
        let (chunks, chunkContinuation) = AsyncStream.makeStream(of: Data.self)
        
        outputPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            
            if data.isEmpty {
                handle.readabilityHandler = nil
                chunkContinuation.finish()
            } else {
                chunkContinuation.yield(data)
            }
        }
        
        let reader = Task {
            var output = Data()
            
            for await chunk in chunks {
                output.append(chunk)
                
                if let onProgress, let progress = progress(in: chunk) {
                    onProgress(progress)
                }
            }
            
            return String(decoding: output, as: UTF8.self)
        }
        
        let status: Int32
        
        do {
            status = try await launch(process)
        } catch {
            outputPipe.fileHandleForReading.readabilityHandler = nil
            chunkContinuation.finish()
            throw error
        }
        
        let output = await reader.value
        try Task.checkCancellation()
        
        return ToolResult(name: toolURL.lastPathComponent, status: status, output: output)
    }
    
    /// Returns only after the process has exited, even when cancelled
    private static func launch(_ process: Process) async throws -> Int32 {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                process.terminationHandler = {
                    continuation.resume(returning: $0.terminationStatus)
                }
                
                do {
                    try process.run()
                } catch {
                    process.terminationHandler = nil
                    continuation.resume(throwing: error)
                    return
                }
                
                // Cancelled before launch, when there was nothing to terminate
                if Task.isCancelled {
                    process.terminate()
                }
            }
        } onCancel: {
            if process.isRunning {
                process.terminate()
            }
        }
    }
    
    private static func progress(in chunk: Data) -> Double? {
        let text = String(decoding: chunk, as: UTF8.self)
        
        guard
            let match = text.matches(of: #/(?:^|[\s\x08])(\d{1,3})%/#).last,
            let percent = Double(match.1),
            percent <= 100
        else {
            return nil
        }
        
        return percent / 100
    }
}
