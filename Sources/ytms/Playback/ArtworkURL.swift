import Foundation

extension URL {
    /// Video thumbnails come as hqdefault: 4:3, the 16:9 picture between black bars, which a square crop
    /// keeps. mqdefault is the same picture without them (320×180).
    var unboxed: URL {
        guard host == "i.ytimg.com", pathComponents.count == 4, pathComponents[1] == "vi",
              ["hqdefault.jpg", "sddefault.jpg", "default.jpg"].contains(pathComponents[3]) else { return self }
        return URL(string: "https://i.ytimg.com/vi/\(pathComponents[2])/mqdefault.jpg") ?? self
    }

    /// YouTube's picture URLs carry their size (`=w120-h120…` for artwork, `=s88…` for account and
    /// channel pictures); ask for a bigger one.
    func artwork(size: Int) -> URL {
        // Video thumbnails come as hqdefault, 480×360 with the picture letterboxed; maxresdefault is 1280×720.
        if host == "i.ytimg.com", size > 480, pathComponents.count == 4, pathComponents[1] == "vi" {
            return URL(string: "https://i.ytimg.com/vi/\(pathComponents[2])/maxresdefault.jpg") ?? self
        }
        let string = absoluteString
        if let range = string.range(of: #"=w\d+-h\d+"#, options: .regularExpression) {
            return URL(string: string.replacingCharacters(in: range, with: "=w\(size)-h\(size)")) ?? self
        }
        if let range = string.range(of: #"=s\d+"#, options: .regularExpression) {
            return URL(string: string.replacingCharacters(in: range, with: "=s\(size)")) ?? self
        }
        return self
    }
}
