import { HoboFeedPage, HoboStatus } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboEditHistoryRouteParam } from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';

@Component
export struct HoboEditHistoryPage {
  @State param: HoboEditHistoryRouteParam = new HoboEditHistoryRouteParam('');
  @State items: HoboStatus[] = [];
  @State loading: boolean = true;
  @State errorText: string = '';
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    try {
      const result: HoboFeedPage = await HoboRepo.editHistory(this.param.mid, 1);
      this.items = result.items;
    } catch (error) {
      this.errorText = HoboRepo.messageOf(error as Error);
    }
    this.loading = false;
  }

  build() {
    NavDestination() {
      if (this.loading) {
        HoboStateView({ loading: true })
      } else if (this.errorText.length > 0) {
        HoboStateView({
          errorMessage: this.errorText,
          onRetry: () => this.load()
        })
      } else {
        List({ space: 10 }) {
          ForEach(this.items, (status: HoboStatus, index: number) => {
            ListItem() {
              Column({ space: 6 }) {
                Text('版本 ' + (this.items.length - index).toString())
                  .fontSize(12)
                  .fontColor($r('app.color.hobo_accent'))
                Text(status.textPlain)
                  .fontSize(14)
                  .fontColor($r('app.color.hobo_text'))
                  .width('100%')
                Text(status.createdAt)
                  .fontSize(10)
                  .fontColor($r('app.color.hobo_text_tertiary'))
              }
              .width('100%')
              .padding(14)
              .borderRadius(14)
              .backgroundColor($r('app.color.hobo_surface'))
            }
          }, (status: HoboStatus): string => status.id)
          if (this.items.length === 0) {
            ListItem() {
              HoboStateView({ emptyText: '没有编辑历史' })
            }
            .height(240)
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: 14, right: 14, top: 8 })
        .scrollBar(BarState.Off)
      }
    }
    .title('编辑历史')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboEditHistoryRouteParam;
        this.load();
      }
    })
  }
}

@Builder
export function HoboEditHistoryBuilder(): void {
  HoboEditHistoryPage()
}
