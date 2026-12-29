import MetalKit
if CommandLine.arguments.contains("--benchmark"), let device = MTLCreateSystemDefaultDevice() { try benchmark(device); exit(0) }
if CommandLine.arguments.contains("--smoke-test") {
    guard let device = MTLCreateSystemDefaultDevice() else { print("Metal unavailable"); exit(1) }
    do { try smokeTest(device) } catch { print(error); exit(1) }
    exit(0)
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
