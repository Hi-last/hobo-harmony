import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboStatus } from '../../data/HoboModels';
import { HoboStore } from '../../data/HoboStore';
import {
  HoboImageViewerRouteParam,
  HoboProfileRouteParam,
  HoboStatusRouteParam,
  HoboWebRouteParam
} from '../../model/HoboRouteParams';
import { HoboStateView } from '../components/HoboStateView';
import { HoboStatusCard } from '../components/HoboStatusCard';

const DOMAIN: number = 0x0119;

@Component
export struct HoboHistoryPage {
  @State items: HoboStatus[] = [];
  @State loading: boolean = true;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  private pathStack: NavPathStack = new NavPathStack();

  private async load(): Promise<void> {
    this.loading = true;
    this.items = await HoboStore.getBrowseHistory();
    this.loading = false;
  }

  private async clearAll(): Promise<void> {
    await HoboStore.clearBrowseHistory();
    this.items = [];
  }

  private openStatus(id: string): void {
    this.pathStack.pushDestinationByName('HoboStatusDetail', new HoboStatusRouteParam(id))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open status failed: %{public}s', error.message);
      });
  }

  private openUser(uid: string): void {
    this.pathStack.pushDestinationByName('HoboProfile', new HoboProfileRouteParam(uid))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open user failed: %{public}s', error.message);
      });
  }

  private openImages(status: HoboStatus, index: number): void {
    const urls: string[] = [];
    for (let i = 0; i < status.pics.length; i++) {
      urls.push(status.pics[i].large.length > 0 ? status.pics[i].large : status.pics[i].url);
    }
    this.pathStack.pushDestinationByName('HoboImageViewer', new HoboImageViewerRouteParam(urls, index))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open image failed: %{public}s', error.message);
      });
  }

  private openLink(url: string): void {
    this.pathStack.pushDestinationByName('HoboWebPage', new HoboWebRouteParam(url, '网页'))
      .catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'HoboHistoryPage', 'open link failed: %{public}s', error.message);
      });
  }

  @Builder
  statusCard(status: HoboStatus) {
    HoboStatusCard({
      status: status,
      onOpenStatus: () => this.openStatus(status.id),
      onOpenUser: () => this.openUser(status.user.id),
      onOpenImage: (index: number) => this.openImages(status, index),
      onOpenVideo: () => this.openStatus(status.id),
      onOpenLink: (url: string) => this.openLink(url),
      onLike: () => {
        return;
      },
      onComment: () => this.openStatus(status.id),
      onRepost: () => this.openStatus(status.id),
      onFavorite: () => {
        return;
      },
      onLongPress: () => this.openStatus(status.id)
    })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text(this.items.length > 0 ? '共 ' + this.items.length.toString() + ' 条' : '')
            .fontSize(13)
            .fontColor($r('app.color.hobo_text_secondary'))
            .layoutWeight(1)
          if (this.items.length > 0) {
            Text('清空')
              .fontSize(13)
              .fontColor(this.accent)
              .onClick(() => {
                this.clearAll();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 8 })

        if (this.loading) {
          HoboStateView({ loading: true })
        } else if (this.items.length === 0) {
          HoboStateView({ emptyText: '还没有浏览记录' })
        } else {
          List({ space: 10 }) {
            ForEach(this.items, (status: HoboStatus) => {
              ListItem() {
                this.statusCard(status)
              }
            }, (status: HoboStatus): string => status.id)
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 14, right: 14 })
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')
    }
    .title('浏览历史')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.load();
    })
  }
}

@Builder
export function HoboHistoryBuilder(): void {
  HoboHistoryPage()
}
