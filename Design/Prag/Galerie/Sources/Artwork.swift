import SwiftUI
import MapKit

extension Study {
    func city(_ height: CGFloat) -> some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                switch trip.artwork {
                case .map:
                    Map(interactionModes: []) {
                        ForEach(places, id: \.self) { n in
                            Marker(stops[n], coordinate: trip.sights[n].coordinate).tint(accent)
                        }
                    }.id(day).allowsHitTesting(false)
                case .coast:
                    Image("Coast.png").resizable().scaledToFill()
                        .frame(width:size.width,height:size.height)
                        .saturation(i == 8 ? 0.18 : 1).colorMultiply(dark ? Color(rgb:0x829cc4) : .white)
                        .scaleEffect(reduce ? 1 : 1 + CGFloat(stop) * 0.035).animation(motion,value:stop)
                case .prague:
                ForEach(["base","skyline","bridge","front"], id: \.self) { layer in
                    if let image = UIImage(named: asset(i)+"-"+layer+".png") {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width:size.width,height:size.height)
                            .scaleEffect(i == 3 ? 1.06 : 1.025)
                            .offset(x: cityLayerOffset(layer))
                            .animation(reduce ? nil : .easeInOut(duration:0.35),value:stop)
                    }
                }
                }
            }.frame(width:size.width,height:size.height).clipped()
        }.frame(height:height).accessibilityHidden(true)
    }

    private func cityLayerOffset(_ layer: String) -> CGFloat {
        guard !reduce, layer != "base" else { return 0 }
        if i == 3 {
            let distance: CGFloat = layer == "front" ? 5 : layer == "bridge" ? 3 : 1
            return CGFloat(stop) * distance
        }
        return CGFloat(stop) * (layer == "front" ? 1.5 : 0.75)
    }

    func badge(_ index: Int) -> some View {
        Group {
            if trip.artwork == .prague, let img = UIImage(named:asset(i)+"-badge-\(index).png") {
                Image(uiImage:img).resizable().scaledToFit()
            } else {
                Image(systemName:trip.sights[index].symbol)
                    .font(.title2).foregroundStyle(ink)
            }
        }.frame(width:52,height:52).accessibilityHidden(true)
    }
}
