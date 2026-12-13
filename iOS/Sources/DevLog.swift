import Foundation
import YTMKit

// The Mac app's DevHarness.swift holds these beside its MCP server, which the iPhone app has no use for.

/// A line for the diagnostic log, which only gets it handed over.
@MainActor func devLog(_ line: @autoclosure () -> String) {
    DiagnosticLog.shared.write(line())
}

extension ResolvedStream {
    /// "itag 140 · 128 kbps · playlist of 712 segments", for the log.
    var summary: String {
        let itag = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "itag" }?.value
        let segments = playlist.map { $0.components(separatedBy: "#EXTINF").count - 1 }
        let how = isHLS ? "YouTube HLS" : segments.map { "playlist of \($0) segments" } ?? "whole file"
        return [itag.map { "itag \($0)" }, bitrate.map { "\($0 / 1000) kbps" }, how].compactMap(\.self)
            .joined(separator: " · ")
    }
}
