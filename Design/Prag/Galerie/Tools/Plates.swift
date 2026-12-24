import AppKit

// Upper edges, sampled at equal x intervals on the supplied 2000 × 1500 plates.
let horizons = [
[555,590,570,430,197,440,620,655,660,290,655,560,680,662,693,713,620,692,746,761,750],
[750,770,772,722,750,450,655,720,620,530,710,698,690,570,645,698,659,676,679,680,712],
[598,588,612,597,616,429,292,462,655,666,707,350,687,610,702,700,745,735,667,733,790],
[568,413,425,546,554,562,575,276,457,561,580,585,630,278,575,535,465,541,572,568,575],
[606,584,660,652,640,461,190,258,700,667,680,689,734,728,466,572,719,620,710,725,729],
[675,654,681,692,559,431,723,749,650,668,736,678,665,662,601,558,589,660,681,641,684],
[560,410,633,589,610,627,505,419,669,708,450,696,682,693,741,704,741,786,755,792,803],
[450,450,477,489,488,351,511,534,534,481,476,462,456,450,389,380,406,464,448,481,482],
[146,124,145,112,137,160,119,150,129,117,87,117,129,150,119,160,137,112,145,124,146],
[660,650,679,680,681,505,446,721,721,759,570,667,732,758,757,815,831,853,874,870,804]]
let bridges = [[895,893,881,867,854,846,841,836,834,831,824],[973,985,970,943,918,923,931,935,926,935,948],[883,901,917,877,866,850,843,840,835,829,826],[863,867,910,908,851,863,878,900,896,920,927],[985,994,1009,970,954,938,927,923,913,919,907],[931,947,978,937,918,916,912,910,902,900,905],[871,874,895,890,852,841,835,829,824,822,823],[869,916,953,884,888,887,886,884,886,887,886],[869,871,893,862,855,848,844,835,833,830,846],[951,946,971,936,919,911,907,904,900,891,890]]
let foregrounds = [[1074,1064,1052,1040,1051,1056,1051,1052,1061,1058,1084],[1154,1084,1035,983,940,951,999,1050,1095,1152,1211],[1067,1060,1050,1038,1040,1050,1060,1051,1062,1057,1010],[1141,1130,1100,1050,1020,1065,1074,1113,1182,1162,1145],[1208,1191,1178,1170,1164,1184,1162,1202,1198,1175,1223],[1128,1122,1107,1097,1091,1104,1110,1117,1116,1110,1049],[1055,1039,1018,1009,990,988,1003,1014,1019,995,970],[1260,1192,1118,1073,1101,1050,1109,1057,1119,1097,1122],[1063,1050,1042,1031,1024,1046,1029,1047,1044,1048,1051],[1146,1133,1101,1091,1109,1088,1116,1100,1119,1103,1138]]
let badges = [3:[[900,1285,175,87],[894,1435,191,87]],4:[[810,1212,200,192]],5:[[490,1298,135,94],[505,1441,110,136],[510,1587,115,129]],6:[[494,1350,120,120],[499,1500,115,122],[498,1640,117,101]],8:[[455,1306,165,110],[460,1448,152,129],[472,1594,137,130]]]
func edge(_ a:[Int], _ t:Double)->Double {
    let v=t*Double(a.count-1), j=min(Int(v),a.count-2)
    return Double(a[j])+Double(a[j+1]-a[j])*(v-Double(j))
}
for i in horizons.indices {
    let prefix=String(format:"%02d",i+1)
    let src=NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:"Art/\(prefix).jpeg")))!.cgImage!
    let scale=Double(src.width)/1600
    func crop(_ r:[Int])->CGImage {
        let v=r.map{Double($0)*scale}
        return src.cropping(to:CGRect(x:v[0],y:v[1],width:v[2],height:v[3]))!
    }
    func save(_ img:CGImage,_ name:String) throws {
        let data=NSBitmapImageRep(cgImage:img).representation(using:.png,properties:[:])!
        try data.write(to:URL(fileURLWithPath:"Layers/\(prefix)-\(name).png"))
    }
    for (n,r) in (badges[i] ?? []).enumerated(){try save(crop(r),"badge-\(i==4 ? 2:n)")}
    let plate=NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:"Scenes/\(prefix).jpg")))!.cgImage!
    let w=1280,h=960
    precondition(plate.width * 3 == plate.height * 4)
    func bitmap()->CGContext {
        CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
    let layerNames = ["base", "skyline", "bridge", "front"]
    let geminiFolder = URL(fileURLWithPath: "Scenes/Gemini/\(prefix)", isDirectory: true)
    if FileManager.default.fileExists(atPath: geminiFolder.path) {
        let images = try layerNames.map { name -> CGImage in
            let png = geminiFolder.appendingPathComponent("\(name).png")
            let url = name == "base" && !FileManager.default.fileExists(atPath: png.path)
                ? geminiFolder.appendingPathComponent("base.jpg") : png
            guard let image = NSBitmapImageRep(data: try Data(contentsOf: url))?.cgImage,
                  image.width == plate.width, image.height == plate.height else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path])
            }
            return image
        }
        for (name, image) in zip(layerNames, images) {
            let layer = bitmap()
            layer.interpolationQuality = .high
            layer.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            try save(layer.makeImage()!, name)
        }
        continue
    }
    let input=bitmap()
    input.interpolationQuality = .high
    input.draw(plate,in:CGRect(x:0,y:0,width:w,height:h))
    let pixels=input.data!.assumingMemoryBound(to:UInt32.self)
    let output=(0..<4).map{_ in bitmap()}
    for x in 0..<w {
        let t=Double(x)/Double(w)
        let bounds=[0]+[horizons[i],bridges[i],foregrounds[i]].map{min(h,max(0,Int(edge($0,t)*Double(h)/1500)))}+[h]
        for k in 0..<4 {
            let buffer=output[k].data!.assumingMemoryBound(to:UInt32.self)
            let end=bounds[k+1]
            for y in bounds[k]..<min(h,end+24) {
                let sy=min(y,end-1)
                buffer[y*w+x]=pixels[sy*w+x]
            }
        }
    }
    for (n,key) in layerNames.enumerated(){try save(output[n].makeImage()!,key)}
}
