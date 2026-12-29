// Local single-owner GPU test. No display, controller or game capture.
import Cocoa
import Metal

private final class OffscreenPass {
    let presenter:Presenter
    let pass=MTLRenderPassDescriptor()
    init() throws {
        presenter=try Presenter()
        presenter.mode = .pixel
        presenter.shadowMask = .off
        presenter.displayOptions.scaleFilter = .nearest
        presenter.smoothMotion=false
        presenter.enhancedMotion=false
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:960,height:600,mipmapped:false)
        d.storageMode = .private
        d.usage = .renderTarget
        guard let t=presenter.device.makeTexture(descriptor:d) else {throw PreviewError.texture}
        pass.colorAttachments[0].texture=t
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
    }
}
private var bench:OffscreenPass?
@_cdecl("nc_offscreen")
public func ncOffscreen(_ data:UnsafePointer<UInt8>,_ count:Int,_ field:UInt64)->Double {
    autoreleasepool {
        do {
            if bench==nil {bench=try OffscreenPass()}
            guard let b=bench,b.presenter.upload(Data(bytes:data,count:count),sequence:field),
                  try b.presenter.encode(b.pass,width:960,height:600) else { return -1.0 }
            return b.presenter.d7LastOffscreenGPUms ?? 0
        } catch {return -1.0}
    }
}
