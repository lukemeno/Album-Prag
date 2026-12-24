import SwiftUI
import WidgetKit
import ActivityKit

@main
struct AlbumLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for:TripActivity.self) { context in
            HStack(spacing:14) {
                Image(systemName:context.state.tickets ? "ticket.fill" : "location.north.fill")
                    .font(.title2).foregroundStyle(Color.indigo)
                    .frame(width:46,height:46).background(.white,in:Circle())
                VStack(alignment:.leading,spacing:4) {
                    Text(context.attributes.title).font(.caption.bold()).lineLimit(1)
                    Text(context.isStale ? "Reise aktualisieren" : context.state.headline)
                        .font(.headline).lineLimit(1)
                    if !context.isStale, let meeting = context.state.meeting {
                        Text("Treffpunkt · " + meeting).font(.caption).lineLimit(1)
                    }
                    Text(detail(context)).font(.caption).lineLimit(1)
                }
                Spacer()
                Image(systemName:"arrow.up.right")
            }
            .padding().foregroundStyle(Color(red:0.14,green:0.13,blue:0.32))
            .activityBackgroundTint(Color(red:0.87,green:0.87,blue:1))
            .widgetURL(url(context.attributes))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName:"suitcase.fill") }
                DynamicIslandExpandedRegion(.trailing) { Image(systemName:context.state.tickets ? "ticket" : "map") }
                DynamicIslandExpandedRegion(.center) { Text(context.attributes.title).lineLimit(1).font(.headline) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack {
                        Text(context.isStale ? "Reise aktualisieren" : context.state.headline).bold()
                        if !context.isStale, let meeting = context.state.meeting { Text("Treffpunkt · " + meeting).font(.caption) }
                        Text(detail(context)).font(.caption)
                    }.lineLimit(1)
                }
            } compactLeading: { Image(systemName:"suitcase.fill") }
            compactTrailing: { Image(systemName:context.state.tickets ? "ticket" : "location.north") }
            minimal: { Image(systemName:"suitcase") }
            .widgetURL(url(context.attributes))
        }
    }

    private func detail(_ context: ActivityViewContext<TripActivity>) -> String {
        if context.isStale { return "In Album öffnen" }
        return [context.state.walking, context.state.detail].compactMap { $0 }.joined(separator: " · ")
    }

    private func url(_ attributes: TripActivity) -> URL? {
        var components = URLComponents()
        components.scheme = "album"
        components.host = "live"
        components.path = "/" + attributes.albumID
        return components.url
    }
}
