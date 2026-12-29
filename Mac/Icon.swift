import AppKit
for base in [16,32,128,256,512] {
    for scale in 1...2 {
        let n = base*scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let gc = NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.current = gc
        gc.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        func color(_ hex:Int) -> NSColor {
            NSColor(srgbRed:CGFloat(hex >> 16)/255,green:CGFloat((hex >> 8) & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
        }
        func facet(_ points:[(Int,Int)],_ bottom:Int,_ top:Int) {
            let p = NSBezierPath()
            p.move(to:NSPoint(x:points[0].0,y:points[0].1))
            for (x,y) in points.dropFirst() { p.line(to:NSPoint(x:x,y:y)) }
            p.close()
            NSGradient(starting:color(bottom),ending:color(top))!.draw(in:p,angle:90)
        }
        let tile = NSBezierPath(roundedRect:NSRect(x:90,y:90,width:844,height:844),xRadius:187,yRadius:187)
        NSGradient(colors:[color(0x050a21),color(0x10385a),color(0x135080)])!.draw(in:tile,angle:64)
        NSGraphicsContext.saveGraphicsState()
        tile.addClip()
        let centre = NSPoint(x:512,y:504)
        func halo(_ at:NSPoint,_ radius:CGFloat,_ tint:Int) {
            NSGradient(starting:color(tint),ending:color(tint).withAlphaComponent(0))!
                .draw(fromCenter:at,radius:0,toCenter:at,radius:radius,options:[])
        }
        halo(centre,465,0x117bff)
        halo(NSPoint(x:478,y:708),313,0x54fff5)
        let planet = NSBezierPath(ovalIn:NSRect(x:248,y:240,width:528,height:528))
        NSGradient(colors:[color(0x0c214b),color(0x070d26),color(0x122c53)])!.draw(in:planet,angle:82)
        color(0x62f4ff).setStroke()
        planet.lineWidth = 6; planet.stroke()
        let orbit = NSBezierPath(ovalIn:NSRect(x:-412,y:-106,width:824,height:212))
        var transform = AffineTransform()
        transform.translate(x:512,y:504); transform.rotate(byDegrees:18)
        orbit.transform(using:transform)
        color(0x6dceff).withAlphaComponent(0.78).setStroke()
        orbit.lineWidth = n < 64 ? 15 : 9; orbit.stroke()
        if n >= 64 {
            for (x,y) in [(258,778),(734,817),(170,506),(735,270),(304,347),(819,481)] {
                facet([(x,y+14),(x+4,y+3),(x+14,y),(x+4,y-3),(x,y-14),(x-4,y-3),(x-14,y),(x-4,y+3)],0x71d4ff,0xffffff)
            }
        }
        halo(NSPoint(x:512,y:665),155,0x0493ce)
        facet([(512,842),(603,672),(512,506),(421,672)],0x00bdbd,0xffffff)
        facet([(512,842),(512,506),(421,672)],0x3afae0,0xffffff)
        facet([(170,727),(367,642),(512,402),(657,642),(854,727),(512,155)],0x54ffe4,0xffffff)
        facet([(170,727),(451,428),(512,155)],0x0882ba,0x8dffed)
        facet([(854,727),(573,428),(512,155)],0x0768ad,0x62ecec)
        facet([(170,727),(367,642),(512,402),(451,428)],0xaffff4,0xffffff)
        facet([(854,727),(657,642),(512,402),(573,428)],0x88f5e8,0xffffff)
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.withAlphaComponent(0.24).setStroke()
        tile.lineWidth = 5; tile.stroke()
        NSGraphicsContext.current = nil
        let name = ".build/VOIDWARD.iconset/icon_\(base)x\(base)"+(scale == 1 ? "" : "@2x")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
    }
}
