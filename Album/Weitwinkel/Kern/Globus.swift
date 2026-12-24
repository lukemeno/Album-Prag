import MetalKit
import SwiftUI

/// Blick auf die Weltkugel. Alles ist animierbar, damit Drehen, Heranfliegen und Überblenden eine Bewegung bleiben.
struct Weltblick: Equatable, VectorArithmetic {
    var breite: Double = 30
    var laenge: Double = 12
    /// Natürlicher Logarithmus des Kugelradius in Punkten: gleichmäßiges Heranfliegen statt eines Rucks am Ende.
    var logRadius: Double = log(170)

    var radius: Double {
        get { exp(logRadius) }
        set { logRadius = log(max(1, newValue)) }
    }

    init(breite: Double = 30, laenge: Double = 12, radius: Double = 170) {
        self.breite = breite
        self.laenge = laenge
        logRadius = log(max(1, radius))
    }

    /// Ein Punkt der Erde auf dem Bildschirm. `naehe` ist 1 in der Mitte der Kugel, 0 am Rand, negativ auf der Rückseite.
    func punkt(breite b: Double, laenge l: Double, mitte: CGPoint) -> (ort: CGPoint, naehe: Double) {
        let phi = b * .pi / 180, phi0 = breite * .pi / 180, lambda = (l - laenge) * .pi / 180
        let x = cos(phi) * sin(lambda)
        let y = cos(phi0) * sin(phi) - sin(phi0) * cos(phi) * cos(lambda)
        let z = sin(phi0) * sin(phi) + cos(phi0) * cos(phi) * cos(lambda)
        return (CGPoint(x: mitte.x + radius * x, y: mitte.y - radius * y), z)
    }

    mutating func drehe(um weg: CGSize) {
        let grad = 180 / (.pi * radius)
        laenge = Self.normal(laenge - Double(weg.width) * grad / max(0.35, cos(breite * .pi / 180)))
        breite = min(78, max(-78, breite + Double(weg.height) * grad))
    }

    /// Das gleiche Ziel auf dem kürzesten Weg, damit der Globus nicht um die Rückseite dreht.
    func naechster(zu ziel: Weltblick) -> Weltblick {
        var ergebnis = ziel
        ergebnis.laenge = laenge + Self.normal(ziel.laenge - laenge)
        return ergebnis
    }

    static func normal(_ laenge: Double) -> Double {
        let rest = (laenge + 180).truncatingRemainder(dividingBy: 360)
        return (rest < 0 ? rest + 360 : rest) - 180
    }

    static var zero: Weltblick { var w = Weltblick(breite: 0, laenge: 0); w.logRadius = 0; return w }
    static func + (l: Weltblick, r: Weltblick) -> Weltblick {
        var w = l; w.breite += r.breite; w.laenge += r.laenge; w.logRadius += r.logRadius; return w
    }
    static func - (l: Weltblick, r: Weltblick) -> Weltblick {
        var w = l; w.breite -= r.breite; w.laenge -= r.laenge; w.logRadius -= r.logRadius; return w
    }
    mutating func scale(by f: Double) { breite *= f; laenge *= f; logRadius *= f }
    var magnitudeSquared: Double { breite * breite + laenge * laenge + logRadius * logRadius }
}

/// Weltkugel mit Relief. Rechnet je Bildpunkt, bleibt also bei jeder Größe rund und scharf umrandet.
struct Globus: View, Animatable {
    var blick: Weltblick
    var mitte: UnitPoint = .center
    var animatableData: Weltblick {
        get { blick }
        set { blick = newValue }
    }
    @Environment(\.colorScheme) private var schema

    var body: some View {
        Globusflaeche(blick: blick, mitte: mitte, dunkel: schema == .dark).allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct Globusflaeche: UIViewRepresentable {
    let blick: Weltblick
    let mitte: UnitPoint
    let dunkel: Bool

    func makeUIView(context: Context) -> Globusansicht { Globusansicht() }
    func updateUIView(_ ansicht: Globusansicht, context: Context) { ansicht.zeige(blick, mitte: mitte, dunkel: dunkel) }
}

private struct Uniform {
    var groesse: SIMD2<Float> = .zero
    var mitte: SIMD2<Float> = .zero
    var radius: Float = 1
    var breite: Float = 0
    var laenge: Float = 0
    var dunkel: Float = 0
    var skala: Float = 1
}

/// Gemeinsame Metal-Teile. Der Shader wird beim ersten Globus übersetzt, das Relief nur einmal geladen.
private final class Globuswerk {
    static let gemeinsam = Globuswerk()
    let geraet = MTLCreateSystemDefaultDevice()
    let schlange: MTLCommandQueue?
    let ablauf: MTLRenderPipelineState?
    let relief: MTLTexture?

    private init() {
        schlange = geraet?.makeCommandQueue()
        let bibliothek = try? geraet?.makeLibrary(source: Self.shader, options: nil)
        let beschreibung = MTLRenderPipelineDescriptor()
        beschreibung.vertexFunction = bibliothek?.makeFunction(name: "flaeche")
        beschreibung.fragmentFunction = bibliothek?.makeFunction(name: "kugel")
        let ziel = beschreibung.colorAttachments[0]!
        ziel.pixelFormat = .bgra8Unorm
        ziel.isBlendingEnabled = true
        ziel.sourceRGBBlendFactor = .one
        ziel.destinationRGBBlendFactor = .oneMinusSourceAlpha
        ziel.sourceAlphaBlendFactor = .one
        ziel.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        ablauf = try? geraet?.makeRenderPipelineState(descriptor: beschreibung)
        if let geraet, let bild = UIImage(named: "WeltRelief")?.cgImage {
            relief = try? MTKTextureLoader(device: geraet).newTexture(cgImage: bild, options: [
                .SRGB: false, .generateMipmaps: true, .textureStorageMode: MTLStorageMode.private.rawValue
            ])
        } else { relief = nil }
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Uniform { float2 groesse; float2 mitte; float radius; float breite; float laenge; float dunkel; float skala; };
    struct Ecke { float4 ort [[position]]; };
    vertex Ecke flaeche(uint i [[vertex_id]]) {
        float2 p = float2((i << 1) & 2, i & 2);
        return { float4(p * 2.0 - 1.0, 0, 1) };
    }
    fragment float4 kugel(Ecke e [[stage_in]], constant Uniform &u [[buffer(0)]], texture2d<float> relief [[texture(0)]]) {
        constexpr sampler s(filter::linear, mip_filter::linear, max_anisotropy(8), s_address::repeat, t_address::clamp_to_edge);
        float2 q = (e.ort.xy / u.skala - u.mitte) / u.radius;
        q.y = -q.y;
        float r2 = dot(q, q), r = sqrt(r2);
        float rand = 1.0 / (u.radius * u.skala);
        // Weicher Schatten unter der Kugel, wie auf Papier gelegt.
        float2 unter = q + float2(0.0, 0.10);
        float schatten = (1.0 - smoothstep(0.86, 1.16, length(unter))) * mix(0.17, 0.42, u.dunkel);
        float4 grund = float4(mix(float3(0.24, 0.21, 0.18), float3(0.0), u.dunkel) * schatten, schatten);
        float deckung = 1.0 - smoothstep(1.0 - rand, 1.0 + rand, r);
        if (deckung <= 0.0) { return grund; }
        float z = sqrt(max(0.0, 1.0 - min(r2, 1.0)));
        float sb = sin(u.breite), cb = cos(u.breite);
        float y = q.y * cb + z * sb;
        float tiefe = z * cb - q.y * sb;
        float phi = asin(clamp(y, -1.0, 1.0));
        float lambda = u.laenge + atan2(q.x, tiefe);
        float2 uv = float2(lambda / (2.0 * M_PI_F) + 0.5, 0.5 - phi / M_PI_F);
        // Stufe von Hand: An der Datumsgrenze springt uv.x, die automatische Wahl zeigte dort eine Naht.
        float stufe = max(0.0, log2(4096.0 / (2.0 * M_PI_F * u.radius * u.skala)) - log2(max(z, 0.12)) * 0.5);
        float3 farbe = relief.sample(s, uv, level(stufe)).rgb;
        float wasser = smoothstep(-0.01, 0.07, farbe.b - farbe.r);
        float hell = dot(farbe, float3(0.299, 0.587, 0.114));
        float3 nacht = mix(float3(0.235, 0.232, 0.222) * (hell / 0.90), float3(0.105, 0.135, 0.165) * (0.55 + hell * 0.62), wasser);
        farbe = mix(farbe, nacht, u.dunkel);
        // Gradnetz alle 30 Grad, haarfein.
        float2 grad = float2(lambda, phi) * 6.0 / M_PI_F;
        float2 abstand = abs(fract(grad + 0.5) - 0.5) * float2(max(cos(phi), 0.05), 1.0) * M_PI_F / 6.0 * u.radius;
        float linie = 1.0 - smoothstep(0.25, 0.85, min(abstand.x, abstand.y));
        linie *= smoothstep(0.05, 0.5, z) * smoothstep(900.0, 260.0, u.radius) * step(abs(phi), 1.38);
        farbe = mix(farbe, float3(1.0), linie * mix(0.30, 0.07, u.dunkel));
        // Licht von oben links, am Rand ein Hauch Luft.
        float licht = dot(normalize(float3(-0.38, 0.52, 0.77)), float3(q, z));
        float voll = smoothstep(1400.0, 300.0, u.radius);
        farbe *= mix(1.0, mix(0.72, 1.045, smoothstep(-0.15, 0.95, licht)), voll);
        float luft = pow(1.0 - z, 3.0) * voll;
        farbe = mix(farbe, mix(float3(0.90, 0.93, 0.95), float3(0.42, 0.50, 0.60), u.dunkel), luft * mix(0.55, 0.38, u.dunkel));
        return float4(farbe, 1.0) * deckung + grund * (1.0 - deckung);
    }
    """
}

private final class Globusansicht: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metall: CAMetalLayer { layer as! CAMetalLayer }
    private var blick = Weltblick()
    private var mitte = UnitPoint.center
    private var dunkel = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        metall.device = Globuswerk.gemeinsam.geraet
        metall.pixelFormat = .bgra8Unorm
        metall.isOpaque = false
        metall.framebufferOnly = true
        // Beim Heranfliegen läuft daneben eine SwiftUI-Animation; beides soll im selben Bild erscheinen.
        metall.presentsWithTransaction = true
    }
    required init?(coder: NSCoder) { nil }

    func zeige(_ blick: Weltblick, mitte: UnitPoint, dunkel: Bool) {
        guard blick != self.blick || mitte != self.mitte || dunkel != self.dunkel else { return }
        self.blick = blick; self.mitte = mitte; self.dunkel = dunkel
        zeichne()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let skala = window?.screen.scale ?? traitCollection.displayScale
        metall.contentsScale = skala
        let groesse = CGSize(width: bounds.width * skala, height: bounds.height * skala)
        if metall.drawableSize != groesse { metall.drawableSize = groesse }
        zeichne()
    }

    private func zeichne() {
        let werk = Globuswerk.gemeinsam
        guard bounds.width > 1, bounds.height > 1, window != nil, let ablauf = werk.ablauf, let relief = werk.relief,
              let bild = metall.nextDrawable(), let befehle = werk.schlange?.makeCommandBuffer() else { return }
        let durchgang = MTLRenderPassDescriptor()
        durchgang.colorAttachments[0].texture = bild.texture
        durchgang.colorAttachments[0].loadAction = .clear
        durchgang.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        durchgang.colorAttachments[0].storeAction = .store
        guard let stift = befehle.makeRenderCommandEncoder(descriptor: durchgang) else { return }
        var werte = Uniform(groesse: [Float(bounds.width), Float(bounds.height)],
                            mitte: [Float(bounds.width * mitte.x), Float(bounds.height * mitte.y)],
                            radius: Float(blick.radius), breite: Float(blick.breite * .pi / 180),
                            laenge: Float(blick.laenge * .pi / 180), dunkel: dunkel ? 1 : 0, skala: Float(metall.contentsScale))
        stift.setRenderPipelineState(ablauf)
        stift.setFragmentBytes(&werte, length: MemoryLayout<Uniform>.stride, index: 0)
        stift.setFragmentTexture(relief, index: 0)
        stift.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        stift.endEncoding()
        befehle.commit()
        befehle.waitUntilScheduled()
        bild.present()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }
}
