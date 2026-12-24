import AppKit

for n in 1...10 {
    let code = String(format: "%02d",n)
    let images = try ["base","skyline","bridge","front"].map { layer in
        let url = URL(fileURLWithPath:"Layers/\(code)-\(layer).png")
        return NSBitmapImageRep(data:try Data(contentsOf:url))!.cgImage!
    }
    let w=images[0].width, h=images[0].height
    let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    for image in images {
        precondition(image.width == w && image.height == h)
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
    }
    let bytes=ctx.data!.assumingMemoryBound(to:UInt8.self)
    for p in 0..<(w*h) { precondition(bytes[4*p+3] == 255, "Lücke in \(code)") }
}
print("10 vollständige Bildflächen")
