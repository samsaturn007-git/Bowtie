import AppKit
let url = URL(fileURLWithPath:CommandLine.arguments[1])
func color(_ rgb: Int) -> CGColor {
    CGColor(red:Double(rgb>>16 & 255)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255,alpha:1)
}
func draw(_ n:Int) -> Data {
    let space = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x:Double(n)/1024,y:Double(n)/1024)
    func layer(_ path: CGPath,_ colors:[Int],_ start:CGPoint,_ end:CGPoint, shadow:Bool = false) {
        ctx.saveGState()
        if shadow {
            ctx.setShadow(offset:CGSize(width:0,height:-Double(n)*0.023),blur:Double(n)*0.038,color:CGColor(gray:0,alpha:0.42))
            ctx.addPath(path); ctx.setFillColor(color(colors.last!)); ctx.fillPath()
            ctx.setShadow(offset:.zero,blur:0,color:nil)
        }
        ctx.addPath(path); ctx.clip()
        let grad = CGGradient(colorsSpace:space,colors:colors.map(color) as CFArray,locations:nil)!
        ctx.drawLinearGradient(grad,start:start,end:end,options:[.drawsAfterEndLocation,.drawsBeforeStartLocation])
        ctx.restoreGState()
    }
    func p(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x,y:y) }
    func rounded(_ x:Double, _ y:Double, _ w:Double, _ h:Double, _ radius:Double) -> CGPath {
        CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:radius,cornerHeight:radius,transform:nil)
    }
    func highlight(_ path:CGPath, _ opacity:Double, _ width:Double) {
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(gray:1,alpha:opacity))
        ctx.setLineWidth(width)
        ctx.strokePath()
    }
    let bg = rounded(100,100,824,824,190)
    layer(bg,[0x697FFF,0x2C3ABD,0x101857,0x080F42],p(425,940),p(570,95),shadow:true)
    layer(rounded(111,113,802,798,180),[0x364BC8,0x161F75,0x121A60,0x343FB0],p(370,910),p(576,110))
    highlight(bg,0.4,4)

    // One continuous loop on each side. The return fold runs underneath the knot.
    for side in [1.0,-1.0] {
        ctx.saveGState()
        ctx.translateBy(x:512,y:512)
        ctx.scaleBy(x:side,y:1)
        let blue = side < 0
        let wing = CGMutablePath()
        wing.move(to:p(0,66))
        wing.addLine(to:p(206,208))
        wing.addCurve(to:p(321,154),control1:p(263,247),control2:p(321,222))
        wing.addCurve(to:p(321,-154),control1:p(326,70),control2:p(326,-70))
        wing.addCurve(to:p(206,-208),control1:p(321,-222),control2:p(263,-247))
        wing.addLine(to:p(0,-66))
        wing.closeSubpath()
        layer(wing,blue ? [0xAAFCFF,0x00CAFF,0x0864F4,0x10258B] : [0xFFD8F8,0xC194FF,0x7546FF,0x3B0F91],
              p(316,-170),p(96,34),shadow:true)
        let fold = CGMutablePath()
        fold.move(to:p(35,-61))
        fold.addCurve(to:p(321,-154),control1:p(165,-66),control2:p(314,-10))
        fold.addLine(to:p(295,122))
        fold.addLine(to:p(28,44))
        fold.closeSubpath()
        layer(fold,blue ? [0x061876,0x114DE5,0x00D8FF] : [0x241077,0x6628EE,0xE195FF],
              p(56,23),p(338,-92))
        let ribbon = CGMutablePath()
        ribbon.move(to:p(0,66))
        ribbon.addLine(to:p(206,208))
        ribbon.addCurve(to:p(321,154),control1:p(263,247),control2:p(321,222))
        ribbon.addCurve(to:p(0,-23),control1:p(325,33),control2:p(165,33))
        ribbon.closeSubpath()
        layer(ribbon,blue ? [0xF2FFFF,0x75F6FF,0x19CEFF,0x2568FF] : [0xFFF6FF,0xFBB4FF,0xB68CFF,0x6846FF],
              p(231,235),p(119,-23))
        highlight(ribbon,0.53,4)
        highlight(wing,0.6,4)
        ctx.restoreGState()
    }
    let knot = rounded(422,383,180,258,67)
    layer(knot,[0xFFFFFF,0xC5EEFF,0x79AEFF,0x505AF3],p(487,630),p(542,370),shadow:true)
    highlight(knot,0.8,5)
    let shine = rounded(434,524,156,106,53)
    layer(shine,[0xFFFFFF,0xD6EEFF,0xAED6FF],p(512,630),p(512,518))
    return NSBitmapImageRep(cgImage:ctx.makeImage()!).representation(using:.png,properties:[:])!
}
for size in [16,32,128,256,512] {
    for scale in 1...2 {
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try draw(size*scale).write(to:url.appendingPathComponent(name))
    }
}
