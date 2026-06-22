import SwiftUI
import AVFoundation

class PreviewNSView: NSView {
    var previewLayer: AVCaptureVideoPreviewLayer?
    
    override func layout() {
        super.layout()
        previewLayer?.frame = self.bounds
    }
}

struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession
    
    func makeNSView(context: Context) -> PreviewNSView {
        let view = PreviewNSView()
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        view.layer = previewLayer
        view.wantsLayer = true
        view.previewLayer = previewLayer
        
        return view
    }
    
    func updateNSView(_ nsView: PreviewNSView, context: Context) {
        if nsView.previewLayer?.session !== session {
            nsView.previewLayer?.session = session
        }
    }
    
    static func dismantleNSView(_ nsView: PreviewNSView, coordinator: ()) {
        nsView.previewLayer?.session = nil
        nsView.previewLayer?.removeFromSuperlayer()
    }
}
