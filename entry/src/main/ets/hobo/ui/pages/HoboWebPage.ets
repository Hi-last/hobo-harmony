import { HoboWebRouteParam } from '../../model/HoboRouteParams';

@Component
export struct HoboWebPage {
  @State param: HoboWebRouteParam = new HoboWebRouteParam('');
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column({ space: 10 }) {
        Text(this.param.title.length > 0 ? this.param.title : '网页')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text'))
        Text(this.param.url)
          .fontSize(12)
          .fontColor($r('app.color.hobo_text_secondary'))
          .maxLines(4)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 20, right: 20 })
        Text($r('app.string.hobo_coming_soon'))
          .fontSize(13)
          .fontColor($r('app.color.hobo_text_secondary'))
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .title($r('app.string.hobo_web_title'))
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboWebRouteParam;
      }
    })
  }
}

@Builder
export function HoboWebBuilder(): void {
  HoboWebPage()
}
