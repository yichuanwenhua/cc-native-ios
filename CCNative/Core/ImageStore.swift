import Foundation
import SwiftUI
import UIKit
import CryptoKit

/// 图片缓存：内存 + 沙盒磁盘两级。头像、聊天图片、朋友圈图都从这里走，
/// 第二次打开同一张图完全不发请求，这也是原生 App 比网页版「快」的关键之一。
final class CCImageStore {
    static let shared = CCImageStore()

    private let mem = NSCache<NSString, UIImage>()
    private let dir: URL
    private let io = DispatchQueue(label: "cn.yccmhq.cc.img", attributes: .concurrent)

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ccimg", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        dir = base
        mem.countLimit = 300
    }

    static func absolute(_ s: String) -> String {
        let raw = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return "" }
        if raw.lowercased().hasPrefix("http") { return raw }
        guard let b = URL(string: CCConfig.base) else { return raw }
        let origin = (b.scheme ?? "https") + "://" + (b.host ?? "yccmhq.cn")
        let basePath = b.path
        var p = raw.hasPrefix("/") ? raw : "/" + raw
        if !basePath.isEmpty, p.hasPrefix(basePath) { return origin + p }
        if !p.hasPrefix("/uploads/") && !p.hasPrefix("/cc/") { return origin + basePath + p }
        return origin + p
    }

    private func key(_ urlString: String) -> String {
        let abs = CCImageStore.absolute(urlString)
        let digest = SHA256.hash(data: Data(abs.utf8)).map { String(format: "%02x", $0) }.joined()
        return String(digest.prefix(40))
    }

    func localFile(for urlString: String) -> URL {
        dir.appendingPathComponent(key(urlString))
    }

    func cached(_ urlString: String) -> UIImage? {
        let k = key(urlString) as NSString
        if let img = mem.object(forKey: k) { return img }
        let f = localFile(for: urlString)
        if let data = try? Data(contentsOf: f), let img = UIImage(data: data) {
            mem.setObject(img, forKey: k)
            return img
        }
        return nil
    }

    func store(_ image: UIImage, for urlString: String) {
        mem.setObject(image, forKey: key(urlString) as NSString)
        let f = localFile(for: urlString)
        guard let data = image.jpegData(compressionQuality: 0.86) else { return }
        io.async { try? data.write(to: f, options: .atomic) }
    }

    func download(_ urlString: String) async -> UIImage? {
        let abs = CCImageStore.absolute(urlString)
        guard let url = URL(string: abs) else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let img = UIImage(data: data) else { return nil }
            store(img, for: urlString)
            return img
        } catch {
            return nil
        }
    }

    /// 把聊天图片先落到本地，并把路径写回数据库——以后断网也能看历史图片
    func persistForMessage(_ urlString: String, messageId: String) async {
        guard !urlString.isEmpty else { return }
        let f = localFile(for: urlString)
        if !FileManager.default.fileExists(atPath: f.path) {
            _ = await download(urlString)
        }
        if FileManager.default.fileExists(atPath: f.path) {
            LocalDB.shared.setLocalPath(messageId: messageId, path: f.path)
        }
    }

    func diskSize() -> Int64 {
        let fm = FileManager.default
        var total: Int64 = 0
        if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
            for u in items {
                if let v = try? u.resourceValues(forKeys: [.fileSizeKey]), let s = v.fileSize { total += Int64(s) }
            }
        }
        return total
    }

    func clearDisk() {
        let fm = FileManager.default
        if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for u in items { try? fm.removeItem(at: u) }
        }
        mem.removeAllObjects()
    }
}

/// 异步图片视图：先用磁盘缓存秒出，再按需下载
@MainActor
struct CCAsyncImage: View {
    let urlString: String

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color.gray.opacity(0.15)
            }
        }
        .clipped()
        .task(id: urlString) { @MainActor in
            guard !urlString.isEmpty else { return }
            if let hit = CCImageStore.shared.cached(urlString) { image = hit; return }
            image = await CCImageStore.shared.download(urlString)
        }
    }
}
