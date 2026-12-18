import Foundation
import Compression

/// Reads the files inside a ZIP (stored or deflate), with size limits so a hostile archive cannot fill memory. Used by the importer.
enum MiniZip {
    struct Entry { let name: String; let data: Data }

    static func entries(_ zip: Data, maxFile: Int = 64 * 1024 * 1024, maxTotal: Int = 160 * 1024 * 1024, maxEntries: Int = 300, keep: (String) -> Bool) -> [Entry] {
        let z = [UInt8](zip)
        func u16(_ o: Int) -> Int { o + 1 < z.count ? Int(z[o]) | (Int(z[o + 1]) << 8) : 0 }
        func u32(_ o: Int) -> Int { u16(o) | (u16(o + 2) << 16) }
        guard z.count > 22 else { return [] }
        // End of central directory record: "PK\u{5}\u{6}", somewhere in the last 64 KB.
        var eocd = -1
        var i = z.count - 22
        let stop = max(0, z.count - 22 - 65_536)
        while i >= stop { if z[i] == 0x50, z[i + 1] == 0x4B, z[i + 2] == 0x05, z[i + 3] == 0x06 { eocd = i; break }; i -= 1 }
        guard eocd >= 0 else { return [] }
        let count = u16(eocd + 10)
        var p = u32(eocd + 16)
        var out: [Entry] = []
        var total = 0
        for _ in 0..<min(count, maxEntries) {
            guard p + 46 <= z.count, z[p] == 0x50, z[p + 1] == 0x4B, z[p + 2] == 0x01, z[p + 3] == 0x02 else { break }
            let method = u16(p + 10), csize = u32(p + 20), usize = u32(p + 24)
            let nlen = u16(p + 28), elen = u16(p + 30), clen = u16(p + 32), lh = u32(p + 42)
            guard p + 46 + nlen <= z.count else { break }
            let name = String(decoding: z[(p + 46)..<(p + 46 + nlen)], as: UTF8.self)
            p += 46 + nlen + elen + clen
            guard keep(name), usize > 0, usize <= maxFile, total + usize <= maxTotal, csize != 0xFFFF_FFFF, usize != 0xFFFF_FFFF, lh + 30 <= z.count else { continue }
            let start = lh + 30 + u16(lh + 26) + u16(lh + 28)
            guard start + csize <= z.count else { continue }
            if method == 0, csize == usize {
                out.append(Entry(name: name, data: Data(z[start..<(start + csize)]))); total += usize
            } else if method == 8 {
                var dst = [UInt8](repeating: 0, count: usize)
                let src = Array(z[start..<(start + csize)])
                let n = compression_decode_buffer(&dst, usize, src, csize, nil, COMPRESSION_ZLIB)
                if n == usize { out.append(Entry(name: name, data: Data(dst))); total += usize }
            }
        }
        return out
    }
}
