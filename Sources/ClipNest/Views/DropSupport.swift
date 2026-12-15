import SwiftUI
import UniformTypeIdentifiers
import AppKit
import ClipNestCore

/// 处理拖进主窗口的图片、文件、链接与文字。
@MainActor
enum DropCapture {
    static func handle(providers: [NSItemProvider], state: AppState) {
        guard !providers.isEmpty else { return }
        let source = SourceInfo(app: "拖拽导入")

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                loadImageData(from: provider) { data in
                    guard let data else { return }
                    state.captureImage(data: data, source: source)
                }
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                loadFileURL(from: provider) { url in
                    guard let url else { return }
                    let ext = url.pathExtension
                    if let type = UTType(filenameExtension: ext), type.conforms(to: .image),
                       let data = try? Data(contentsOf: url) {
                        state.captureImage(
                            data: data,
                            caption: url.deletingPathExtension().lastPathComponent,
                            source: source
                        )
                    } else if let type = UTType(filenameExtension: ext), type.conforms(to: .text),
                              let text = try? String(contentsOf: url, encoding: .utf8) {
                        state.captureText(text, source: source)
                    } else {
                        state.showToast("只支持拖入图片或文本文件")
                    }
                }
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                loadURLString(from: provider) { string in
                    guard let string else { return }
                    state.captureURL(string, title: nil, source: source)
                }
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                loadText(from: provider) { text in
                    guard let text else { return }
                    state.captureText(text, source: source)
                }
                return
            }
        }
        state.showToast("不支持拖入的内容")
    }

    private static func loadImageData(from provider: NSItemProvider, completion: @escaping @MainActor (Data?) -> Void) {
        let identifier = provider.registeredTypeIdentifiers.first {
            UTType($0)?.conforms(to: .image) == true
        } ?? UTType.image.identifier
        provider.loadDataRepresentation(forTypeIdentifier: identifier) { data, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { completion(data) }
            }
        }
    }

    private static func loadFileURL(from provider: NSItemProvider, completion: @escaping @MainActor (URL?) -> Void) {
        let identifier = provider.registeredTypeIdentifiers.first {
            UTType($0)?.conforms(to: .fileURL) == true
        } ?? UTType.fileURL.identifier
        provider.loadItem(forTypeIdentifier: identifier, options: nil) { item, _ in
            var url: URL?
            if let value = item as? URL {
                url = value
            } else if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else if let string = item as? String {
                url = URL(string: string)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { completion(url) }
            }
        }
    }

    private static func loadURLString(from provider: NSItemProvider, completion: @escaping @MainActor (String?) -> Void) {
        let identifier = provider.registeredTypeIdentifiers.first {
            UTType($0)?.conforms(to: .url) == true
        } ?? UTType.url.identifier
        provider.loadItem(forTypeIdentifier: identifier, options: nil) { item, _ in
            var string: String?
            if let url = item as? URL {
                string = url.absoluteString
            } else if let text = item as? String {
                string = text
            } else if let data = item as? Data {
                string = String(data: data, encoding: .utf8)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { completion(string) }
            }
        }
    }

    private static func loadText(from provider: NSItemProvider, completion: @escaping @MainActor (String?) -> Void) {
        let identifier = provider.registeredTypeIdentifiers.first {
            UTType($0)?.conforms(to: .plainText) == true
        } ?? UTType.plainText.identifier
        provider.loadItem(forTypeIdentifier: identifier, options: nil) { item, _ in
            var text: String?
            if let string = item as? String {
                text = string
            } else if let data = item as? Data {
                text = String(data: data, encoding: .utf8)
            } else if let url = item as? URL {
                text = try? String(contentsOf: url, encoding: .utf8)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { completion(text) }
            }
        }
    }
}
