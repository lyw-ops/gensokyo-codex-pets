import AppKit
import CryptoKit
import ImageIO

// Most frames of a clip differ from its base drawing only where something moves (a hand, a bowl, a
// symbol). The app ships such a frame as the changed rectangle alone and puts the whole drawing back
// together when it is drawn. The rebuilt pixels are the approved pixels: packing refuses any patch whose
// rebuilt frame is not byte-identical to the decoded original, and the app checks the same pixel digest
// the first time it rebuilds each frame.

/// A PNG as ImageIO decodes it: 8-bit RGBA, rows packed tight, top row first.
struct DecodedPixels {
    let width: Int, height: Int
    var bytes: [UInt8]
    let space: CGColorSpace, info: CGBitmapInfo, intent: CGColorRenderingIntent, interpolates: Bool

    static func decode(_ data: Data) -> DecodedPixels? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return DecodedPixels(image)
    }
    init?(_ image: CGImage) {
        guard image.bitsPerComponent == 8, image.bitsPerPixel == 32, let space = image.colorSpace,
              let raw = image.dataProvider?.data as Data?, raw.count >= image.bytesPerRow * image.height else { return nil }
        let rows = image.height, row = image.width * 4, stride = image.bytesPerRow
        width = image.width; height = rows
        var packed = [UInt8](repeating: 0, count: row * rows)
        raw.withUnsafeBytes { source in
            packed.withUnsafeMutableBytes { target in
                for y in 0..<rows {
                    target.baseAddress!.advanced(by: y * row).copyMemory(from: source.baseAddress!.advanced(by: y * stride), byteCount: row)
                }
            }
        }
        bytes = packed; self.space = space; info = image.bitmapInfo; intent = image.renderingIntent; interpolates = image.shouldInterpolate
    }
    private init(width: Int, height: Int, bytes: [UInt8], like other: DecodedPixels) {
        self.width = width; self.height = height; self.bytes = bytes
        space = other.space; info = other.info; intent = other.intent; interpolates = other.interpolates
    }
    func sameLayout(_ other: DecodedPixels) -> Bool {
        info == other.info && intent == other.intent && interpolates == other.interpolates
            && CFEqual(space, other.space)
    }
    var sha256: String { digest(Data(bytes)) }
    var image: CGImage? {
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: space, bitmapInfo: info, provider: provider, decode: nil,
                       shouldInterpolate: interpolates, intent: intent)
    }
    func crop(x: Int, y: Int, width w: Int, height h: Int) -> DecodedPixels {
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for row in 0..<h {
            let from = ((y + row) * width + x) * 4
            out.replaceSubrange(row * w * 4 ..< (row + 1) * w * 4, with: bytes[from ..< from + w * 4])
        }
        return DecodedPixels(width: w, height: h, bytes: out, like: self)
    }
    mutating func paste(_ patch: DecodedPixels, x: Int, y: Int) {
        for row in 0..<patch.height {
            let to = ((y + row) * width + x) * 4
            bytes.replaceSubrange(to ..< to + patch.width * 4, with: patch.bytes[row * patch.width * 4 ..< (row + 1) * patch.width * 4])
        }
    }
    /// The smallest rectangle outside which `other` has exactly these bytes; nil when every byte matches.
    func changedRect(to other: DecodedPixels) -> (x: Int, y: Int, width: Int, height: Int)? {
        var minX = width, minY = height, maxX = -1, maxY = -1
        bytes.withUnsafeBufferPointer { a in other.bytes.withUnsafeBufferPointer { b in
            for y in 0..<height {
                let row = y * width * 4
                if memcmp(a.baseAddress! + row, b.baseAddress! + row, width * 4) == 0 { continue }
                minY = min(minY, y); maxY = y
                for x in 0..<width where memcmp(a.baseAddress! + row + x * 4, b.baseAddress! + row + x * 4, 4) != 0 {
                    minX = min(minX, x); maxX = max(maxX, x)
                }
            }
        } }
        return maxY < 0 ? nil : (minX, minY, maxX - minX + 1, maxY - minY + 1)
    }
    func png() -> Data? {
        guard let image else { return nil }
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data as CFMutableData, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }
}

/// `patches.json` beside a clip's `source.json`. Its digest is pinned per clip directory in the
/// Info.plist dictionary `PetFramePatches`.
struct FramePatchTable: Codable {
    struct Patch: Codable { let x: Int; let y: Int; let width: Int; let height: Int; let patch_sha256: String; let pixels_sha256: String }
    let frame_patch_version: Int
    /// Frames shipped as the changed rectangle only, by manifest file path.
    let patches: [String: Patch]
    /// Frames not shipped at all because the base or an earlier frame has the same approved bytes.
    let shared: [String]
}

/// One frame rebuilt from its clip's base drawing and its changed rectangle each time it is drawn,
/// so nothing full-size stays in memory beyond what `ScaledFrames` already caches.
final class PatchedFrame: NSImage {
    // Set once by the convenience initializer. NSImage's required initializers are inherited only
    // while this class declares no designated initializer of its own.
    private(set) var baseData = Data(), patchData = Data(), x = 0, y = 0, pixelsSHA = "", label = ""
    private var checked = false
    private(set) var failure: String?

    convenience init(baseData: Data, patchData: Data, x: Int, y: Int, side: Int, pixelsSHA: String, label: String) {
        self.init(size: NSSize(width: side, height: side))
        self.baseData = baseData; self.patchData = patchData; self.x = x; self.y = y; self.pixelsSHA = pixelsSHA; self.label = label
    }

    /// The whole frame's pixels, checked against the packed digest the first time.
    func pixels() -> DecodedPixels? {
        guard var base = DecodedPixels.decode(baseData), let patch = DecodedPixels.decode(patchData),
              base.sameLayout(patch), x >= 0, y >= 0, x + patch.width <= base.width, y + patch.height <= base.height else {
            failure = "\(label) 补丁无法解码"; return nil
        }
        base.paste(patch, x: x, y: y)
        if !checked {
            guard base.sha256 == pixelsSHA else { failure = "\(label) 拼回的像素与打包时不一致"; return nil }
            checked = true
        }
        return base
    }
    /// An ordinary bitmap NSImage of the whole frame, or the bare base drawing if the patch is unusable.
    func composed() -> NSImage? {
        if let made = pixels()?.image {
            let image = NSImage(size: size); image.addRepresentation(NSBitmapImageRep(cgImage: made)); return image
        }
        if !reported { reported = true; PetLog.shared.write("frame_patch_failed", ["frame": label, "reason": failure ?? "unknown"]) }
        return NSImage(data: baseData)
    }
    private var reported = false
    override func draw(in dstRect: NSRect, from srcRect: NSRect, operation op: NSCompositingOperation, fraction delta: CGFloat,
                       respectFlipped: Bool, hints: [NSImageRep.HintKey: Any]?) {
        composed()?.draw(in: dstRect, from: srcRect, operation: op, fraction: delta, respectFlipped: respectFlipped, hints: hints)
    }
    override func draw(in rect: NSRect, from fromRect: NSRect, operation op: NSCompositingOperation, fraction delta: CGFloat) {
        composed()?.draw(in: rect, from: fromRect, operation: op, fraction: delta)
    }
    override func draw(at point: NSPoint, from fromRect: NSRect, operation op: NSCompositingOperation, fraction delta: CGFloat) {
        composed()?.draw(at: point, from: fromRect, operation: op, fraction: delta)
    }
    override func draw(in rect: NSRect) { composed()?.draw(in: rect) }
}

enum FramePatches {
    static func pinned(_ directory: String) -> String? {
        (Bundle.main.object(forInfoDictionaryKey: "PetFramePatches") as? [String: String])?[directory]
    }

    /// Rebuilds every patched frame and checks its pixel digest. Returns the failures.
    static func verify(_ clips: ClipSet) -> (count: Int, failures: [String]) {
        var count = 0, failures = [String]()
        var seen = Set<ObjectIdentifier>()
        for clip in clips.all {
            for case let frame as PatchedFrame in clip.images where seen.insert(ObjectIdentifier(frame)).inserted {
                count += 1
                if frame.pixels() == nil { failures.append(frame.failure ?? frame.label) }
            }
        }
        return (count, failures)
    }

    /// Build step: replaces each frame of every packaged clip under `resources` by its changed rectangle
    /// (or drops it when the base or an earlier frame has the same bytes) and writes `patches.json`.
    /// Every source byte is checked against the pinned manifests first, and every patch must rebuild the
    /// original pixels exactly and draw exactly like the original at the smallest and largest pet sizes.
    /// Returns the `PetFramePatches` pins.
    static func pack(resources: URL, log: (String) -> Void) throws -> [String: String] {
        var pins = [String: String]()
        let manager = FileManager.default
        for spec in ClipSpec.registry {
            let root = resources.appendingPathComponent(spec.directory)
            let manifestURL = root.appendingPathComponent("source.json")
            guard manager.fileExists(atPath: manifestURL.path) else { continue }
            try require(!manager.fileExists(atPath: root.appendingPathComponent("patches.json").path), "\(spec.directory) 已经打包过")
            let manifestBytes = try Data(contentsOf: manifestURL)
            let pinnedManifest = Bundle.main.object(forInfoDictionaryKey: spec.manifestKey) as? String ?? ""
            let pinnedBase = Bundle.main.object(forInfoDictionaryKey: spec.baseKey) as? String ?? ""
            try require(digest(manifestBytes) == pinnedManifest, "\(spec.directory) 清单与 Info.plist 不符")
            let manifest = try JSONDecoder().decode(Manifest.self, from: manifestBytes)
            let baseData = try Data(contentsOf: root.appendingPathComponent("base.png"))
            try require(digest(baseData) == pinnedBase && manifest.base.sha256 == pinnedBase, "\(spec.directory) 基准与 Info.plist 不符")
            guard let base = DecodedPixels.decode(baseData), base.width == spec.side, base.height == spec.side else {
                throw AssetFailure(message: "\(spec.directory) 基准无法解码")
            }
            var known: Set<String> = [pinnedBase], patches = [String: FramePatchTable.Patch](), shared = [String]()
            var before = 0, after = 0
            for frame in manifest.frames where frame.file.hasPrefix("frames/") {
                let url = root.appendingPathComponent(frame.file)
                let data = try Data(contentsOf: url)
                try require(digest(data) == frame.sha256, "\(spec.directory)/\(frame.file) 与清单不符")
                before += data.count
                if known.contains(frame.sha256) { shared.append(frame.file); try manager.removeItem(at: url); continue }
                known.insert(frame.sha256)
                guard let pixels = DecodedPixels.decode(data), pixels.width == base.width, pixels.height == base.height,
                      pixels.sameLayout(base) else { throw AssetFailure(message: "\(spec.directory)/\(frame.file) 无法解码") }
                let box = base.changedRect(to: pixels) ?? (0, 0, 1, 1)
                let crop = pixels.crop(x: box.x, y: box.y, width: box.width, height: box.height)
                guard let patchData = crop.png(), patchData.count < data.count else { after += data.count; continue }
                // The patch must decode to the cropped bytes and rebuild the frame byte for byte.
                guard let back = DecodedPixels.decode(patchData), back.sameLayout(base), back.bytes == crop.bytes else {
                    throw AssetFailure(message: "\(spec.directory)/\(frame.file) 补丁不是无损的")
                }
                var rebuilt = base; rebuilt.paste(back, x: box.x, y: box.y)
                try require(rebuilt.bytes == pixels.bytes, "\(spec.directory)/\(frame.file) 拼回的像素不一致")
                let patched = PatchedFrame(baseData: baseData, patchData: patchData, x: box.x, y: box.y, side: spec.side,
                                           pixelsSHA: pixels.sha256, label: "\(spec.directory)/\(frame.file)")
                try require(drawsAlike(patched, NSImage(data: data)!, spec: spec), "\(spec.directory)/\(frame.file) 画出来与原图不同")
                try patchData.write(to: url)
                patches[frame.file] = .init(x: box.x, y: box.y, width: box.width, height: box.height,
                                            patch_sha256: digest(patchData), pixels_sha256: pixels.sha256)
                after += patchData.count
            }
            guard !patches.isEmpty || !shared.isEmpty else { continue }
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let table = try encoder.encode(FramePatchTable(frame_patch_version: 1, patches: patches, shared: shared))
            try table.write(to: root.appendingPathComponent("patches.json"))
            pins[spec.directory] = digest(table)
            log("\(spec.directory): \(patches.count) patched, \(shared.count) shared, \(before) → \(after) bytes")
        }
        return pins
    }

    /// Draws both images the way `PetView` does at the smallest and largest pet sizes on a 2× screen.
    static func drawsAlike(_ a: NSImage, _ b: NSImage, spec: ClipSpec) -> Bool {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        for side in [160.0, 400.0] {
            let bounds = NSRect(x: 0, y: 0, width: side, height: side), rect = artworkRect(in: bounds, spec: spec)
            let pixels = CGSize(width: side * 2, height: side * 2)
            guard let x = ScaledFrames().image(a, in: rect, bounds: bounds, pixels: pixels, space: space),
                  let y = ScaledFrames().image(b, in: rect, bounds: bounds, pixels: pixels, space: space),
                  let dx = x.dataProvider?.data as Data?, let dy = y.dataProvider?.data as Data? else { return false }
            if dx != dy { return false }
        }
        return true
    }
}
